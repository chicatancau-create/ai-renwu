# Hyperdown 接入每日签到平台

- 日期：2026-12-07
- 标签：签到平台、桌面自动化、UIA、Wails、WebView2、desktop_uia
- 状态：【部分验证】链路打通并试运行通过；未签态真实点击未实测
- 一句话总结：为不开调试端口的 Wails/WebView2 客户端 Hyperdown 新增第四种引擎 `desktop_uia`（Windows UIA 点击），登记为每日签到任务并启用，试运行判定「今日已签」。

## 目标与结论

把 Hyperdown 客户端接入本机「AI 一键签到平台」，纳入每日定时签到调度。

- 平台原有三引擎：`desktop_cdp`（Electron + CDP 调试端口）、`http`、`browser_flow`。本次新增第四引擎 `desktop_uia`。
- 运行库已登记任务：slug `hyperdown`，engine `desktop_uia`，domain `desktop:hyperdown`，enabled `True`，定时每天 10:15、随机延后上限 300 秒。
- 试运行（dry-run）链路打通：3 秒内等内容渲染，判定 already「今天已经签过，今日获得 1.00 GB」，4.7 秒完成，本次启动的 7 个进程全部关闭、无残留。
- 【未验证】未签态的真实 Invoke 点击：当天客户端已签、按钮禁用，点击成功路径留待下次首次未签时观察。

## 核心方案与决策

### 客户端画像（实测）

- Hyperdown 是 **Wails v2 + WebView2 生产包**：单文件 Go 二进制，窗口类 `WailsWebviewWindow`，进程名 `Hyperdown`。
- 本地数据目录含 `session.json`、`settings.json`、`logs/webview2`。
- 默认程序路径（工作区外，供配置参考）：`D:\_整理\01-软件\04-网络与下载\hyperdown-client-windows-amd64\Hyperdown.exe`。

### 否决的两条路线

1. **CDP 路线不可行**：先后用环境变量 `WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS=--remote-debugging-port=9888` 和命令行直传 `--remote-debugging-port=9889` 启动，WebView2 主进程命令行均不含调试端口、端口未监听；壳代码显式设置了 AdditionalBrowserArguments，覆盖环境变量。原有 `desktop_cdp` 引擎无法接管。
2. **HTTP 直连 / token 解密路线不可行，且违背平台「不碰登录凭证」原则**：远端接口为 `https://hyperdown.net/api/v1`，签到 `POST /me/checkins`，状态 `GET /me/snapshot`，流量 `GET /me/traffic-ledger`，刷新 `POST /auth/refresh`。但本地 `session.json` 是 `hyperdown-local-vault:v1:<base64>` 加密保管库（547 字节密文，AES-GCM 随机字节无 JSON 结构）；主密钥存在 Windows 凭据管理器。枚举 nonce 布局、key 派生、AAD 组合均解密失败，未继续逆向。

### 采用路线：desktop_uia（Windows UI Automation 点击）

- 用 `uiautomation` 库从 WebView2 读控件树，定位签到按钮并触发 InvokePattern；不读取、不代填登录凭证。
- 模块结构：provider 注册表 + 同步 runner（跑在桌面线程池）+ UIA 封装（延迟导入依赖，非 Windows 或缺包时只在真正跑桌面任务时报清晰错误）。
- 状态映射：signed / already / would_sign / busy / auth / need_manual / failed。

## 验证记录

- 【通过】后端 `compileall` 编译无错误。
- 【通过】后端可跑单测 54 项通过：`test_models`、`test_units`、`test_curl_privacy`、`test_task_file`、`test_task_intake`、`test_task_file_ui`、`test_http_engine`。
- 【通过】前端 `npm run build`（含 tsc 类型检查）成功，产物含新引擎标识与中文标签「桌面自动化」。
- 【通过】运行服务健康 `ok=true, scheduler=true`；任务列表 5 个，`hyperdown` 为 `desktop_uia`、enabled、`ALREADY_SIGNED`。
- 【通过】hyperdown dry-run 日志：启动前 NOT_RUNNING → 启动客户端 → offscreen 静默 → 等界面就绪 → 判定 already「今天已经签过，今日获得 1.00 GB」→ 关闭 7 进程无残留。
- 【未执行】`test_browser_engine`（需 Playwright）、`test_ai_live`（需 LLM）、全量 e2e。
- 【未验证】未签态 Invoke 点击成功路径；登录过期界面的 UIA 归类。

## 踩坑（问题 → 根因 → 解法 → 验证 → 边界）

### 1. SW_HIDE 隐藏窗口导致 UIA 树建不起来

- 现象：首次 dry-run 60 秒「界面没就绪」超时。
- 根因：启动时用 `SW_HIDE` 的 STARTUPINFO，WebView2 在隐藏窗口里不渲染，UIA 控件树一直为空；而离屏挪窗（-32000,-32000）不破坏 UIA（实测离屏后控件数不变）。
- 解法：UIA 引擎 `_launch` 不传 SW_HIDE 的 STARTUPINFO（`startupinfo=None`），静默交给 hider 的 offscreen 挪窗；窗口先正常渲染再移出屏幕。
- 验证：修复后 3 秒就绪，dry-run 判 already。
- 边界：仅适用于 WebView2/Wails 这类内容渲染依赖可见窗口的客户端；Electron CDP 路线仍用原隐藏方式。

### 2. 首屏异步渲染，过早就绪判定误判「找不到按钮」

- 现象：就绪只判「窗口有任意子控件」，首屏 2 秒时只有边框按钮（最小化/最大化/关闭），快照里既无已签标记也无待签按钮，直接判失败；内容约 6 秒才渲染出来。
- 根因：内容控件晚于窗口边框出现，就绪信号取错了。
- 解法：provider 就绪判定等内容标记出现（按钮/文本含「签到、首页、网盘、流量、传输」任一）；`run` 内再设 15 秒轮询兜底，期间命中登录线索直接归类 auth，超时仍无结论才 fail。
- 验证：对照探测 2s（3 按钮/9 文本）、6s（16 按钮/61 文本）、12s（稳定）；修复后 dry-run 等到内容再判定。
- 边界：内容标记词是按本机 Hyperdown 当前 i18n 文案选的；若客户端改版换导航文案，需补标记词。

### 3. InvokePattern.Invoke() 无返回值，不能 bool(None)

- 根因：`Invoke()` 本身返回 `None`，`bool(None)` 恒为 False，会把成功调用误判失败。
- 解法：包 try/except，调用不抛异常即返回 True。
- 边界：UIA 把按钮禁用/不可点的情况在上游先查 `IsEnabled`，不依赖 Invoke 返回值。

### 4. UIA 控件引用不能跨轮缓存

- 窗口重启后旧的 UIA 元素引用会失效；所有控件引用只在单次动作内重新获取，点击前按文案重新定位一次。

## 可复用内容

### 新增一个 Wails/WebView2 桌面客户端（desktop_uia 接入套路）

1. 在 `backend/app/engines/desktop_uia/providers/` 下写一个 provider 类，参照 `hyperdown.py`：约定窗口名/窗口类/进程名/默认 exe，`wait_ready` 等内容控件，`run` 判定已签/待签并 Invoke。
2. 在 `desktop_uia/providers/__init__.py` 的 `PROVIDERS` 注册表登记一行。
3. 用 JSON 建任务：`{"engine":"desktop_uia","domain":"desktop:<key>","provider":"<key>"}`。
4. 改变状态前先调 `ctx.before_mutation("说明")`。
5. 启动脚本不能用 SW_HIDE；静默用 offscreen 挪窗。

### 关键环境事实

- venv：`D:\AI-Tool-State\ai-checkin-platform\.venv`（Python 3.12）；平台只绑 `127.0.0.1:18900`，本机 Bearer JWT 取 `GET /api/v1/auth/token`。
- 本机 `G:\AIrenwu` 带 Low 完整性标签，从那里启动的桌面客户端可能启动即崩；venv 必须建在不带 Low 标签的目录（如 `D:\AI-Tool-State`）。
- 依赖声明：`uiautomation>=2.0.29; sys_platform == 'win32'`（传递依赖 comtypes）。

## 交付物与关联

项目根：`02_项目代码/ai-checkin-platform/`。

- 新增模块 `backend/app/engines/desktop_uia/`：`uia.py`、`engine.py`、`runner_sync.py`、`providers/__init__.py`、`providers/base.py`、`providers/hyperdown.py`。
- 接入点修改：`backend/app/engines/__init__.py`、`recipe/dsl.py`、`api/tasks.py`、`core/concurrency.py`、`seed.py`、`models.py`。
- 前端：`frontend/src/api.ts`（引擎联合类型 + 标签）、`frontend/src/pages/TaskEditor.tsx`（桌面类统一走 JSON 编辑）。
- 示例与文档：`examples/tasks/desktop_uia.json`、`examples/tasks/README.md`、`README.md`、`tools/e2e.py`。
- 依赖锁定：`pyproject.toml`、`uv.lock`。
- 关联历史：`2026-12-01_签到平台重构与一键启动`（平台三引擎基座）、`2026-12-01_签到静默与TRAE接入`（CDP 静默与 IPC）。

## 风险与下一步

- 【未验证】未签态点击：下次客户端当天处于未签状态时，先在面板对 Hyperdown 点「试运行（只检测）」确认能识别待签按钮；再正式跑一次，验证点击后界面变为已签到并记录奖励流量。
- 待签按钮匹配规则宽松：按钮名含「签到」且不含「已签到」；原始控件名写进 evidence，文案变化时便于自愈。
- 登录过期归类靠关键词粗判（登录过期/重新登录/扫码登录/请先登录/登录已失效），真实过期界面未实测。
- 遗留：会话期间存在两个历史重复的 `launcher.pyw` 守护进程，守着当前面板窗口，未擅自杀掉；关闭面板窗口时会触发优雅退出（第二次为空操作）。
- 回滚：删除运行库中 `hyperdown` 任务即停止其调度；代码侧回退本次新增的 `desktop_uia/` 模块及上述接入点，不影响原有 CDP/HTTP/浏览器任务。
