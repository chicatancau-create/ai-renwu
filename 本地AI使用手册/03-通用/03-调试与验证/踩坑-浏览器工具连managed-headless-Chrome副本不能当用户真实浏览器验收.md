---
title: "Browser 工具可能连的是独立 managed headless Chrome：副本里的 localStorage/截图不能当用户真实浏览器验收"
date: 2026-12-15
domain: common
category: "调试与验证"
status: verified
severity: medium
stack: [Windows 11, Google Chrome, CDP, Browser Use / agent-desktop, localStorage]
tags: [浏览器, Chrome, headless, managed-profile, localStorage, 验收, 假阳性, 误导]
---

# 问题：把模板写进 managed headless Chrome 却宣称用户浏览器已完成

## 一句话结论

Browser 工具可能连接的是独立 `managed-chrome` 无头实例（独立 `--user-data-dir`），不是用户正在用的 Chrome 默认 profile；在副本里看到的 localStorage 数据或页面截图只能证明「这份副本里有」，不能当用户真实浏览器交付的验收证据。涉及用户浏览器状态（模板/书签/localStorage/Cookie/扩展）时，必须先核对真实窗口的进程、命令行与 profile。

## 触发条件与影响

- 项目或功能：给 KVMem 控制台「我的模板」预置 5 套模式模板，写入浏览器 localStorage。
- 环境与版本：Windows 11；Google Chrome 159；Browser 工具（BrowserTabs/BrowserInspect）连接本机 Chrome；同一时间另有用户的可见 Chrome 窗口与一个 `--headless=new` 的 managed Chrome。
- 触发条件：用 `BrowserTabs`/`BrowserInspect` 直接操作 `target=chrome`，未先核对它连的是哪个 Chrome 进程与 profile。
- 影响范围：助手把模板写进了 managed headless Chrome 的独立 profile，并在该副本里回读「5 套模板可见」，向用户宣称完成；用户真实 Chrome 截图显示「还没有个人模板」，交付实际未完成，且浪费了一轮排查。

## 复现步骤

1. 前置条件：用户已有一个可见 Chrome 窗口（默认 profile）；另有一个由工具/宿主启动的 managed headless Chrome（独立 `--user-data-dir`）。
2. 操作或命令：用 `BrowserInspect` 对 `target=chrome` 执行 `localStorage.setItem('kvmem-launch-templates-v1', ...)`，再读回 `templates.length === 5`。
3. 预期结果：用户可见 Chrome 的「我的模板」出现 5 套模板。
4. 实际结果：副本内读回为 5 套且可点击切换；用户真实 Chrome 页面仍显示「还没有个人模板」。

## 证据

脱敏后的实测观察（2026-12-15）：

```text
进程命令行里同时存在两个 Chrome 主进程：
  ① 用户可见 Chrome：--profile-directory=Default --source-shortcut-location=taskbar
  ② managed Chrome：--user-data-dir=<工具数据目录>\browser-profiles\managed-chrome
                    --remote-debugging-port=0 --headless=new ... about:blank

BrowserTabs action=list target=chrome → 仅 1 个 about:blank 标签页（属于 managed 实例），
不是用户截图里正在看的 KVMem 页面。

BrowserInspect 在 managed 页面执行后读回：
  templates 5 套（mode-speed/agent/vision/vision-off/quiet）全部可解析
用户截图（真实 Chrome）：我的模板 → 「还没有个人模板。点击页面顶部“另存为模板”保存当前设置。」
```

注意：Browser 工具页面返回的 `localStorage` 只对应它连着的那个 Chrome 实例与 profile，不代表其他 Chrome 进程。

## 根因分析

- 已确认的根因：Browser 工具绑定的是宿主启动的 managed headless Chrome（独立 `--user-data-dir`）；用户真实 Chrome 使用默认 profile，且未开启 `--remote-debugging-port`，两者 profile、localStorage、标签页完全隔离。写进副本的 localStorage 不会进入用户真实 profile。
- 排除过的假设：不是 KVMem 页面缓存未刷新（刷新 managed 副本仍可见模板）；不是模板数据格式问题（同一份脚本在副本内通过校验）。
- 问题归属：本次操作/验收流程引入（把工具副本当成了用户真实浏览器）。

## 最小修复

1. **不强行改用户正在用的 Chrome profile**：运行中的 Chrome 会锁住 LevelDB，直接改文件可能损坏；也不要为验收去抢占用户前台。
2. 当时采用的交付方式：新增一个本机入口 `http://localhost:18211/monitor/#config`，由 `04_产物/template_console.py` 代理原控制台 `127.0.0.1:18199`，并在 `/monitor/` HTML 注入「合并 5 套模板到 `kvmem-launch-templates-v1`」脚本；用户打开该入口即可在真实 Chrome 里写入模板。
3. 如必须直接操作真实 Chrome：先确认 `list-windows` 找到的用户 Chrome 窗口 PID 与 `Get-CimInstance Win32_Process` 命令行；只有 Chrome 带调试端口并明确连到该实例时才能用 CDP 操作；否则用 agent-desktop/窗口语义操作或让用户手动打开入口。

## 验证记录

- [x] 进程与窗口核对：`list-windows` 显示可见 Chrome PID 与 managed Chrome PID 不同；两者命令行确认一个是 Default profile，一个是独立 managed `--user-data-dir` + `--headless=new`。
- [x] 反证：用户截图显示真实 Chrome「还没有个人模板」，与副本内 5 套模板形成直接矛盾。
- [x] HTTP 验证：`localhost:18211/monitor/` 返回 200，HTML 含 `kvmem-launch-templates-v1` 注入脚本与 5 个模板 ID（`02_证据日志/template-console-http-check.json`）。
- [ ] 真实 Chrome 窗口回读：未取得用户真实窗口里 5 套模板显示的截图/无障碍树；归档时仍标【未验证】（仅有间接迹象：服务运行参数与模板②一致）。

## 可复用规则

1. **验收用户浏览器状态前先核对「连的是哪一个 Chrome」**：`list-windows`/`Get-CimInstance Win32_Process -Filter "Name='chrome.exe'"` 看命令行；出现 `--user-data-dir=...managed-chrome` 或 `--headless=new` 即不是用户默认 Chrome。
2. **managed headless 副本只用于验证页面逻辑**（模板切换、表单校验、预览），不能用来证明用户浏览器已写入；报告里必须注明验证载体。
3. **浏览器本地存储按 profile 隔离**：localStorage/Cookie/IndexedDB 都随 profile 走；用户默认 Chrome 运行中时不要直接改其 LevelDB，改用带注入的本机入口或请用户操作。
4. **交付证据优先看用户真实窗口**（用户截图、真实窗口的 UIA/PrintWindow 回读），或明确标【未验证】；不要把工具副本截图当作用户已看到。
5. 用户正在用电脑时不抢前台；需要用户打开入口时给可复制 URL，并在剪贴板/回复里给清晰步骤。

## 适用范围与不适用范围

- 适用：任何经 Browser 工具/自动化向用户浏览器写入配置或读取状态的交付（模板、书签、扩展设置、localStorage 等）。
- 不适用：纯 HTTP API/服务端验证，或明确只测 managed 测试浏览器的自动化测试（此时应注明测试载体）。

## 剩余风险

- 用户真实 Chrome 是否已通过 `localhost:18211` 显示 5 套模板，仍缺直接回读证据；需用户打开入口确认或提供截图。
- `template_console.py` 依赖原控制台 `18199` 在线；原控制台退出时新入口不可用。端口 18201 曾被系统拒绝绑定（`PermissionError [WinError 10013]`），已改用 18211。

## 关联

- 相关记录：`03-通用/03-调试与验证/经验-Chrome158本地扩展验收走CDP管道加载.md`（独立 profile + CDP 管道做隔离验收，强调不接管用户浏览器）。
- 相关分类：`03-通用/03-调试与验证`
- 相关代码、命令或文档：`01_任务归档/2026-12-14_KVMem部署与性能极限调优/01_报告/2026-12-14_KVMem部署与性能极限调优.md` 第 8.2 节；`04_产物/template_console.py`；`04_产物/模板入口说明.md`；`02_证据日志/template-console-http-check.json`
