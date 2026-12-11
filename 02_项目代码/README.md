# 02_项目代码 · 项目索引

> 本目录放**可复用/在用的工具项目源码**（区别于 01_任务归档 的一次性任务产出）。共 **11** 个目录（2026-12-11 实测校准）。
> 白名单入库：vslang-probe / preview-fixture / dsh-preset-switcher / gemini-pack / ai-daily-checkin（见根 `.gitignore`）；
> 其余项目默认不入库（含隐私配置或仍在演进），要入库需先过密钥扫描再改 `.gitignore`。

## ⚠ 活体依赖（搬动/删除前必查）
- **dsh-preset-switcher** 被 DSH profile 以 `link:` 方式引用：`C:\Users\Admin\.dsh\profiles\desktop\package.json` 指向本目录，`node_modules` 内是 Junction。**不可移动/删除/改名**，否则 DSH 桌面端预设切换插件失效。

## 项目清单

| 项目 | 是什么 | 入口 / 关键件 | 状态 |
|---|---|---|---|
| dsh-preset-switcher ⚠ | DSH 插件：在已开始的会话里切换智能体预设（模式）。`@local/dsh-preset-switcher` v1.0.0 | package.json（exports index.js/client.js/locale/icon；dsh.bundle.patch=cordis.patch.yml；client web immediately） | 活体，被 desktop profile link: 引用；**已入库** |
| ai-daily-checkin | AI 产品每日签到自动化：豆包 / Qoder 国际版 / WorkBuddy 中国版，走 CDP 驱动本机已登录客户端，签完自动关进程 | `一键签到.bat`（双击入口）+ `checkin.py`（主流程）+ `providers/`（一产品一文件，加产品不用改主程序）+ `cdp.py`（纯标准库 WebSocket/CDP）+ `launcher.py`（启停进程）+ `config.json` | 在演进；**已入库**；2026-12-01 从桌面迁入，全量实测 52 秒三端全绿 |
| dsh-llm-stream-repair | DSH 断流报错重试策略修复插件 | `index.js` + `cordis.patch.yml` + `tools/` | 插件；未入库 |
| dsh-session-json-fix | DSH 会话日志 `system/message` 段落 order 损坏的排查、修复与归档 | `Apply-DshSessionJsonFix.ps1` + `patches/` + `tools/` + `evidence/` + `README.md` | 工具；未入库 |
| dsh-tools | DSH 杂项小工具合集 | `dsh_plugin_version_check.py`（插件版本检查） | 工具；未入库 |
| douyin-group-collector | 抖音群消息收集器（路线 A）：替用户检索收集群消息 | `README.md`（目标与路线）+ `collector/` + `config.json` + 两份 `AUDIT-*.md` | 在演进；未入库（含登录态与 config） |
| gemini-pack | Gemini 双仓库数据包构建器 | `_build_pack.py`（构建入口）；00/01/02-*.md 为派生快照（gitignore 排除） | 工具；**已入库** |
| preview-fixture | ppt-master svg_editor 的预览夹具 | `svg_output\slide_01.svg`；配套 `脚本库\08_实验与预览\preview-fixture-test.ps1`（端口 8765，server 在 D:\QoderToolkit\ppt-master\scripts\svg_editor\server.py） | 夹具；**已入库**；测试脚本解释器 D:\PyCharm\Python\python.exe 已消失，下次用需换解释器 |
| vslang-probe | VSLANG 1033 是否把 MSVC 诊断切成英文的 A/B 实验 | bad.cpp / varA.bat / varB.bat / logA.txt / logB.txt | 实验夹具；**已入库**；结论见手册 `03-通用\03-调试与验证\踩坑-VSLANG1033未把MSVC诊断切成英文.md` |
| ai-checkin-platform | AI 一键签到平台（RFC v2.3）：FastAPI + 暗色 React 面板 + 三引擎（desktop_cdp 接管 4 个客户端 / http / browser_flow）+ AI 生成配方与自愈；DeskBox「AI每日签到」一键启动，关窗全部退出 | `scripts\launcher.pyw`（一键启动）+ `backendpp\`（服务）+ `frontend\`（面板）；venv 必须在 `D:\AI-Tool-Statei-checkin-platform\.venv`（本目录带 Low 完整性标签） | 2026-12-01 新建；未入库（.gitignore 白名单未放行） |

| midnight-palette | Chrome 自动护眼柔光插件 v1.1.3 | Manifest V3；跟随系统处理白色、高亮和荧光色；墨绿灰/暖灰；深色页面局部柔化；只改颜色不改布局；转换完成即停止写入 DOM；悬停/动态面板走优先队列；读写分离 + 时间预算 6ms/帧 + 分帧认领整页，长任务与页面基线持平 | 2026-12-05；完整源码、图标、20 项单测、14 项 Chrome 端到端验收；运行目录 `D:\Browser-Extensions\midnight-palette`；**本地插件，未入库** |

## 备注
- KaihongOS 项目**尚未建**：安装镜像在 `H:\下载\KaihongOS桌面版（x86）6.1试用版安装镜像包\`，需要时再立项。
- 本目录只放项目源码；项目相关的一次性报告/证据仍归 01_任务归档 对应任务夹。
- 项目自身依赖（`node_modules/`）与构建产物**不入库、不备份**，需要时 `npm install` 重建。
- `ai-daily-checkin` 的 `logs/`、`报告_*.md` 属运行产物，已被项目内 `.gitignore` 排除。
