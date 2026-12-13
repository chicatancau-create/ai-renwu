# Store 应用更新修复与 TEMP 清理

## 元信息

- **开工日期**：2026-12-13
- **标签**：Windows、Microsoft Store、MSIX、winget、0x80073D02、native messaging、WinAppRuntime、TEMP 清理
- **验证状态**：核心目标【已验证】；TEMP 清理【已验证】；两项因文件占用跳过【部分验证】
- **一句话总结**：Store 三个包卡在「应用正在使用」是常驻进程锁包（`0x80073D02`），停服务+杀进程后用 `Add-AppxPackage` 直装 MSIX 全部升级成功；顺手清掉约 2.5 GB 用户 TEMP 垃圾。

## 目标与结论

- 目标：让 Microsoft Store「更新和下载」页里卡住的三个包完成更新，并清理本次更新产生的垃圾。
- 结论【已验证】：
  - `ChatGPT`（`OpenAI.ChatGPT` → 实际 MSIX 包名 `OpenAI.Codex`）升级到 `26.1209.2770.0`。
  - `WinAppRuntime.Singleton` 升级到 `8002.7.0.0`。
  - `Microsoft.WindowsStore` 到 `22611.1401.8.0`。
  - 顺带修复损坏半装包 `WinAppRuntime.Main.1.7`（原 `PackageOffline/DataOffline/NotAvailable`、`InstallLocation` 空）→ 现 `Ok`。

## 核心方案与决策

1. **「应用正在使用」= 旧版包被常驻进程锁住**，`Add-AppxPackage` 替换文件时报 `0x80073D02`；winget 会把这个失败吞成「已成功安装」但版本不变。判据：winget 报成功而 `Get-AppxPackage` 版本没动。
2. **锁包真凶**：
   - ChatGPT 的 `extension-host.exe` 是 **Chrome 里的 ChatGPT 扩展通过 native messaging 拉起**的宿主（父进程命令行含 `chrome.nativeMessaging` 管道 + `chrome-extension://`），杀了 1~2 秒自愈重建。
   - 随包常驻服务 `CodexSandboxService.OpenAI.Codex`（`WIN32_PACKAGED_PROCESS`，Automatic）。
   - `WinAppRuntime.Singleton` 被同包内 `PushNotificationsLongRunningTask.exe` 占用。
3. **修复动作**（提权脚本内一气呵成）：`sc.exe stop` 停服务 → 杀进程 → `Add-AppxPackage -ForceUpdateFromAnyVersion` 直装 MSIX。
4. **损坏包**：`Remove-AppxPackage` 移除后用微软官方签名 installer（`windowsappruntimeinstall-x64.exe --quiet --force`，验签 Valid）重装，不靠 winget 修。
5. **Store 自身**：`wsreset.exe -i` 清缓存（需提权）。
6. **提权看不到输出**：脚本内用 `Start-Transcript` 写日志再读。
7. **TEMP 清理纪律**：按你的规矩「清缓存不按目录名盲删」，先分类清单再清；`genfix` 里的碳项目 jar、VS Code 安装包经确认后由用户拍板删除。

## 验证记录

- [通过] `Get-AppxPackage -Name OpenAI.Codex` → `26.1209.2770.0  Ok`
- [通过] `WinAppRuntime.Singleton` → `8002.7.0.0  Ok`
- [通过] `WinAppRuntime.Main.1.7` → `7000.785.2325.0  Ok`
- [通过] `Microsoft.WindowsStore` → `22611.1401.8.0  Ok`
- [通过] `CodexSandboxService.OpenAI.Codex` 恢复 `Running`
- [通过] 手动下载的 MSIX SHA256 与 winget 清单一致：`603E38DA...04F9EF2`
- [通过] TEMP 清理后体积 2774.5 MB → 743.3 MB（第一轮）→ 约 239 MB（删 genfix + VS Code 包后）
- [部分验证] `Diagnostics\WINWORD`、`.net\LaoYing Toolkit` 因文件被占用跳过，关掉对应程序后可清

## 踩坑记录

### 坑 1：winget 报成功但版本不变
- 问题：`winget upgrade` 三次打印「已成功安装」，`Get-AppxPackage` 版本始终 `26.1201.5006.0`。
- 根因：winget 的 MSIX 安装器吞掉了 `0x80073D02`（资源占用）失败。
- 解法：手动下载同一 MSIX 走 `Add-AppxPackage`，它会明确吐出真实 HRESULT。
- 边界：仅适用于 MSIX/Appx 包；普通 exe 安装包不适用。

### 坑 2：Chrome native messaging 宿主杀不死
- 问题：`extension-host.exe` 杀掉后 1~2 秒重建（PID 33864→38180→20316）。
- 根因：它是 Chrome 扩展按需拉起的 native messaging 宿主，监管者是浏览器扩展不是应用。
- 解法：配合停掉拉起它的服务（`CodexSandboxService.OpenAI.Codex`）并在同一脚本里「停服务→杀进程→立即安装」。
- 边界：只反复杀进程无效。

### 坑 3：损坏半装包
- 问题：`WinAppRuntime.Main.1.7` 状态 `NotAvailable`、`InstallLocation` 空，Store 反复提示更新却修不好。
- 根因：残留的半安装/损坏包。
- 解法：`Remove-AppxPackage` 后用官方 installer 重装。
- 边界：winget 会认为「已安装」而跳过，必须用官方 installer 的 `--force`。

### 坑 4：提权脚本无输出
- 问题：`Start-Process -Verb RunAs` 子进程看不到控制台输出。
- 解法：脚本内 `Start-Transcript -Path $log` 写日志文件再读。

## 可复用内容

```powershell
# 停服务 → 杀进程 → 直装 MSIX（提权脚本内串跑）
sc.exe stop CodexSandboxService.OpenAI.Codex
Get-Process | Where-Object { $_.Name -match 'extension-host|codex-chrome-native-host|codex-windows-sandbox-service|ChatGPT' } |
    ForEach-Object { Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue }
Add-AppxPackage -Path "$env:TEMP\ChatGPT-x64.msix" -ForceUpdateFromAnyVersion
sc.exe start CodexSandboxService.OpenAI.Codex
```

- 取 winget 清单里的 MSIX URL 与哈希：`winget show --id OpenAI.ChatGPT -e --source winget`
- 损坏包修复：`Remove-AppxPackage -Package "<PackageFullName>"` 后跑官方 installer `--quiet --force`。
- Store 缓存：`Start-Process "$env:SystemRoot\System32\WSReset.exe" -ArgumentList '-i' -Verb RunAs -Wait`

## 交付物与关联路径

- 无新增脚本产物（一次性命令已在上方给出）。
- 相关手册：`本地AI使用手册\03-通用\03-调试与验证\踩坑-Store应用更新卡在应用正在使用是常驻进程锁包-停服务杀进程直装MSIX.md`
- 相关工作区外路径：`C:\Program Files\WindowsApps\OpenAI.Codex_<版本>_x64__<publisher hash>`

## 风险与下一步

- ChatGPT 扩展在杀宿主期间短暂断连，重开浏览器/扩展自动恢复。
- 停 `CodexSandboxService.OpenAI.Codex` 期间 ChatGPT 沙箱功能不可用，安装完已自动重启服务。
- winget 清单的 MSIX URL 随版本变化，下次升级需重新取 URL 并比对哈希。
- **后续是否建议回写手册**：已在本轮之外单独回写（`踩坑-Store应用更新…MSIX.md`），本条不再重复回写。
