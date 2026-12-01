---
title: "Chrome 原生消息宿主进程杀不死且自愈重启"
date: 2026-12-01
domain: common
category: 调试与验证
status: verified
severity: low
stack: ["Windows", "Chrome", "native messaging", "Electron", "PowerShell"]
tags: ["进程管理", "杀进程", "CDP", "Electron", "自动化"]
---

# 问题：Chrome 原生消息宿主进程杀不死且自愈重启

## 一句话结论

`Qoder Browser Connector.exe` 这类进程的老爹是
`cmd.exe /d /s /c ""<hosts>\...\X.exe" chrome-extension://<扩展ID>/ --parent-window=0" < \\.\pipe\chrome.nativeMessaging.in.<hash> > \\.\pipe\chrome.nativeMessaging.out.<hash>`
—— 它**不是应用主程序**，而是 Chrome 原生消息宿主（native messaging host）。只要浏览器扩展还在，杀掉后几秒内必被重新拉起；把它算进「应用是否关闭」的判定，会让自动化脚本永远报「没关干净」，或者反过来为了它反复补杀、把真正的收尾逻辑搅乱。

## 触发条件与影响

- 项目或功能：`G:\AIrenwu\02_项目代码\ai-daily-checkin`（每日签到自动化，走 CDP 驱动本机 Electron 客户端）
- 环境与版本：Windows 11 / PowerShell 5.1 / Chrome（用户日常浏览器）/ Qoder 0.5.21 桌面端
- 触发条件：任何「启动应用 → 干活 → 杀干净进程」的自动化收尾环节，只要该应用同时装了浏览器扩展
- 影响范围：进程收尾判定失真；`彻底=True/False` 这类结论不可信；可能触发无意义的补杀循环

## 复现步骤

1. 前置条件：Chrome 装着 Qoder（或其他同类 Electron 应用）的浏览器扩展，扩展曾在浏览器里被唤醒过一次
2. 操作或命令：
   ```powershell
   Get-CimInstance Win32_Process -Filter "Name='Qoder Browser Connector.exe'" |
     Select-Object ProcessId, ParentProcessId, CreationDate
   # 看老爹是谁
   Get-CimInstance Win32_Process -Filter "ProcessId=<上一步的 ParentProcessId>" |
     Select-Object Name, CommandLine | Format-List
   ```
3. 预期结果：杀掉后进程消失并保持消失
4. 实际结果：`Stop-Process -Force` 后 6 秒内新 PID 冒出来，`CreationDate` 就是刚才那一刻

## 证据

实测两条关键证据（2026-12-01）：

- 父进程命令行（决定性）：
  ```
  C:\WINDOWS\system32\cmd.exe /d /s /c ""C:\Users\Admin\.qoder\browser-connector\hosts\e2cda51ded8445af71289300966f530560f14df63b5104c2717f0e5946a6a39a\Qoder Browser Connector.exe"
    chrome-extension://gblapfbnbicdckfhkllcnfleiemhmgeb/ --parent-window=0"
    < \\.\pipe\chrome.nativeMessaging.in.ab0eb593984809af > \\.\pipe\chrome.nativeMessaging.out.ab0eb593984809af
  ```
- 重生实测：`Stop-Process -Id 16352 -Force` → 6 秒后出现 `PID 40456`，`CreationDate = 2026-12-01 09:43:27`
- 位置在 `C:\Users\Admin\.qoder\browser-connector\hosts\<hash>\`，**不在**应用安装目录 `C:\Users\Admin\AppData\Local\Qoder\Qoder Launcher\` 下 ⇒ 按「exe 所在目录」反查永远扫不到它

## 根因分析

- 已确认的根因：Chrome 扩展通过 native messaging 唤起宿主进程，宿主由 `cmd.exe` 中转启动；**监管者是浏览器扩展本身，不是应用**。进程退出后扩展在下一次通信时按需重拉，所以「杀」这个动作对它是无效的。
- 排除过的假设：
  - ✗ 「是应用重新拉起的」——应用主程序已全部退出，`alive_check`（只看主程序进程名）为 False
  - ✗ 「是 Windows 服务/计划任务守护」——父进程是 `cmd.exe` 而非 `services.exe`/`taskeng.exe`
  - ✗ 「按 exe 目录扫描补杀能扫到」——它根本不在应用安装目录里
- 问题归属：环境或依赖（浏览器扩展行为），非脚本 bug

## 最小修复

自动化脚本里**把它从「关闭判定」里摘出去**，只顺手清一次、不追求彻底：

```python
proc_names = ("Qoder", "Qoder Browser Connector", "Qoder Launcher")
main_proc = "Qoder"   # 只有主程序算「开着」；Connector 是浏览器插件宿主
```

收尾复查只查主程序：

```python
if not launcher.is_running(p.alive_check):   # alive_check 只认 main_proc
    continue
```

影响：签发结果与「已全部关闭」的结论不再被干扰；少一轮无意义的补杀（实测省掉后总时长稳定 52 秒）。

## 验证记录

- [x] 格式化或静态检查：`python -W error::SyntaxWarning -m py_compile` 全部模块通过
- [x] 类型检查或编译：同上
- [x] 单元、集成或端到端测试：全量跑 `checkin.py` 3 次，退出码均 0
- [x] 构建：不适用（纯脚本）
- [x] 启动或手动回归：改后 `收尾检查：主程序已全部关闭，无残留`；外部复查 `Doubao/Qoder/Qoder Launcher/WorkBuddy` 全空，只剩 1 个 Connector（预期内）

## 可复用规则

1. **判「进程关没关干净」只认主程序进程名**，不要用「进程名列表里任一存在」。凡是有浏览器扩展、托盘、助手子进程的产品，都要显式声明 `main_proc`。
2. **看到 `chrome.nativeMessaging.in/out` 管道或 `chrome-extension://` 出现在父进程命令行，就不要再杀了**——那是浏览器的按需重拉，杀不掉的。要么关掉对应浏览器扩展，要么不管。
3. **按 exe 目录反查 PID 是补杀的有效手段，但它只覆盖安装目录**；native messaging host 一般落在 `%USERPROFILE%\.<产品>\...`，不在安装目录内，别指望路径扫描能捞到。
4. **「彻底=True」这种布尔结论必须限定判定范围**，否则一个常驻子进程就能让结论长期造假。

## 适用范围与不适用范围

- 适用：Windows 上任何通过 Chrome/Edge 扩展 + native messaging 拉起的宿主进程；Electron 桌面应用的自动化收尾。
- 不适用：宿主进程由应用自身服务/计划任务守护的情况（那需要停服务或删任务，不是「不管」）；用户主动打开了该扩展且正依赖它工作的情况（此时连「顺手清一次」也应跳过）。

## 关联

- 项目：`G:\AIrenwu\02_项目代码\ai-daily-checkin\providers\qoder.py`（`prepare()` 与 `main_proc` 注释）
- 同批记录：[[踩坑-中文文件名bat在chcp65001下被逐字拆开且LF结尾会截断行]]
