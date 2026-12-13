# 本机 Agent 工具 Skill 全量扫描总结

- 首轮扫描：2026-11-14 20:04 → 2026-11-15 00:05
- **复核（本报告以此为准）：2026-11-15 00:11 → 00:14**
- 扫描机器：这台 Windows 笔记本，用户 `C:\Users\Admin`
- 扫描范围：C 盘用户目录（含全部 dot 目录）、AppData\Roaming、AppData\Local、ProgramData、Program Files、Program Files (x86)、D:\ / E:\ / F:\ / G:\ 各顶层子目录
- 判据：以磁盘上真实存在的 `SKILL.md` + YAML frontmatter 为准，不以工具界面显示为准；联接（Junction）用 `os.lstat().st_reparse_tag` + `os.readlink` 判定，并逐个验证目标是否存在
- 原始数据：[本机Skill清单.csv](<本机Skill清单.csv>)（145 行逐条清单）、[_scan/user_skills.json](<_scan/user_skills.json>)、[_scan/skill-md-files.json](<_scan/skill-md-files.json>)、[_scan/skills-dirs.json](<_scan/skills-dirs.json>)

> ⚠️ **扫描期间本机状态发生了变化**，首轮结论已部分失效。详见第三节「扫描期间发生了什么」。本报告所有数字均为 00:11 之后重新实测的结果。

---

## 一句话结论

**你一共自己添加了 60 个不同的技能**（自建 25 个、第三方引入 23 个、项目级 12 个），分布在 11 个工具的技能根里，共 113 份目录实例。

它们的核心是一个**统一技能库**：实体在 `D:\_整理\03-项目源码\Skills`（21 个）和 `D:\_整理\03-项目源码\QoderToolkit`（10 个），靠 Junction 同时接进 Claude / agents / opencode / WorkBuddy / OpenClaw / Qoder。

**当前状态：大部分已恢复，还剩 3 处没接上。** `D:\Skills` 这个总联接在 00:10:55 被重新建好了，21 个技能现在 Claude、agents、opencode、WorkBuddy 国内版、OpenClaw 都能读到（DSH 自己的技能列表也已经出现这 21 个）。但 **`D:\QoderToolkit` 仍然不存在**，Qoder 的 7 个技能依旧全断；**WorkBuddy 国际版的 21 个条目是空目录**（不是联接，所以总联接修好也救不了它）；**Qoder CN 的技能根完全是空的**。

---

## 二、你自己添加的技能（重点）

### A. 统一技能库 —— 21 个

实体位置：`D:\_整理\03-项目源码\Skills`
接入方式：`D:\Skills`（Junction，00:10:55 新建）→ 上述实体；各工具再联接到 `D:\Skills`。
自述：README 写明「本机所有 AI 智能体统一技能库」，设计是通过 Junction 同时接入 opencode / Claude / agents / Codex，运行时状态目录 `AI_SHARED_SKILLS_STATE_DIR=D:\AI-Tool-State`，停用的技能移入 `D:\Skills-disabled`（**该目录现不存在**）。
全部 21 个目录 mtime 均为 2026-11-13。

**A1. 自建的全栈开发流水线（13 个，你自己写的规范体系）**

| 技能 | 阶段 | 干什么 |
|---|---|---|
| `fs-fullstack` | 总控 | 全栈任务第一个加载，定义需求→部署闭环，按阶段调度下面 12 个 |
| `fs-plan` | 0 | 需求分析、技术选型、架构、里程碑 |
| `fs-scaffold` | 1 | 工程化初始化，产出 lint/typecheck/test/build 全绿骨架 |
| `fs-frontend` | 2 | 在 webapp-building 之后写 React/Next.js/TS 实际代码 |
| `fs-frontend-ui` | 2 | UI/UX 与无障碍，按 W3C/WCAG 验收 |
| `fs-backend` | 3 | RESTful API、认证授权、校验、错误处理，文档优先 OpenAPI 3.1 |
| `fs-database` | 4 | 表结构、索引、迁移、ORM、事务并发、防 N+1 |
| `fs-testing` | 5 | 单元/组件/集成/E2E、覆盖率门禁，测试随功能同步交付 |
| `fs-security` | 6 | 按 OWASP 清单审查注入/XSS/CSRF/SSRF/密钥/依赖漏洞 |
| `fs-code-review` | 6 后持续 | 质量门禁、重构、复杂度控制、Git 提交规范 |
| `fs-performance` | 7 | Core Web Vitals、bundle、缓存，先测量后优化 |
| `fs-deploy` | 8 | Dockerfile/compose、CI/CD、HTTPS、备份回滚、可观测 |
| `fs-docs` | 全程 | README、API 文档、ADR、CHANGELOG |

共同特点：每个只有 2 个文件（SKILL.md + 1 个配套），无 LICENSE，描述里明确「不把当前版本写死，执行时按仓库锁文件和官方资料核对」——这是一套有统一设计思想的自建规范，不是下载来的。

**A2. 引入的第三方技能 + 自建视觉工具（6 个）**

| 目录 | frontmatter name | 规模 | 来源/用途 |
|---|---|---|---|
| `webapp-building` | webapp-building | 175 文件 | Kimi 前端设计与实现默认工作流，被 fs-frontend 依赖 |
| `dws` | dws | 111 文件，有 LICENSE | 钉钉全产品能力（AI表格/日历/通讯录/群聊机器人/待办/审批/考勤/日志/文档/云盘/听记/邮箱/在线表格/知识库） |
| `vision-tool` | vision-tool | 4 文件 | **你自建的本地视觉技能**：纯标准库 Python，自动发现并连接本机牧羊人(Herdsman)部署的 Qwen3.5-9B 多模态模型 |
| `sickn33-frontend-slides` | frontend-slides | 6 文件 | 第三方：生成动画丰富的 HTML 演示，或把 PPT 转成 HTML |
| `barry-liu-888-requirement-translator` | requirement-translator | 1 文件 | 第三方：把模糊口语需求转译成结构化 AI 可执行规格 |
| `barnhardt-enterprises-inc-checkpoint` | checkpoint | 1 文件 | 第三方：把当前进度存进 memory-keeper 防丢失 |

**A3. 逆向工具（2 个，敏感，单独标出）**

| 目录 | frontmatter name | 规模 | 说明 |
|---|---|---|---|
| `reverse-trace` | **spider-king** | 213 文件 | 纯 Web 协议逆向：把敌意浏览器客户端变成无浏览器 Python 采集器。描述带「【逆向工具·仅授权目标】」，**无 LICENSE**，带 PROVENANCE.md |
| `reverse-wechat-miniapp` | **wechat-miniapp-reverse** | 10 文件 | 微信小程序 / WMPF 逆向调试，走 miniapp-reverse MCP + CDP `127.0.0.1:62000`。同样带「仅授权目标」前缀，**无 LICENSE**，带 PROVENANCE.md |

注意：这两个的**目录名与 frontmatter name 不一致**（目录叫 reverse-*，name 叫 spider-king / wechat-miniapp-reverse），违反了你自己在 README 里定的「name 必须与目录同名」规则。实测 DSH 是按 frontmatter name 索引的（技能列表里显示的就是 spider-king / wechat-miniapp-reverse），所以目前能用；但按目录名找它们的工具或脚本会扑空。

### B. Qoder 专用工具箱 —— 10 个

实体位置：`D:\_整理\03-项目源码\QoderToolkit`
**接入状态：断的。** `D:\QoderToolkit` 不存在，`C:\Users\Admin\.qoder\skills` 下 7 条 Junction 全部指向它，逐个实测 `SKILL.md=False`。
mtime 2026-09-23 ~ 09-25。

| 技能 | 规模 | 干什么 |
|---|---|---|
| `qoder-toolkit` | 1 文件 | **你自建的总入口，默认自动启用**：做 PPT/课件/汇报材料，或网页前端样式与交互，用户没说「不要用」就自动调用；只管产出不管取证 |
| `ppt-master` | **13118 文件**，有 LICENSE | AI 驱动 PPTX 工作流：生成可编辑 deck、重建页面视觉、Brand/Style/Layout/Deck 工作区、填充原生模板 |
| `web-taste` | 20 文件，有 LICENSE | Anti-slop 前端质量技能，描述是越南语，强制 AUTO-TRIGGER 所有 web UI 任务，三条硬规则 |
| `web-kimi` | 175 文件，带 PROVENANCE | name 同样是 `webapp-building`，与 A2 的 webapp-building 同源但描述不同（这份是 React+TS+Tailwind+shadcn/ui 版本） |
| `headless-cdp-visual-acceptance` | 1 文件 | **你自建**：自起 headless Chromium 做前端/MV3 扩展端到端取证，不装 Playwright，两条回路（零 CDP 命令行 / spawn+ws 全量管线） |
| `verify-app-security-claims` | 1 文件 | **你自建**：在真实浏览器里核验 README/注释里的安全声称（沙箱、CSP、Worker 作用域、数据隔离），结论只写量到的 |
| `visual-tool-add-section` | 1 文件 | **你自建**：给 visual 取证跑器新增 section/probe 的一致性登记与验证流程 |
| `codeweave-visual-rebuild-rerun` | 1 文件 | **你自建**：CodeWeave（`E:\CodeWeave`）§5.4 视觉验收，vite build 改了 dist hash 就重跑 60-cell 矩阵 |
| `localstorage-data-shape-seeding` | 1 文件 | **你自建**：给 localStorage 灌数据让页面处于「有数据」形态再测量，并声明这不是端到端用户流程 |
| `install-github-skill-on-windows-qoder` | 1 文件 | **你自建**：Windows+Qoder 装第三方 GitHub 技能包的落位流程与本机陷阱（实体放扫描根之外、按条目建联接、只用 python 复制因为 python3 是坏存根） |

这一组里 7 个是你自己写的（总入口 + 6 个取证/流程方法论），明显是踩过坑之后沉淀的，价值最高。

> **额外隐患**：`qoder-toolkit\SKILL.md` 正文里把路径**硬编码**成 `D:\QoderToolkit\ppt-master\SKILL.md`、`D:\QoderToolkit\web-taste\SKILL.md`、`D:\QoderToolkit\web-kimi\scripts\template\`、`D:\QoderToolkit\ppt-master\scripts\attribution_guard.py`。所以就算把 `.qoder\skills` 的联接改指到 `D:\_整理\...`，技能正文里的路由照样找不到文件。**正确修法是补建 `D:\QoderToolkit` → `D:\_整理\03-项目源码\QoderToolkit` 这个总联接**，一次性同时修好联接和正文硬编码路径。

### C. 各工具本地技能目录里真实存在的

| 工具 | 技能根 | 当前真实技能数 | 内容 |
|---|---|---|---|
| **DeepSeek Harness** | `C:\Users\Admin\.dsh\skills` | 3 | `local-ai-handbook`（本机 AI 使用手册检索入口，1 文件，11-13）、`windows-gui-control`（GUI 操控唯一标准做法，含「不抢用户前台」规则，1 文件，11-11）、`xd-authoring`（Adobe XD 生成/修改标准做法，含 xdgen.py/xdpatch.py/4 个校验器，1 文件，11-12）——**3 个全是你自建的本机专用技能** |
| **Claude** | `C:\Users\Admin\.claude\skills` | 21 | 整目录 Junction → `D:\Skills`，**已通**，即 A 节那 21 个 |
| **agents（通用）** | `C:\Users\Admin\.agents\skills` | 21 | 同上，**已通**。DSH 就是从这里读到那 21 个的 |
| **opencode** | `C:\Users\Admin\.config\opencode\skills` | 21 | 同上，**已通** |
| **WorkBuddy 国内版** | `C:\Users\Admin\.workbuddy\skills` | 21 | 21 条逐项 Junction → `D:\Skills\<名>`，**已通**（另 3 个迁移 JSON） |
| **OpenClaw** | `C:\Users\Admin\.openclaw\skills` | 29 | 21 条 Junction（已通）+ 8 个真实目录：`brave-web-search`(name=web-search)、`docx`(62 文件)、`find-skills`、`pdf`(13)、`pptx`(57)、`self-improving-agent`(15)、`tavily-search`、`xlsx`(54)，均 2026-08-11；docx/pdf/pptx/xlsx 带 LICENSE，是 Anthropic 官方文档技能 |
| **WorkBuddy 国际版 / CodeBuddy** | `C:\Users\Admin\.workbuddy-ai\skills` | **7**（另 21 个空目录） | 真实的 7 个：`darwin-skill`（技能自主优化器，8 维评分+棘轮机制+git 版本控制，21 文件）、`fullstack-dev`(11)、`github`(gh CLI，3)、`impeccable`(高质量前端界面，33)、`ios-application-dev`(UIKit/SnapKit/SwiftUI，12)、`local-ai-handbook`(2)、`skill-creator`(9，有 LICENSE)。均 2026-10-11 安装（local-ai-handbook 10-13、skill-creator 11-05） |
| **cc-switch** | `C:\Users\Admin\.cc-switch\skills` | 9 | OpenClaw 那 8 个 + `dws`(110 文件)——2026-10-08 复制（dws 是 07-22） |
| **Codex** | `C:\Users\Admin\.codex\memories\skills` | 1 | `obsidian-vault-validation`（1 文件，09-18）：改 Obsidian 学习库的 README 链接/分册边界/OCR 路由/教学元数据后做校验 |
| **Qoder** | `C:\Users\Admin\.qoder\skills` | **0** | 7 条 Junction → `D:\QoderToolkit\<名>`，**全部断链** |
| **Qoder CN** | `C:\Users\Admin\.qoder-cn\skills` | **0** | 完全空，0 子项 |

备份：`D:\AI-Tool-State\cc-switch-skills-backup-20261008\` 存了 cc-switch 那 9 个的备份，每个带 `.clawx-preinstalled.json`（说明这批是 ClawX 预装后你保留下来的）。
运行态：`D:\AI-Tool-State\vision-tool\` 有 `vision.json` 和 `last_response.txt`，证明 vision-tool 真的跑过。

### D. 项目级技能（12 个，跟着仓库走，不算全局安装）

| 位置 | 数量 | 内容 |
|---|---|---|
| `D:\_整理\03-项目源码\folia-major\skills` | 11 | Folia 音乐播放器项目专用：codebase-navigation、file-modularization、frontend-runtime-guardrails、glossary-alignment、kugou-provider-alignment、online-song-omni-routing、prepare-folia-release、readme-reference、reuse-project-utilities、settings-feature-integration、testing-strategy（均 2026-10-12） |
| `E:\OBsidian\高性价比人生指南\.upstream\HowToLiveBetter\skills` | 1 | `life-decision-guide`（2 文件，11-04）：用《高性价比人生指南》正文回答人生决策，按成本/收益/证据等级 A/B/C 排序并注明第几节第几条。上游 github.com/eternity4719/HowToLiveBetter |

### E. 你从市场安装的插件（WorkBuddy 国际版，6 个非内置）

证据：`C:\Users\Admin\.workbuddy-ai\plugins\installed_plugins.json`（version 2，55 个 key，其中 49 个属 workbuddy-builtin）

| 插件 | 市场 | 安装日期 | 版本 |
|---|---|---|---|
| `llm-wiki` | experts | 2026-09-17 | 1.0.1 |
| `agent-browser` | codebuddy-plugins-official | 2026-10-11 | 1.3.0 |
| `wecom-unified` | workbuddy-wecom-unified | 2026-10-18 | 1.1.10 |
| `document-skills` | cb_teams_marketplace | 2026-10-20 | 1.0.0 |
| `playwright-cli` | codebuddy-plugins-official | 2026-10-20 | 0.1.0 |
| `find-skills` | codebuddy-plugins-official | 2026-10-20 | 1.0.0 |

这些插件派生出约 30 个技能（weixinpay-pay/register/feedback、tencent-docs、tencent-saas-docs、ardot-design-core/design-to-code/poster/slides/ui-design、design-router、livestream-poster、workbuddy-sheetagent、workbuddy-sheet-generation、workbuddy-pptx、workbuddy-docx、brief-compose、design-token、doc-typeset、format-extract、generate-fillable-contract-html、html-review、html-to-doc、tdoc-orchestrator、pdf、pdfkit-py、library-office-edit 等）。它们不是你手写的，但确实是你选择安装的，所以列在这里。

### 汇总口径（00:14 脚本逐条核对）

- **去重后 60 个不同技能**：**自建 25**、**第三方引入 23**、**项目级 12**
  - 自建 25 = fs-* 13 + vision-tool + qoder-toolkit + Qoder 取证方法论 6 + .dsh 3 + obsidian-vault-validation + local-ai-handbook
  - 第三方引入 23 = webapp-building、dws、frontend-slides、requirement-translator、checkpoint、spider-king、wechat-miniapp-reverse、ppt-master、web-taste、darwin-skill、fullstack-dev、github、impeccable、ios-application-dev、skill-creator、docx、pdf、pptx、xlsx、find-skills、tavily-search、web-search、self-improving-agent
- **目录实例 113 份真实可用**（同一个技能被多个工具联接，所以实例数 > 60）：统一库实体 21 + QoderToolkit 实体 10 + .dsh 3 + .workbuddy 21 + .openclaw 29 + .workbuddy-ai 7 + .cc-switch 9 + .codex memories 1 + folia-major 11 + Obsidian 1；另 .claude / .agents / opencode 三处是整目录联接，各覆盖同一批 21 个
- **仍失效 29 个条目**：7 条断链 Junction（全在 `.qoder\skills`）+ 22 个空目录（`.workbuddy-ai\skills` 21 + `.qoder-cn\skills` 1）
- 完整逐条清单（145 行，含联接目标与失效标记）：[本机Skill清单.csv](<本机Skill清单.csv>)

---

## 三、扫描期间发生了什么（首轮结论已失效的部分）

首轮扫描（20:04–00:05）时 `D:\Skills` 和 `D:\QoderToolkit` **都不存在**，52 条联接全断。复核时发现状态变了，按文件时间戳还原：

| 时间 | 事件 | 证据 |
|---|---|---|
| 00:06:34 | WorkBuddy **国际版**重写技能缓存 | `.workbuddy-ai\.skill-list-cache.json` mtime，77087 字节 |
| 00:07:07 | WorkBuddy **国内版**重写技能缓存 | `.workbuddy\.skill-list-cache.json` mtime，29212 字节（首轮时是 76232 字节全零） |
| 00:08:41 | WorkBuddy 国内版重写设置 | `.workbuddy\settings.json` mtime，36356 字节（首轮时 38724 字节全零） |
| **00:10:55** | **`D:\Skills` 总联接被新建** → `\\?\D:\_整理\03-项目源码\Skills` | `os.lstat` created/mtime 均为 00:10:55 |
| 00:11 之后 | DSH 技能列表出现全部 21 个统一库技能 | 本会话技能目录变更通知 |

**结论**：两个 WorkBuddy 在 00:06–00:08 被启动过（所以根目录状态文件被重建、不再是全零），但那时总联接还没建，所以**两边的技能缓存里都没有那 21 个**——国内版缓存现在只有 23 条且全是 builtin，国际版 56 条里也没有 fs-*。要在 WorkBuddy 里看到这 21 个，需要再刷新/重启一次。

### 仍然存在的问题（未执行任何修复，等你确认）

**问题 1：`D:\QoderToolkit` 不存在 → Qoder 7 个技能全断**

`C:\Users\Admin\.qoder\skills` 下 7 条 Junction 全部指向 `\\?\D:\QoderToolkit\<名>`，逐个实测目标不存在。实体在 `D:\_整理\03-项目源码\QoderToolkit`。
修法：建 `D:\QoderToolkit` → `D:\_整理\03-项目源码\QoderToolkit` 的 Junction。**不要只改 .qoder\skills 里的 7 条**，因为 `qoder-toolkit\SKILL.md` 正文里硬编码了 `D:\QoderToolkit\...`（见 B 节）。
另：`.qoder-cn\skills` 是空的，需要补 7 条联接。

**问题 2：WorkBuddy 国际版那 21 个条目是空目录，不是联接**

`.workbuddy-ai\skills` 下 21 个条目（fs-*、dws、vision-tool、webapp-building、reverse-* 等）**没有 reparse 标记、0 子项**，mtime 2026-11-14。它们是真实的空目录，所以 `D:\Skills` 修好也救不了它们。
修法：先删掉这 21 个空目录，再按 `.workbuddy\skills` 的样子逐条建 Junction → `D:\Skills\<名>`。

**问题 3：`D:\Skills-disabled` 不存在**

README 里约定的「停用技能移入 `D:\Skills-disabled`」目录已不存在。目前没有技能被停用，所以暂不影响；但按 README 流程停用技能时会失败。

**问题 4：WorkBuddy 国内版仍有 1396 个 JSON 是全零字节**

复核改用**全量整文件读取**（不跳过任何子目录、只排除 node_modules/.git），结果：**1396 个全零 / 3109 个可读**。分布：

| 子目录 | 全零 | 可读 |
|---|---|---|
| `plugins` | 1175 | 2143 |
| `connectors-marketplace` | 155 | 309 |
| `changes-detail` | 26 | 33 |
| `cache` | 11 | 19 |
| `file-tree-manifests` | 9 | 15 |
| `changes-index` | 7 | 12 |
| `artifact-index` | 7 | 6 |
| `workspace` / `app` / `tasks` / `security` | 2 / 2 / 1 / 1 | 236 / 137 / 65 / 1 |
| **根目录（含 settings.json、.skill-list-cache.json）** | **0** | **18** |

抽样整文件验证：`app\app-config.json`(3710 B)、`app\cache\experts\manifest.json`(1204179 B)、`artifact-index\0cfa113e-….json`(1617 B)、`artifact-index\2f50b875-….json`(52720 B) —— 读到的字节数与文件大小一致，**非零字节数均为 0**，确认是真的全零，不是读取被截断。

对照 `.workbuddy-ai`：0 个全零。所以这是国内版这一个应用的数据被局部清零（典型成因：写入过程中断电/强杀，或同步工具截断），不是磁盘整体故障。根目录状态文件已在 00:07–00:08 被应用自己重建，**剩下的全零集中在插件包和连接器市场包里**，影响的是插件/连接器功能，不是技能目录本身。

> 口径说明：首轮报的「56 个全零」是**窄口径**（跳过了 cache / marketplaces / connectors-marketplace / native-runtimes 等目录，且跳过 >200 KB 的文件）。本次 1396 是全量口径，两者不矛盾，是范围不同。

### 附带发现：C 盘 13 个工具目录被整体重定向到 D 盘

`C:\Users\Admin` 下这 13 个目录本身是 Junction（reparse tag `0xa0000003`）→ `\\?\D:\DevCache\<同名>`：
`.codemoss`、`.codex`、`.dsh`、`.herdsman`、`.local`、`.marscode`、`.qoder`、`.qoder-cn`、`.qodersec`、`.trae-cn`、`.vscode`、`.workbuddy`、`.workbuddy-ai`

**所以 `D:\DevCache` 不是缓存副本，而是这些工具的真实活跃数据目录。** 扫描时如果只扫 C 盘不跟随联接，会漏掉全部这些工具；反过来，把 DevCache 当垃圾清掉会直接删掉 Codex、DSH、WorkBuddy、Qoder 的全部配置。

---

## 四、工具自带的（按你的要求只列清单，不展开）

| 工具 | 位置 | 数量 | 说明 |
|---|---|---|---|
| Codex 系统技能 | `.codex\skills\.system` | 5 | imagegen、openai-docs、review-agent、skill-creator、skill-installer；带 `.codex-system-skills.marker`。注意 `.codex\skills` 本身是真实目录，**没有**接入统一库 |
| Codex 插件市场克隆 | `.codex\.tmp\plugins`（含 .git） | ~300 | 插件市场仓库克隆，life-science-research 50 / vercel 47 / superpowers 14 / expo 13 / netlify 12 等，非你手写 |
| WorkBuddy 连接器市场 | `.workbuddy\connectors-marketplace`、`.workbuddy-ai\connectors-marketplace` | 870 / 302 | 市场目录包（linkfox 66、feishu 28、moka 24、weaver 18…）。**实测 `connectors\skills` 两边都是空的**，已安装连接器目录里只有 `.master.key` + `connector-states.json`，说明这些技能并未被安装启用 |
| WorkBuddy 内置技能 | `.skill-list-cache.json` 中 `source=builtin` | 国际版 18 / 国内版 23 | cloud-service、expert-manager、miora-* 4 个、workbuddy-office-routing、workbuddy-pdf、buddy-image-processing 等 |
| TRAE CN | `.trae-cn\builtin\global\skills`、`builtin_skills\`、`extensions\` | 61 | TRAE-code-review / debugger / generate-mini-app / security-review 等，全内置 |
| CodeMoss / HBuilderX | `.codemoss\skills\global` | 23 | uni-app / uniappx 系列，自带 |
| 钉钉 DWS | `.dws\skills` | 21 | mono（1 个主技能 + 40 余脚本）+ multi（19 个 dingtalk-* 子技能） |
| VSCode 扩展 | `.vscode\extensions\ms-python.vscode-pylance-2026.4.1\skills`、`ms-python.vscode-python-envs-1.42.0\skills` | 9 + 9 | 扩展自带 |
| VSCode Copilot 同步 | `.vscode\agent-plugins\vscode-synced-customization-agent-host-copilotcli-2030245134\356598809\skills` | 3 | agent-customization、migrate-customizations、troubleshoot |
| 牧羊人 Herdsman | `.herdsman\work\bundled-skills` | 9 | 自带；`.herdsman\work\skills` 为空（你没往里加） |
| IntelliJ Copilot | `.copilot\intellij-skills\debug` | 1 | 自带 |
| 剪映 | `D:\CapCut\9.7.1.4203\Resources\common_agent\skills` | 4 | 自带 |
| DeepSeek Harness | 打包在 `D:\DeepSeek Harness\resources\app.asar`（209 MB）内 | — | 自带技能不落磁盘；`.dsh\plugins` 下只有 `dsh-market` |

---

## 五、查过但确认没有技能的工具

**目录存在、但没有任何 skills 目录或 SKILL.md**（深度 3 逐层走查确认）：
`.lingma`（通义灵码）、`.marscode`、`.codebuddy`、`.continue`、`.qmind`、`.zcode`、`.hypomux`、`.antigravity-ide`、`.kimi-code`、`.lyra-cli`、`.sheetagent`、`.tmeet`

**有 skills 目录但是空的**：`C:\Users\Admin\Doubao\skills`、`.herdsman\work\skills`、`.workbuddy\connectors\skills`、`.workbuddy-ai\connectors\skills`、`.qoder-cn\skills`

**本机根本没有这些工具的用户目录**：`.antigravity`、`.codeium`、`.windsurf`、`.cursor`、`.aider`、`.clacky`、`.cmux`、`.trae`、`.kiro`、`.zed`、`.void`、`.augment`、`.gemini`、`.iflow`、`.qwen`、`.zhipu`、`.tabnine`、`.supermaven`、`.mcp`

**AppData\Roaming、AppData\Local、ProgramData、Program Files、Program Files (x86)** 深度 6 扫描：**0 个 SKILL.md**。技能全部集中在用户 dot 目录和 D/E 盘。

---

## 六、扫描方法与可复现脚本

全部脚本在 [_scan/](_scan/)，解释器用 `C:\Users\Admin\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe`。

| 脚本 | 作用 |
|---|---|
| [_scan/scan_skills.ps1](_scan/scan_skills.ps1) | 全盘枚举 skills/skill 目录与所有 SKILL.md，产出 3 个 JSON |
| [_scan/analyze.py](_scan/analyze.py) | 按技能根聚合、找空根、找不在任何根下的 SKILL.md |
| [_scan/map.py](_scan/map.py) | 1929 个 SKILL.md 按工具 home 分桶计数 |
| [_scan/extract_fm.py](_scan/extract_fm.py) | 解析 YAML frontmatter（含 `\|`/`>` 块标量与续行），返回 `(name, desc, title)` |
| [_scan/user_report.py](_scan/user_report.py) | 逐技能统计文件数/体积/LICENSE/PROVENANCE/mtime/reparse，产出 user_skills.json |
| [_scan/links_py.py](_scan/links_py.py) | 用 `st_reparse_tag` + `os.readlink` 精确判定 Junction 与目标 |
| [_scan/devcache_map.py](_scan/devcache_map.py) | 列出 C 盘所有被重定向的 home 与 DevCache 布局 |
| [_scan/skillcache.py](_scan/skillcache.py) | 解析两个 WorkBuddy 的 `.skill-list-cache.json`，逐条核对 filePath 是否真实存在 |
| [_scan/plugins_state.py](_scan/plugins_state.py) | 列出非内置市场的已安装插件 |
| [_scan/zero_check.py](_scan/zero_check.py) | 全零 JSON 检测（窄口径：跳过 cache/marketplaces 等、跳过 >200 KB） |
| [_scan/zero_full.py](_scan/zero_full.py) | 全零 JSON 检测（**全量口径**：整文件读取、按顶层子目录分组、抽样验证非零字节数） |
| [_scan/probe_homes.py](_scan/probe_homes.py) | 对 12 个候选工具 home 深度 3 走查 |
| [_scan/deep_appdata.py](_scan/deep_appdata.py) | AppData / Program Files 深度 6 扫描 |
| [_scan/reverify.py](_scan/reverify.py) | **复核**：重测 D:\Skills / D:\QoderToolkit 与 11 个技能根的联接与 SKILL.md 存在性 |
| [_scan/reverify2.py](_scan/reverify2.py) | **复核**：取联接创建时间戳，与缓存重写时间对比，还原状态变化时间线 |
| [_scan/make_csv.py](_scan/make_csv.py) | 汇总全部技能根（含断链与空目录）产出 145 行清单 CSV，并统计分类与去重数 |

**本轮踩到并验证的坑**：

1. `.ps1` 里写中文路径必须 UTF-8 **带 BOM**。本次 `recheck_links.ps1` 用无 BOM UTF-8 写入，PowerShell 5.1 按 GBK 解码，`D:\_整理\03-项目源码` 变成 `D:\_鏁寸悊\03-椤圭洰婧愯爜`，报出**假的 MISSING**。改用 Python 处理中文路径后正常。结论：涉及中文路径一律走 Python，不要走 .ps1。
2. PowerShell 5.1 的 `Get-Item .LinkType` 对某些 Junction 返回空字符串但 `.Target` 有值，容易误判成「不是联接」。可靠判据是 Python `os.lstat(p).st_reparse_tag == 0xA0000003`（Junction）或 `0xA000000C`（符号链接），再用 `os.readlink` 取目标。`os.path.islink()` 对 Junction 返回 False，不可用。
3. 用 `os.path.isdir()` 过滤技能根的子项会**漏掉断链 Junction**（断链的 isdir 为 False），导致整个 `.workbuddy\skills`、`.qoder\skills` 被跳过、统计凭空少几十条。必须先判 reparse 再判 isdir。
4. **环境会在扫描期间变化**：本次首轮与复核之间，用户新建了 `D:\Skills` 联接、两个 WorkBuddy 重写了状态文件。所以「断链」这类结论必须带时间戳，交付前重新实测一次，否则会把已经修好的问题报成故障。

**判据纪律**：本报告里所有「不存在」都用 `os.lstat` / `Test-Path` 实测过；所有「技能失效」都用「联接目标 exists=False」+「工具自己的 skill-list-cache 里没有该名字」双重确认；所有「已恢复」都用「SKILL.md 真实可读」+「DSH 技能列表已出现」双重确认。没有凭名字或印象推断。
