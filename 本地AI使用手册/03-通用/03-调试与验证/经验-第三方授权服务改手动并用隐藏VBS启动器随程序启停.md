---
title: "第三方授权服务改手动：隐藏 VBS 启动器随程序启停，不开机常驻也不弹黑框"
date: 2026-12-26
domain: common
category: "调试与验证"
status: verified
severity: low
stack: [Windows, PowerShell, VBScript, 3ds Max, Autodesk]
tags: [服务, 按需启动, 开机自启, 3ds Max, Autodesk, 隐藏启动, wscript, 电源策略]
---

# 经验：第三方授权服务改手动 + 隐藏 VBS 启动器随程序启停

## 一句话结论

想让「只在使用某软件时才需要」的授权服务不占后台：把服务启动类型改为**手动**（`Manual`），在软件的快捷方式上挂一个隐藏 VBS 启动器，流程 = `sc start 服务` → 正常启动主程序并等待退出 → 无残留主进程时 `sc stop 服务`；全程用 `wscript //B //Nologo`，不弹黑框。3ds Max 2026 实测通过。

## 触发条件与影响

- 项目或功能：Autodesk 3ds Max 2026（28.2.0.20659，`D:\3D Max\3ds Max 2026\3dsmax.exe`）及 Autodesk 服务
- 环境与版本：Windows 11 26H1；Autodesk 3ds Max 2026；Autodesk Access 2.21；CER 7.3
- 触发条件：开机自启里有一堆厂商服务常驻，但只有打开软件时才用得到；又不想每次手动去服务面板点启动
- 影响范围：开机不再常驻服务；只有从快捷方式启动软件时服务才起，退出即停

## 复现步骤

1. 前置条件：软件安装正常，能通过原始快捷方式打开；服务当前为 Automatic 且正在运行
2. 操作或命令：见「最小修复」
3. 预期结果：双击快捷方式能正常开软件、无黑框；关软件后服务自动停；重启后服务不自动起
4. 实际结果：3ds Max 2026 实测开→关全程正常，授权服务起停正确

## 证据

- `Get-Service AdskLicensingService` 普通权限即可 `Stop-Service` / `Start-Service`；`sc.exe sdshow` 显示 BU 有 `RP`（启动）权限，无需管理员即可启停授权服务。
- 服务权限：`AdskLicensingService` 修改启动类型需要管理员；`Autodesk Access Service Host`、`Autodesk CER Service` 禁用也需要管理员。
- 隐藏 VBS 测试：`wscript //B //Nologo test-start.vbs` 调 `sc.exe start AdskLicensingService` 成功，无窗口。
- 实开验证：双击快捷方式后 3dsmax.exe 运行、`AdskLicensingService` Running、启动器 `wscript.exe` 在后台等待；`CloseMainWindow` 后约 10 秒 3dsmax 退出，授权服务自动变 Stopped，无残留 3dsmax/wscript/授权服务进程。
- 关闭后 `Get-Service`：`AdskLicensingService` Stopped/Manual；`Autodesk Access Service Host`、`Autodesk CER Service` Stopped/Disabled。

## 根因分析

- 已确认的根因：厂商把「授权/更新/崩溃上报」服务都设为开机自动启动；其中授权服务只在打开软件时需要，更新器与崩溃上报对日常使用非必需。
- 排除过的假设：3ds Max 2026 启动不依赖 Autodesk Access / CER（实测禁用后仍能开）；授权不依赖 FlexNet（FlexNet 保持自动未动）。
- 问题归属：厂商默认配置

## 最小修复

1. 管理员改服务（`Start-Process powershell -Verb RunAs` 执行）：
   - 授权服务：`Set-Service -Name 'AdskLicensingService' -StartupType Manual`
   - 非必需服务：`Stop-Service` 后 `Set-Service -Name '<名>' -StartupType Disabled`（3ds Max 为 `Autodesk Access Service Host`、`Autodesk CER Service`）
   - 命令行等价：`sc.exe config "<服务名>" start= demand|disabled`
2. 建隐藏启动器（`D:\AI-Tool-State\3dsmax-launch\launch-3dsmax.vbs`，ASCII 内容）：

```vbscript
Option Explicit
Dim sh, exePath
Set sh = CreateObject("WScript.Shell")
exePath = """D:\3D Max\3ds Max 2026\3dsmax.exe"""
sh.Run "sc.exe start AdskLicensingService", 0, True
WScript.Sleep 1500
sh.Run exePath, 1, True
If Not AnyMaxRunning() Then
  sh.Run "sc.exe stop AdskLicensingService", 0, True
End If
Function AnyMaxRunning()
  Dim wmi, procs
  Set wmi = GetObject("winmgmts:\\.\root\cimv2")
  Set procs = wmi.ExecQuery("SELECT ProcessId FROM Win32_Process WHERE Name='3dsmax.exe'")
  AnyMaxRunning = (procs.Count > 0)
End Function
```

3. 改快捷方式（WScript.Shell 的 `CreateShortcut`）：`TargetPath = C:\Windows\System32\wscript.exe`，`Arguments = //B //Nologo "<vbs 路径>"`，`IconLocation` 保持原 exe，原 `.lnk` 先备份。

## 验证记录

- [x] 格式化或静态检查：N/A
- [x] 类型检查或编译：N/A
- [x] 单元、集成或端到端测试：隐藏 VBS 启停测试通过
- [x] 构建：N/A
- [x] 启动或手动回归：3ds Max 实开→关闭→服务自动停止，无残留进程

## 可复用规则

- 判断某服务是否可改手动：先查软件是否真依赖它（3ds Max 2026 只依赖 `AdskLicensingService`，Access=更新器、CER=崩溃上报可禁）；改完必须实际开关一次软件验证。
- 普通用户能否启停服务先看 ACL：`sc.exe sdshow <服务>` 里 BU 有 `RP`（start）和 `WP`/`DT`（stop）就可免提权。
- 启动器用 `wscript.exe //B //Nologo` 托管，`WScript.Shell.Run(..., 0, True)` 隐藏执行 `sc.exe`；主程序用窗口样式 `1` 正常显示。
- 多实例保护：等主程序退出后先用 WMI 查同进程名是否还有，没有才 `sc stop`。
- 直接双击 exe（不走快捷方式）时服务可能是停的：需先 `sc start <服务>` 或把服务改回自动。

## 适用范围与不适用范围

- 适用：Windows 上任意「只在打开软件时才需要的授权/许可服务」+ 不想常驻后台的场景
- 不适用：软件启动过程中自身会拉起该服务的场景无需此方案；驱动级/内核服务不要随意改手动

## 剩余风险

- 3ds Max 版本升级后服务名或依赖可能变化，需复测。
- 若用户绕过快捷方式直接启动 3dsmax.exe 可能授权失败，需手动 `sc start AdskLicensingService`。

## 关联

- 相关记录：[[经验-Argus任务管理器部署与关闭常驻行为]]、[[踩坑-电源按钮反复变回睡眠且从不真休眠-S0现代待机未转休眠与组策略硬锁]]
- 相关分类：03-调试与验证 / 04-工程规范与安全
- 相关代码、命令或文档：`D:\AI-Tool-State\3dsmax-launch\launch-3dsmax.vbs`；`G:\数据库\AI归档\2026-12-26_开机自启清理与3dsMax按需启动\01_报告\2026-12-26_开机自启清理与3dsMax按需启动.md`
