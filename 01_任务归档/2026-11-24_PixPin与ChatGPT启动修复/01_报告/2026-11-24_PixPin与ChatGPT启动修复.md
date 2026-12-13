# PixPin与ChatGPT启动修复
- **日期**：2026-11-24
- **标签**：#PixPin #ChatGPT #Codex #MSIX #启动修复 #Windows
- **一句话总结**：PixPin 因截图历史索引损坏导致启动即崩（0xC0000409），改名损坏索引即修复；「GPT」实为 ChatGPT/Codex 桌面版 MSIX，其运行时框架卡 DynamicDependenciesInUse 损坏态致启动失败（0x800701C0），重启无效，重装最新版换新框架家族修复。

## 核心方案与经验
- **先确认「GPT」到底是哪个程序**：查启动项 lnk 的 AUMID。本机 `Startup\OpenAI Codex.lnk` → `explorer.exe shell:AppsFolder\OpenAI.Codex_2p2nqsd0c76g0!App`，即 OpenAI Codex 桌面版 MSIX（主程序 `app/ChatGPT.exe`，winget 包名 `OpenAI.ChatGPT`）。
- **PixPin（Qt5 程序，非 Electron）**：启动秒退且无 WER 报告时，优先怀疑用户数据损坏而非程序/GPU。用「整目录改名→全新数据能跑」判定数据损坏，再逐文件改名隔离定位损坏文件。
- **MSIX 框架损坏态判别**：框架 `NotAvailable` + 重注册 `0x80073D3C`（等待删除）+ Remove `0x80073D02 DynamicDependenciesInUse` + handle64 无句柄 ⇒ 是 StateRepository 里的持久动态依赖 pin，不是文件锁，**重启往往无效**，直接重装更新版应用换新框架家族最稳。
- **大 MSIX 稳健安装**：用 BITS 服务级下载（抗进程中断、可续传），校验 SHA256，再提权 `Add-AppxPackage -Path`。别依赖 winget 一次性长下载。

## 踩坑记录
- **问题**：PixPin 启动即秒退，退出码 -1073740791（0xC0000409 STATUS_STACK_BUFFER_OVERRUN/__fastfail），`pixpin.log` 被截断为 0 字节，无 WER 报告。
- **原因**：上次截图时 `TrigerGraphicRectSelectItem::initUiRegionDetector` 超时（timeoutMs=1000）崩溃，写坏了 `%LOCALAPPDATA%\PixPin\History\_ScreenshotRecord` 索引；此后每次启动读它即 fastfail。
- **解法**：把 `_ScreenshotRecord` 改名为 `_ScreenshotRecord.off`，PixPin 重建新索引即恢复；截图本体 `Data\*.png/*.meta`、`Data\PinWindowd.sqlite`、`Config` 设置全部保留。用 `WScript.Shell.SendKeys('^1')` 模拟截图热键验证不再崩。（确认无误后该 .off 备份已删。）

- **问题**：ChatGPT/Codex 桌面版起不来，AppModel-Runtime/Admin 日志反复 `0x800701C0`「配置运行时的过程中遇到错误」；依赖框架 `OpenAI.CodexPrimaryRuntime.v26-1119-907-0` Status=NotAvailable。
- **原因**：框架包被持久「动态依赖」pin 住进入损坏/延迟删除态。重注册报 `0x80073D3C`「程序包正在等待删除，请注销并重新登录」；Remove/Reset 报 `0x80073D02`，部署日志具体处理器＝「DynamicDependenciesInUse 状态处理程序失败」；handle64 扫 `CodexPrimaryRuntime` 无句柄。**重启机器、停服务、Restart-Service StateRepository、各种 -Force* 重注册全无效**。
- **解法**：重装更新版应用（26.1120.5083.0，比原 26.1111.9664.0 新），它带来新框架家族 `v26-1123-915-0`，绕过损坏的旧家族 `v26-1119-907-0`。装好后主包与新框架均 Status=Ok，旧损坏框架自动消失，ChatGPT 窗口可见。

- **问题**：winget 提权安装跑到一半失败 `0x800704C7`「操作已被用户取消」；非提权安装报 `0x80073d28`「需要管理员权限」；想先 Remove 主包再从备份 Register 恢复，报 `0x80073CF9`「manifest 没有位于程序包根目录」。
- **原因**：winget 长下载（734MB）易被进程树中断；MSIX 安装需管理员；Store 签名包不能从松散备份目录重注册。
- **解法**：改为自己用 BITS 下载 .msix → 校验 SHA256 → 提权 `Add-AppxPackage -Path` 安装。另：提权进程里启动的 GUI 在普通桌面可能不可见，验证窗口要在用户会话非提权再激活一次并用 EnumWindows 确认。

## 可复用内容
```powershell
# 1) 查最新版与下载地址/SHA256
winget show --id OpenAI.ChatGPT
# 本机命中 26.1120.5083.0，msix，URL：
# https://persistent.oaistatic.com/codex-app-prod/releases/26.1120.5083.0/ChatGPT-x64.msix
# SHA256：98d403d0f8d9d39af4af5e0ee084919cee763309ed6cd255a5a8a390c5c0327c（770059628 字节）

# 2) BITS 持久异步下载（服务级，进程死也续传）
Import-Module BitsTransfer
Start-BitsTransfer -Source $url -Destination 'G:\AIrenwu\ChatGPT-x64.msix' -DisplayName ChatGPTmsix -Asynchronous -Priority Foreground
# 轮询 Get-BitsTransfer -Name ChatGPTmsix；JobState=Transferred 后：
Complete-BitsTransfer -BitsJob (Get-BitsTransfer -Name ChatGPTmsix)
(Get-FileHash 'G:\AIrenwu\ChatGPT-x64.msix' -Algorithm SHA256).Hash  # 与公布值比对

# 3) 提权安装（非提权报 0x80073d28）
Add-AppxPackage -Path 'G:\AIrenwu\ChatGPT-x64.msix' -ForceApplicationShutdown

# 4) 启动（用户会话非提权，确保窗口可见）
Start-Process explorer.exe 'shell:AppsFolder\OpenAI.Codex_2p2nqsd0c76g0!App'

# 5) 核对包状态
Get-AppxPackage -Name 'OpenAI*' | Select-Object Name,Version,Status
```
```powershell
# PixPin 损坏索引改名修复（管理员；先退出 PixPin）
Rename-Item "$env:LOCALAPPDATA\PixPin\History\_ScreenshotRecord" '_ScreenshotRecord.off'
# 重启 PixPin 自动重建索引；截图本体与配置不受影响
```