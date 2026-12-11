---
title: "Gemini 读 GitHub 内容只能靠 raw 链接，单次约 8000 字符封顶；导入代码只给文件清单"
date: 2026-11-27
domain: common
category: "AI协作与提示词"
status: verified
severity: medium
stack: [Gemini, GitHub, Chrome, UIAutomation]
tags: [Gemini, GitHub, raw链接, 导入代码, 字符上限, 链接分享, 已验证]
---

> 【项目报废注记】本文源自 **cc-hud** 项目；该项目已于 2026-12-11 整体报废，本地 `G:\cc-hud` 与远端仓（github.com/chicatancau-create/cc-hud、gitcode.com/zhoumoyukuai/cc-hud）均已删除，本文仅作历史经验保留，示例中的仓库/路径不可复现。

# 问题：想把 GitHub 仓库里的内容发给 Gemini 让它读懂，该发什么链接

## 一句话结论

**只有 `raw` 链接能读到文件正文，单次约 8000 字符封顶；仓库首页链接与 `tree` 目录链接一律读不到；「＋→更多上传选项→导入代码」只提供文件名和文件大小，读不到任何正文。**

## 触发条件与影响

- 场景：把自己 GitHub 仓库里的文件发给 Gemini 网页端，希望它直接读懂内容
- 环境：Chrome 158.0.8127.89 + gemini.google.com 网页端 + Gemini Pro 账号（2026-11-27 实测）
- 触发条件：在聊天框里贴任何 GitHub 链接
- 影响范围：所有想「发个链接就让 AI 读代码」的场合；判断错会以为仓库是私有的（实际是链接形式不对 + 导入流程给的是元数据）

## 复现步骤

1. 前置条件：一个公开 GitHub 仓库，Gemini 网页端已登录
2. 操作：新开对话，粘贴 `https://github.com/<owner>/<repo>`
3. 预期：列出仓库内容
4. 实际：`我无法直接访问你提供的这个链接。`

换成 `https://raw.githubusercontent.com/<owner>/<repo>/<branch>/<path>` 再问一句「第一行是什么？」，则能正确返回。

## 证据

### 三种链接的实测结果

| 链接形式 | 结果 |
|---|---|
| `https://github.com/<owner>/<repo>` | ❌ 无法访问 |
| `https://github.com/<owner>/<repo>/tree/<branch>/<dir>` | ❌ 无法访问 |
| `https://raw.githubusercontent.com/<owner>/<repo>/<branch>/<path>` | ✅ 读到正文 |
| `https://github.com/<owner>/<repo>/blob/<branch>/<path>` | ✅ 读到正文 |
| `https://github.com/<owner>/<repo>/raw/<branch>/<path>` | ✅ 读到正文 |
| 二进制 `.ico/.png/.jpg/zip` | ❌ 「不支持读取二进制图像文件」，只能手动上传 |

补充：中文路径**不需要** URL 编码也能读；大仓 `main` 分支可直读（raw 绕开导入的 5000 文件 / 100MB 限制）；`#L450` 行号锚点**不起作用**。

### 「导入代码」到底给了什么（关键误区）

导入 112 文件的 `cc-hud` 后：
- 根目录 12 条**完全答对**，与 GitHub API `/contents/` 逐条一致
- 让它说出依据的文件名，点名 26 个深层路径，**26/26 全部真实存在**
- 连文件大小都准：自称 `pyproject.toml` 为 293 字节，实际就是 293 字节

但问该文件里的 `name`/`version`，它答：

> 无法获取这些值。目前我只能看到该压缩包的目录结构与文件列表元数据（仅知 pyproject.toml 大小为 293 字节），无法打开或读取文件内部的具体内容。

换另一个仓库新对话复测，同样：

> 读不到正文。当前上下文中只包含该压缩包…的目录结构和文件大小元数据……我也没有工具解压读取其中的文件

→ **导入代码 = 拿到一份文件清单，不是拿到仓库内容。**

### 单次抓取长度上限（量化）

| 文件字节 / 字符 | 结果 |
|---|---|
| 17242 B / 8655 字符 | 完整读到末尾 |
| 54927 B / 27411 字符 | 截断在字符偏移 **6828** |
| 82322 B / 41986 字符 | 截断在字符偏移 **8019** |
| 359206 字符（4851 行） | **整个链接被拒**：「我无法直接访问外部链接或读取该文件的内容」 |

→ 上限约 **8000~8600 字符**；远超上限的文件会直接被拒，不只是截断。

## 根因分析

- 已确认的根因：Gemini 网页端的「网页抓取」能力只对文本类资源生效，且单次有约 8000 字符预算；GitHub 仓库首页和目录页是 SPA 渲染的交互页面，抓不到有效正文。「导入代码」走的是完全不同的链路（服务端打包 → 只解析文件树元数据），所以能给出准确的文件名和大小却读不到正文。
- 排除过的假设：①仓库真的是私有的 —— 匿名 API 复验全部 `public`；②需要先做 GitHub OAuth 授权 —— GitHub 侧 13 个 Authorized OAuth Apps 里没有任何 Google/Gemini，Installed Apps 只有 Google Labs Jules，从未建立关联，而公开库本来就不需要授权；③用户看到的「私有」提示 —— 那是 Gemini **自己生成的会话标题**（如「无法访问私有Git控制台」）造成的误导。
- 问题归属：外部服务能力边界

## 最小修复

超长文件不能直接发，需先切段。落地做法（已在 7 个仓库上执行）：

1. 建独立分支 `readable`，**不动 `main`**；
2. `_gemini/index/<顶层目录>/NNN.txt`：该分组下全部文件路径清单，每段 ≤4000 字符；
3. `_gemini/chunks/MANIFEST.tsv`：`原路径 ⇥ 段数 ⇥ 分段前缀`；
4. `_gemini/chunks/<前缀>-NN.txt`：超长文件正文，每段 ≤4000 字符；
5. `_gemini/INDEX.md`：分组总表。

发送公式：
- 普通文件：`https://raw.githubusercontent.com/<owner>/<repo>/<branch>/<path>`
- 超长文件第 k 段：`https://raw.githubusercontent.com/<owner>/<repo>/readable/_gemini/chunks/<前缀>-0k.txt`

## 验证记录

- [x] 本地一致性校验：7 个仓库索引路径并集 == 仓库实际文件数，**缺失 0 / 多余 0**；抽查 45 个分段项拼接与原文**逐字一致**；所有分段 **>4000 字符的为 0**
- [x] 匿名 HTTP 复核：7 仓 `INDEX.md` / `MANIFEST.tsv` / 各分组首段 / 抽样完整分段，**全部 200，失败 0**
- [x] Gemini 侧实读验证（4 类文件、9 次独立提问，回答与原文逐字比对全部正确）：
  - `cc-hud/readable/_gemini/index/web/001.txt` → 32 行，首行 `web/e2e/insights.spec.ts`，末行 `web/vite.config.ts`，连测 **3/3 正确**
  - `cc-hud/readable/_gemini/chunks/0001_accounting.py-01.txt` → 106 行，末行 `daily.append({`，连测 **3/3 正确**
  - `cc-hud/readable/_gemini/INDEX.md` → 12 行（非空 10 行），web 分组 32 个文件，连测 **2/2 正确**
  - `folia-major/readable/_gemini/chunks/0558_in.ts-01.txt` → 92 行，前两行皆空，第 3 行 `export default {`，正确
  - `ai-skills/readable/_gemini/chunks/0459_SKILL.md-01.txt` → 97 行（非空 73），第 3 行内容正确
- [x] 对照组：同内容的原始超长文件 `folia-major/main/src/i18n/locales/in.ts`（359206 字符）→ 直接被拒；切段后（3868 字符）完整读对

## 可复用规则

要判断「某段内容 AI 能不能通过链接读到」，按顺序查：

1. **是不是 `raw` 形式**？GitHub 只认 `raw.githubusercontent.com/...`、`/blob/...`、`/raw/...`；首页和 `tree` 目录链接一律不行。
2. **是不是二进制**？图片/压缩包/字体等链接读不到，只能手动上传。
3. **字符数是否超过 8000**？`(curl -s <url> | Measure-Object -Character).Characters` 一算就知道。超了就切段，不要赌截断位置。
4. **是否偶发被拒**？同一链接重发一次或换新对话通常即可；连续 3 次同链接实测 3/3 成功，说明不是必然失败。
5. **不要用「导入代码」代替读正文**——它只给文件清单。要文件清单可以用它，要内容必须 raw。

适用条件：Gemini 网页端（gemini.google.com），公开仓库，纯文本文件。例外：私有库需真实 GitHub OAuth 授权（且导入仍是快照、仍无正文）。

## 适用范围与不适用范围

- 适用：把公开 GitHub 仓库的文本文件喂给 Gemini 网页端；同理适用于任何「AI 有网页抓取但无文件系统」的场景
- 不适用：需要读二进制（图片/压缩包）——只能上传；需要多文件联合推理——raw 一次一个文件，长文件要人工分批；私有仓库

## 剩余风险

- Gemini 的抓取能力属于外部服务行为，可能随版本变化；本记录基线为 2026-11-27。
- 偶发拒绝的真实触发条件未定位（服务端波动），只能说「重发通常可行」，不能保证 100%。
- `readable` 分支是 `main` 的快照，`main` 更新后需重跑脚本。

## 关联

- 相关记录：`99-收件箱/待验证-Gemini网页端导入GitHub公开仓仍报私有的排查线索.md`（本条的建档起源，结论已在本条修正）
- 相关分类：`03-通用/02-AI协作与提示词`、`03-通用/03-调试与验证`
- 相关代码、命令或文档：
  - 生成脚本 `D:\AI-Tool-State\repo-audit\mkreadable2.py`（`CHUNK=4000` / `BIG=6000` / `MAXFILE=3_000_000`）
  - 一致性校验 `D:\AI-Tool-State\repo-audit\verify_readable.py`
  - 匿名 HTTP 复核 `D:\AI-Tool-State\repo-audit\httpcheck.ps1`
  - UIA 提问工具 `D:\AI-Tool-State\repo-audit\gq.ps1`
  - 用户速查 `G:\AIrenwu\01_任务归档\2026-11-27_GitHub仓库分享给Gemini\Gemini发链接速查.md`
  - 实测记录 `G:\AIrenwu\01_任务归档\2026-11-27_GitHub仓库分享给Gemini\实测记录-Gemini读取验证.md`
  - 官方限制说明 https://support.google.com/gemini/answer/16176929?hl=zh-Hans
