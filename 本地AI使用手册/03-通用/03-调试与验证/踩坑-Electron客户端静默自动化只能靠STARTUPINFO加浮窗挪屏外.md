---
title: "Electron/Chromium 客户端静默自动化：藏窗口只能靠 STARTUPINFO 加浮窗挪屏外"
date: 2026-12-01
domain: common
category: 调试与验证
status: verified
severity: low
stack: ["Windows", "Electron", "Chromium", "CDP", "Python", "ctypes"]
tags: ["窗口隐藏", "静默运行", "CDP", "Electron", "签到自动化", "exit_type"]
---

# 问题：Electron/Chromium 客户端做后台自动化时老抢前台、还弹「要恢复页面吗」

## 一句话结论

让 Electron 客户端「后台跑不露脸」只有一条路走得通：**启动用 `subprocess.STARTUPINFO` 把 `wShowWindow` 设成 `SW_HIDE(0)`，启动后开线程轮询 `EnumWindows` 把后续冒出来的窗口分流处理（宽 ≥200 用 `ShowWindow(SW_HIDE)`，宽 <200 的小浮窗只能 `SetWindowPos` 挪到 `-32000,-32000`）**。
`--start-minimized`、`--window-position=-32000,-32000`、`SW_SHOWMINNOACTIVE(7)` 三种常规做法在豆包上**实测全部无效**。
另外硬杀 Chromium 壳会把 `Preferences` 里的 `profile.exit_type` 写成 `"Crashed"`，下次启动必弹「要恢复页面吗」并多开一个浏览器窗口——**杀之前先发一条 CDP `Browser.close`** 就干净了。

## 触发条件与影响

- 项目或功能：`G:\AIrenwu\02_项目代码\ai-daily-checkin`（每日签到，CDP 驱动本机 Electron 客户端：豆包 / Qoder 国际版 / WorkBuddy 中国版 / TRAE CN）
- 环境与版本：Windows 11 / Python 3.15.2 / 豆包 `D:\Doubao\app\Doubao.exe`（Chromium 147.0.7727.149，AI 助手 + 浏览器二合一）/ PowerShell 7
- 触发条件：定时任务后台拉起客户端并操作用户界面，希望「像没启动过一样」
- 影响范围：抢焦点会打断用户正在输入的窗口；恢复页面气泡 + 多开的浏览器窗口会让用户以为中了流氓软件

## 复现步骤

1. 前置条件：豆包登录态有效；`D:\Doubao\app\Doubao.exe`
2. 操作或命令：
   ```powershell
   Start-Process 'D:\Doubao\app\Doubao.exe' -ArgumentList '--window-position=-32000,-32000','--window-size=1280,800'
   Start-Sleep -Seconds 14
   # 枚举可见顶层窗口
   ```
3. 预期结果：窗口不在屏幕上
4. 实际结果：`EnumWindows` 仍列出可见窗口「豆包」——Chromium 把坐标钳制回可见区域；换成 `--start-minimized` 同样无效（`min=0`）

## 证据

- 方案对照（2026-12-01 实测，14 秒后统计可见窗口数）：

  | 方案 | 结果 |
  |---|---|
  | `--start-minimized` | 2 个可见窗口，`min=0`，没最小化 |
  | `--window-position=-32000,-32000 --window-size=1280,800` | 主窗口照常在屏幕中央（坐标被钳制） |
  | `STARTUPINFO.wShowWindow = SW_SHOWMINNOACTIVE(7)` | 2 个可见窗口 |
  | `STARTUPINFO.wShowWindow = SW_HIDE(0)` | 主窗口零闪现 |
  | 上述 + 20ms 轮询隐藏 | 剩余一个 `hwnd=4853202 vis=1 Chrome_WidgetWin_1 rect=(1990,920,52x52)` 浮窗 |

- 浮窗身份：`WS_POPUP`、`exStyle=0x00200088`、52×52，是豆包右下角的签到悬浮气泡。
- 浮窗用 `ShowWindow(SW_HIDE)` 后约 2 秒自己显示回来，形成「隐藏 → 重现」闪烁；改用 `SetWindowPos(-32000,-32000)` 后不再回来。
- `Preferences` 崩溃标记：`C:\Users\Admin\AppData\Local\Doubao\User Data\Default\Preferences` 中 `profile.exit_type = "Crashed"`（顶层无该键，`profile.exited_cleanly` 实测不存在）。
- 优雅关闭实测：先 `cdp.browser_call(port, "Browser.close", {})`（返回 `{}`，进程不退但写盘）再 `taskkill /F /T`，重启后可见窗口只剩 1 个「豆包」，恢复气泡消失，`profile.exit_type` 变为 `"Normal"`。两次复现。
- 隐藏不影响自动化：隐藏后 `document.visibilityState="hidden"`、`document.hidden=true`，但 `window.innerWidth=1411 / innerHeight=829` 不变，DOM 可读可点。
- 端到端验收：0.05 秒粒度采样，豆包主窗口在屏 0 秒，52×52 浮窗在屏约 0.05 秒（一帧，肉眼不可见）。

## 根因分析

- 已确认的根因：
  1. Chromium 对 `--window-position` 做可见性钳制，屏幕外坐标会被拉回；`--start-minimized` / `SW_SHOWMINNOACTIVE` 只影响显示状态位，Electron 主进程创建窗口时显式 `show()` 会覆盖它。
  2. 豆包是双进程模型：主窗口之外还有一个独立的 52×52 悬浮窗（签到气泡），由程序自己维护可见性，隐藏会触发它重新显示。
  3. `taskkill /F` 不给 Chromium 走正常退出流程，`exit_type` 停在 `"Crashed"`，下次启动走会话恢复分支，弹恢复气泡 + 打开 `doubao://new-tab-page`。
- 排除过的假设：
  - ✗ 「DSH 侧有 browser/webview 插件在开浏览器」——查无此插件；实测弹窗是豆包自己开的
  - ✗ 「系统默认浏览器被豆包抢了」——`HKCU\...\http\UserChoice` 仍是 `ProgId=ChromeHTML`
  - ✗ 「豆包 exe 带 `--silent`/`--tray`/`--background` 开关」——内嵌参数扫描只有 `--database` `-create-browser` `-started` `-tab` `-viewer-open-request-start-time` 等，无静默类开关
- 问题归属：环境或依赖（Chromium/Electron 行为），非脚本 bug

## 最小修复

`G:\AIrenwu\02_项目代码\ai-daily-checkin\launcher.py` 三处：

```python
startupinfo = subprocess.STARTUPINFO()
startupinfo.dwFlags |= subprocess.STARTF_USESHOWWINDOW
startupinfo.wShowWindow = 0          # SW_HIDE；别用 subprocess.SW_HIDE（RUNAS 下不存在）

p = subprocess.Popen(cmd, cwd=os.path.dirname(provider.exe) or None,
                     env=sanitize_env(),
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                     creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
                     startupinfo=startupinfo)
if getattr(provider, "silent", False):
    p.hider = WindowHider(os.path.dirname(provider.exe), interval=0.02, log=log).start()
```

```python
def hide_windows_once(exe_dir, done=None):
    """按 exe 目录匹配进程；大窗口隐藏，小浮窗挪到屏幕外。"""
    prefix = os.path.normcase(os.path.abspath(exe_dir)) + os.sep
    for hwnd, pid in list_visible_windows():          # EnumWindows + IsWindowVisible
        if done is not None and hwnd in done:
            continue
        img = _pid_image(pid)                          # QueryFullProcessImageNameW
        if not img or not os.path.normcase(img).startswith(prefix):
            continue
        left, top, w, _h = _win_rect(hwnd)
        if w and w < 200:                              # 小浮窗 → 挪屏外
            _user32.SetWindowPos(hwnd, 0, -32000, -32000, 0, 0,
                                 SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE)
        else:                                          # 大窗口 → 隐藏
            _user32.ShowWindow(hwnd, 0)
        if done is not None:
            done.add(hwnd)
```

```python
def kill(names, wait=8.0, exe_dir="", port=None, log=None):
    if port:
        try:
            cdp.browser_call(port, "Browser.close", {}, timeout=10)   # 写 exit_type=Normal
        except Exception:
            pass
        if _wait_gone(names, 3.0):
            return list_pids(names), True
    ...  # 退不掉再 taskkill /T /F
```

影响：不改接口、不改数据；只影响「窗口是否可见」，签到流程与结果不变。

## 验证记录

- [x] 格式化或静态检查：`python -m py_compile launcher.py providers\*.py` 全部通过
- [x] 类型检查或编译：同上
- [x] 单元、集成或端到端测试：`checkin.py` 全量跑两次，四端全「今天签过了」，用时 68 秒，退出码 0
- [x] 构建：不适用（纯脚本）
- [x] 启动或手动回归：`verify_silent.py` 以 0.05 秒粒度监控可见窗口——豆包主窗口在屏 0 秒、浮窗约 0.05 秒；`Preferences` 的 `profile.exit_type` 跑完为 `"Normal"`；重启后无恢复气泡、无多余浏览器窗口

## 可复用规则

1. **要让 Electron 客户端静默启动，只信 `STARTUPINFO.wShowWindow = 0`**；`--start-minimized`、`--window-position`、`SW_SHOWMINNOACTIVE` 都别浪费时间试，实测会被 Chromium 钳制或被子进程 `show()` 覆盖。
2. **隐藏之后必须继续轮询**：客户端窗口是陆陆续续冒出来的（浮窗可能晚几秒），只隐藏一次必漏。用 20ms 轮询 + 已处理 hwnd 集合，避免重复折腾和日志刷屏。
3. **小浮窗不要用 `SW_HIDE`**：程序自己维护它的可见性，藏了就自己弹回来，形成闪烁。用 `SetWindowPos` 挪到 `-32000,-32000` 最省事，程序不会挪回去。
4. **判定「哪些窗口属于这个客户端」用 exe 全路径前缀匹配，不要用进程名**：Electron 应用的渲染进程往往同 exe 名，但也有像豆包 `Doubao_proxy` / `aha_doctor` 这类不同名子进程，路径匹配更稳。
5. **强杀 Chromium 壳之前先发 `Browser.close`**：否则 `profile.exit_type` 留在 `"Crashed"`，下次启动弹「要恢复页面吗」并多开标签页。字段在 `User Data\Default\Preferences` 的 `profile.exit_type`。
6. **隐藏窗口不影响 CDP 自动化**：`visibilityState` 会变 `hidden`，但布局尺寸不变、DOM 可读可点，放心藏。

## 适用范围与不适用范围

- 适用：Windows 上 Electron / Chromium 内核客户端（含自带浏览器壳的产品）的后台自动化、静默签到、批量启动器。
- 不适用：应用自己以管理员权限运行、外部进程改不了它窗口的情况（见 [[踩坑-宿主以管理员运行时外部进程改不了它的窗口样式-穿透要页面自己调宿主接口]]）；需要用户在界面上看见进度的场景；macOS/Linux（`STARTUPINFO` 是 Windows 专属）。

## 剩余风险

- 若产品将来改成用 DirectComposition 分层窗口或自绘浮层（不是独立 HWND），`EnumWindows` 就找不到它，需要换 UWP 式捕获排除。
- `Browser.close` 对已经卡死的进程无效，此时代码会退回到 `taskkill`，`exit_type` 仍可能留在 `"Crashed"`；可在启动前顺手把 `profile.exit_type` 改成 `"Normal"` 兜底（本次未做）。

## 关联

- 相关记录：[[踩坑-Chrome原生消息宿主进程杀不死且自愈重启]]、[[问题-Electron客户端启动即退-ELECTRON_RUN_AS_NODE]]、[[规则-Electron的app.asar可直接按头解析取文件无需asarCLI]]
- 相关分类：[[03-通用/03-调试与验证/README]]
- 相关代码、命令或文档：`G:\AIrenwu\02_项目代码\ai-daily-checkin\launcher.py`、`providers\base.py`（`silent` 字段）、`D:\AI-Tool-State\_probe_checkin\verify_silent.py`
