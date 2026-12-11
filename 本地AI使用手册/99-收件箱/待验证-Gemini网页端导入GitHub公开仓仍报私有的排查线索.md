---
title: "Gemini 网页端读 GitHub 内容：只有 raw 链接能读正文，且约 8000 字符封顶；导入代码只给文件清单"
status: verified
created: 2026-11-26
updated: 2026-11-27
tags: [Gemini, GitHub, 公开仓库, raw链接, 导入代码, 字符上限, 已验证]
severity: medium
---

> 【项目报废注记】本文源自 **cc-hud** 项目；该项目已于 2026-12-11 整体报废，本地 `G:\cc-hud` 与远端仓（github.com/chicatancau-create/cc-hud、gitcode.com/zhoumoyukuai/cc-hud）均已删除，本文仅作历史经验保留，示例中的仓库/路径不可复现。

# Gemini 网页端到底能不能读 GitHub 内容

## 一句话结论

**只有 `raw` 链接能读到正文，单次约 8000 字符封顶；仓库首页链接和目录链接一律读不到；「导入代码」只提供文件名和大小，读不到正文。**

## 三种入口的实测结果（2026-11-27，Chrome 158 + 已登录 Gemini Pro 网页端）

| 做法 | 结果 |
|---|---|
| 贴 `https://github.com/<owner>/<repo>`（仓库首页） | ❌ 「我无法直接访问你提供的这个链接」 |
| 贴 `https://github.com/<owner>/<repo>/tree/<branch>/<dir>`（目录） | ❌ 同样读不到 |
| ＋ → 更多上传选项 → 导入代码 → 导入整个仓库 | ⚠️ 只能拿到**文件名 + 文件大小**，读不到任何正文 |
| 贴 `https://raw.githubusercontent.com/<owner>/<repo>/<branch>/<path>` | ✅ 能读正文 |
| 贴 `https://github.com/<owner>/<repo>/blob/<branch>/<path>` | ✅ 能读正文 |
| 贴 `https://github.com/<owner>/<repo>/raw/<branch>/<path>` | ✅ 能读正文 |
| 贴二进制（.ico/.png/.jpg/zip…）链接 | ❌ 「不支持读取二进制图像文件」，只能手动上传 |

### 「导入代码」到底给了什么（关键误区）

导入 `cc-hud`（112 文件）后实测：
- 根目录 12 条**完全答对**，与 GitHub API `/contents/` 逐条一致；
- 让它「说出你依据的文件名」，点名 26 个深层路径，**26/26 全部真实存在**；
- 连文件大小都准：自称 `pyproject.toml` 是 293 字节，实际就是 293 字节。

但问它 `pyproject.toml` 里的 `name`/`version`/`requires-python`，它答：

> 无法获取这些值。目前我只能看到该压缩包的目录结构和文件列表元数据（仅知 pyproject.toml 大小为 293 字节），无法打开或读取文件内部的具体内容。

换 `ai-renwu` 新对话重测，同样：

> 读不到正文。当前上下文中只包含该压缩包（chicatancau-create/ai-renwu）的目录结构和文件大小元数据……我也没有工具解压读取其中的文件。

→ **导入代码是「拿到一份文件清单」，不是「拿到仓库内容」。想让它读代码正文，这条路走不通。**

## 单次抓取长度上限（实测数字）

| 文件字节 / 字符 | 结果 |
|---|---|
| 17242 B / 8655 字符 | 完整读到末尾（正确复现最后一行） |
| 54927 B / 27411 字符 | 截断在字符偏移 **6828** |
| 82322 B / 41986 字符 | 截断在字符偏移 **8019** |
| 9867 B | 完整读到 |

→ **上限约 8000~8600 字符**，超过就截断，且截断位置不固定在文件末尾。

**行号锚点救不了**：`#L450` 这类锚点 Gemini 明说「不会解析 #L450 锚点」，仍在原截断处停住。

## 稳定性：能读，但不保证

同一条 `raw` 链接 `.../ai-renwu/main/README.md`：
- 第 1 次（新对话，措辞「请打开这个链接…」）→ **失败**：「我无法直接访问外部链接」
- 第 2 次（新对话，措辞「请使用你的网页抓取工具…」）→ 成功，返回 `# AIrenwu 脚本仓库`
- 第 3 次复测（同样措辞）→ 成功
- 第 4 次（裸链接 + 短问句）→ 成功

→ 措辞影响成功率的证据**不足以下定论**（后期 A/B 因 Gemini 服务端波动未能跑完）；**能确定的是它本身不稳定，同一链接可能这次成功下次被拒**。实用建议：被拒就重发一次，或换新对话，仍不行就粘贴正文。

## 实用解法：把超长文件切段，放到独立分支

因为上限约 8000 字符，长文件必须切段。做法（已在 7 个库上落地）：

1. 建独立分支 `readable`，**不动 `main`**；
2. `_gemini/index/<顶层目录>/NNN.txt`：该分组下全部文件路径清单，每段 ≤4000 字符；
3. `_gemini/chunks/MANIFEST.tsv`：原路径 → 段数 → 分段前缀；
4. `_gemini/chunks/<前缀>-NN.txt`：超长文件正文，每段 ≤4000 字符；
5. `_gemini/INDEX.md`：分组总表。

发文件正文：`https://raw.githubusercontent.com/<owner>/<repo>/<branch>/<path>`
发超长文件第 k 段：`https://raw.githubusercontent.com/<owner>/<repo>/readable/_gemini/chunks/<前缀>-0k.txt`

## 踩过的坑

- 「导入代码」弹「关联 GitHub?」时点「不用了」**不记忆**，关闭后 URL 还在，再点导入又弹同一个 → 死循环。必须点「关联」（公开库点完不跳 GitHub 授权页、不弹新标签页）。
- 导入进来的仓库是**快照**，后续改动不同步。
- 一个对话只能挂**一个**导入的仓库。官方限制：≤5000 文件、≤100 MB。
- 中文路径**不需要** URL 编码也能读，编码后也能读。
- `api.github.com/.../git/trees/...?recursive=1` 这种 JSON 接口能读，但**同样受 8000 字符限制**，大仓会被截断（cc-hud 读到 `tests_py/test_adapters.py` 就停）。
- 用户看到的「仓库是私有的」这个说法，是 Gemini **自己生成的会话标题**（「无法访问私有Git控制台」「无法读取GitHub仓库文件」）造成的误导，不是它读到的状态。GitHub 侧 7 仓匿名 API 全部 `public`，UID 侧 13 个 OAuth 应用里根本没有 Google/Gemini。

## 复现步骤

1. 新开一个 Gemini 对话（不要挂任何导入的仓库）。
2. 发：`https://raw.githubusercontent.com/chicatancau-create/cc-hud/main/pyproject.toml 这个文件的 name 是什么？`
3. 正常情况会返回 `cc-hud-next`；如果回「无法访问外部链接」，重发一次。

## 相关

- 完整速查文档：`G:\AIrenwu\01_任务归档\2026-11-27_GitHub仓库分享给Gemini\Gemini发链接速查.md`
- 生成脚本：`D:\AI-Tool-State\repo-audit\mkreadable2.py`（建 readable 分支）
- 校验脚本：`D:\AI-Tool-State\repo-audit\verify_readable.py`（索引并集 + 分段拼接逐字比对）
- 官方限制说明：https://support.google.com/gemini/answer/16176929?hl=zh-Hans
