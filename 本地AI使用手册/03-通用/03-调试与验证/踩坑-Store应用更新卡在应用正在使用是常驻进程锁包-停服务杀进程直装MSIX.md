---
title: "Store 应用更新卡在「应用正在使用」是常驻进程锁包，停服务杀进程后直装 MSIX"
date: 2026-12-13
domain: common
category: 调试与验证
status: verified
severity: medium
stack: [Windows, MSIX, winget, Microsoft Store, PowerShell]
tags: [msix, winget, appx, store, 0x80073D02, native-messaging, winappruntime]
---

# 问题：Store 里三个包更新不了，一直显示「应用正在使用」

> `verified`：三个包均已实际升级到目标版本并复核状态 `Ok`。

## 一句话结论

Microsoft Store 的「应用正在使用」不是网络/权限问题，而是**旧版包的资源被常驻进程锁着**，`Add-AppxPackage` 替换文件时报 `0x80073D02`；winget 会把这个错误吞成「已成功安装」，必须停掉占用的服务/进程后用 `Add-AppxPackage -ForceUpdateFromAnyVersion` 直装 MSIX 才能真升级。

## 触发条件与影响

- 项目或功能：Microsoft Store 的「更新和下载」页
- 环境与版本：Windows 11 Pro 10.0.28000；winget 1.30+；目标包 ChatGPT(`OpenAI.ChatGPT`→实际包名 `OpenAI.Codex`)、`MicrosoftCorporationII.WinAppRuntime.Singleton`、`Microsoft.WindowsStore`
- 触发条件：点「更新」后进度不动或报「应用正在使用」
- 影响范围：更新装不进去，版本一直停在旧版

## 复现步骤

1. 前置条件：旧版包有后台常驻进程（如 Chrome 扩展的 native messaging 宿主、packaged service）
2. 操作或命令：`winget upgrade --id <包> -e`
3. 预期结果：版本号递增
4. 实际结果：winget 打印「已成功安装」，但 `Get-AppxPackage` 版本不变

## 证据

- winget 三次报「已成功安装。重启应用程序以完成升级。」，`Get-AppxPackage -Name OpenAI.Codex` 始终停在 `26.1201.5006.0`。
- 手动下载同一 MSIX 后 `Add-AppxPackage` 才暴露真实错误：
  ```
  部署失败 HRESULT: 0x80073D02
  错误 0x80073D02: 无法安装，因为需要关闭以下应用:
  OpenAI.Codex_26.1201.5006.0_x64__2p2nqsd0c76g0
  ```
- 锁包进程命令行（决定性证据）：
  ```
  extension-host.exe  父进程 cmd.exe /d /s /c ""...\codex-chrome-native-host.exe"
    chrome-extension://hehggadaopoacecdllhhajmbjkdcmajg/ --parent-window=0
    < \\.\pipe\chrome.nativeMessaging.in.<hash> > \\.\pipe\chrome.nativeMessaging.out.<hash>
  ```
  → 它是 **Chrome 里的 ChatGPT 扩展**通过 native messaging 拉起的宿主，杀掉 1~2 秒就被浏览器按需重建（PID 33864→38180→20316 反复变）。
- 另有服务 `CodexSandboxService.OpenAI.Codex`（`StartType=Automatic`，`WIN32_PACKAGED_PROCESS`）随包常驻。
- `WinAppRuntime.Main.1.7` 是**损坏半装包**：`Status=PackageOffline, DataOffline, NotAvailable`、`InstallLocation` 为空。这才是 Store 反复提示更新的隐藏原因。
- `WinAppRuntime.Singleton` 被同包内 `PushNotificationsLongRunningTask.exe` 常驻占用。

## 根因分析

- 已确认的根因：
  1. **MSIX 升级需要替换包文件，只要旧版包有进程/服务在跑就返回 `0x80073D02`**。
  2. winget 的 MSIX 安装器把这个失败吞掉并报成功（退出码非 0 但不体现在最终文案里）。
  3. 部分包本身是损坏的离线残留（`PackageOffline/DataOffline/NotAvailable` + 空 `InstallLocation`），Store 想修也修不动。
- 排除过的假设：不是网络问题（MSIX 下载哈希与 winget 清单完全一致）、不是权限问题（提权后同样 0x80073D02，直到杀进程）。
- 问题归属：环境或依赖（旧版包被常驻进程占用）。

## 最小修复

1. **停服务**：`sc.exe stop CodexSandboxService.OpenAI.Codex`（packaged service，`Stop-Service` 常报拒绝，用 `sc.exe` 更稳）。
2. **杀锁包进程**：`extension-host`、`codex-chrome-native-host`、`codex-windows-sandbox-service`、`ChatGPT`。注意 extension-host 会被 Chrome 重建，所以「停服务 + 杀进程 + 立刻安装」要串在同一次提权脚本里一气呵成。
3. **直装 MSIX**（别用 winget）：
   ```powershell
   Add-AppxPackage -Path "$env:TEMP\ChatGPT-x64.msix" -ForceUpdateFromAnyVersion
   ```
   MSIX 从 winget 清单里的 `安装程序 URL` 下载，先比对 SHA256 与清单一致再装。
4. **损坏包**：`Remove-AppxPackage -Package "<PackageFullName>"` 移除后，用微软官方签名 installer 重装（`windowsappruntimeinstall-x64.exe --quiet --force`），不要指望 winget 修它。
5. **Singleton**：结束 `PushNotificationsLongRunningTask.exe` 即可升级。
6. **Store 自身**：`wsreset.exe -i` 清缓存（需提权）。

提权执行、又看不到输出的场景，用 `Start-Transcript -Path $log` 把过程写文件再读。

## 验证记录

- [x] 类型检查或编译：不适用
- [x] 构建：不适用
- [x] 启动或手动回归：
  - `Get-AppxPackage -Name OpenAI.Codex` → `26.1209.2770.0  Ok`
  - `WinAppRuntime.Singleton` → `8002.7.0.0  Ok`
  - `WinAppRuntime.Main.1.7` → `7000.785.2325.0  Ok`（原先 NotAvailable）
  - `Microsoft.WindowsStore` → `22611.1401.8.0  Ok`
  - `CodexSandboxService.OpenAI.Codex` 恢复 `Running`

## 可复用规则

1. **winget 报「已成功安装」但 `Get-AppxPackage` 版本没变，别信文案**，用 `Get-AppxPackage` 复核；要拿真实错误就手动下载 MSIX 走 `Add-AppxPackage`，它会明确吐出 HRESULT。
2. **`0x80073D02` = 包资源被占用**，处理顺序固定为：停服务（`sc.exe stop`）→ 杀进程 → 立刻安装。
3. 父进程命令行含 `chrome.nativeMessaging` 管道或 `chrome-extension://` 的进程是 **Chrome 原生消息宿主，杀了会自愈重建**，必须配合停掉拉起它的服务/扩展，不能只反复杀。
4. `Status` 含 `PackageOffline/DataOffline/NotAvailable` 且 `InstallLocation` 为空 = **损坏半装包**，`Remove-AppxPackage` 后用官方 installer 重装，不要用 winget。
5. `Start-Process -Verb RunAs` 的子进程看不到控制台输出，**提权脚本内用 `Start-Transcript` 写日志**再读。
6. `wsreset.exe` 清 Store 缓存需提权。

## 适用范围与不适用范围

- 适用：Windows 10/11 上 Store/MSIX 应用更新卡「应用正在使用」、winget 假成功、`0x80073D02`、`NotAvailable` 损坏包。
- 不适用：纯粹的 Store 服务崩溃（可先试 `wsreset` / 重装 Store）；非 MSIX 的普通 exe 安装包。

## 剩余风险

- 杀 Chrome native messaging 宿主期间，浏览器内 ChatGPT 扩展会短暂断连，重开浏览器/扩展自动恢复。
- 停 `CodexSandboxService.OpenAI.Codex` 期间 ChatGPT 的沙箱功能不可用，安装完已自动重启服务。
- winget 清单的 MSIX URL 随版本变化，下次升级要重新从 `winget show` 取最新 URL 并比对哈希。

## 关联

- 相关记录：[[踩坑-Chrome原生消息宿主进程杀不死且自愈重启]]、[[踩坑-按目录名批量清缓存误删程序源码与npm全局包]]
- 相关分类：03-调试与验证
- 相关命令：`winget show --id OpenAI.ChatGPT`、`Add-AppxPackage -ForceUpdateFromAnyVersion`、`sc.exe stop/start`
