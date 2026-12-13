# GlassBoard 桌面工具安装与彻底卸载

- 日期：2026-12-06
- 标签：Windows 部署、GitHub 便携包、快捷方式、卸载清理、注册表/外壳状态核查
- 状态：已完成（安装后被要求删除，清理完毕）
- 一句话总结：从 GitHub 仓库根目录的一堆 zip 里按提交时间定出最新版 0.20.2，剥离顶层目录装到 `D:\GlassBoard`、建带工作目录的桌面快捷方式；随后按程序、快捷方式、用户数据三类彻底删除，并复核任务栏与桌面图标未被遗留隐藏。

## 目标与结论

用户要求：下载 `SENLIN-SAMA/win-.-` 仓库中最新的 zip，解压到 `D:\GlassBoard`（进入即见 `GlassBoard.exe`），在桌面建同名快捷方式、工作目录填 `D:\GlassBoard`，报告路径与版本号；随后追加要求「删干净」。

结论【已验证】：

- 该仓库 **没有 Releases**（`GET /repos/SENLIN-SAMA/win-.-/releases` 返回空数组），9 个 zip 全部直接放在仓库根目录。
- 按每个文件的最后提交时间，最新者是 `GlassBoard_SenlinSama_0.20.2_Wheel_Test.zip`（提交 2026-11-08 18:28:11，commit message「2026.11.9最新版本」），**不是**版本号看起来更"正式"的 `GlassBoard_v0.9.17_User.zip`（2026-10-20）。
- 安装版本 **0.20.2**（`FileVersion 0.20.2.0` / `ProductVersion 0.20.2`），exe **未数字签名**（`NotSigned`）。
- 卸载后程序目录、桌面快捷方式、`%LOCALAPPDATA%\GlassBoard` 用户数据、临时目录全部不存在；无残留进程、无 Run 自启项、无开始菜单/任务栏固定项、无卸载注册表项、无 Recent 记录；桌面图标与任务栏可见、自动隐藏为关。

## 核心方案与决策

### 1. 定「最新 zip」的方法

不靠文件名猜版本，用 GitHub API 逐文件取最后提交时间，再用 commit message 交叉验证：

```powershell
$h = @{ 'User-Agent'='Mozilla/5.0'; 'Accept'='application/vnd.github+json' }
$c = Invoke-RestMethod -Uri 'https://api.github.com/repos/SENLIN-SAMA/win-.-/contents/' -Headers $h
foreach($f in ($c | Where-Object { $_.name -like '*.zip' })){
  $enc = [uri]::EscapeDataString($f.name)
  $cm  = Invoke-RestMethod -Uri "https://api.github.com/repos/SENLIN-SAMA/win-.-/commits?path=$enc&per_page=1" -Headers $h
  "{0,-45} | {1} | {2} KB" -f $f.name, $cm[0].commit.committer.date, [math]::Round($f.size/1KB,0)
}
```

实测结果（2026-12-06 查）：

| zip | 最后提交 | 大小 |
|---|---|---|
| `GlassBoard_SenlinSama_0.20.2_Wheel_Test.zip` | 2026-11-08 18:28:11「2026.11.9最新版本」 | 2110 KB |
| `GlassBoard_SenlinSama_0.2.0_Test (6).zip` | 2026-10-27 16:00:07「更稳定的版本」 | 2113 KB |
| `GlassBoard_v0.9.17_User.zip` | 2026-10-20 18:51:14 | 760 KB |
| `GlassBoard_v0.9.12_User.zip` | 2026-10-17 15:34:23 | 756 KB |
| `GlassBoard_v0.9.9_User.zip` / `0.9.8` / `0.9.5` / `0.9.3` / `0.9.2` | 2026-10-12 ~ 10-15 | 645~730 KB |

决策：取 0.20.2。理由是提交时间最新且 commit message 明写"最新版本"；文件名里的 `_Wheel_Test` 只说明打包方式，不代表版本更低（0.20.2 > 0.9.17 也成立）。同时记录 `v0.9.17_User.zip` 作为回退候选。

### 2. 剥离顶层目录，保证「进去即见 exe」

zip 内结构是单一顶层目录 `GlassBoard/`，直接 `Expand-Archive -DestinationPath D:\GlassBoard` 会得到 `D:\GlassBoard\GlassBoard\GlassBoard.exe`。实际做法：解压到临时 stage，再复制 `stage\GlassBoard\*` 到目标，避免多一层。

```powershell
$tmp   = Join-Path $env:TEMP 'gb_install'
$zip   = Join-Path $tmp 'GlassBoard_SenlinSama_0.20.2_Wheel_Test.zip'
$stage = Join-Path $tmp 'stage'
Invoke-WebRequest -Uri 'https://raw.githubusercontent.com/SENLIN-SAMA/win-.-/main/GlassBoard_SenlinSama_0.20.2_Wheel_Test.zip' -OutFile $zip -TimeoutSec 120
Expand-Archive -LiteralPath $zip -DestinationPath $stage -Force
if(Test-Path 'D:\GlassBoard'){ throw '目标已存在，停止以免覆盖' }
New-Item -ItemType Directory -Path 'D:\GlassBoard' -Force | Out-Null
Copy-Item -Path (Join-Path $stage 'GlassBoard\*') -Destination 'D:\GlassBoard' -Recurse -Force
```

包内除 `GlassBoard.exe` 外还有 `lib\NPSMLib.dll`、`src\*.cs` 全量源码、`verification\` 测试与历史结果、`Start.cmd` / `RestoreDesktop.cmd` / `RecoverWidgets.cmd` 等入口脚本，按原样保留。

### 3. 桌面快捷方式（含工作目录）

`WScript.Shell` 创建，`WorkingDirectory` 必须显式写，否则程序按 `C:\Windows\System32` 作为当前目录，配置/相对路径会错位：

```powershell
$lnk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'GlassBoard.lnk'
$ws  = New-Object -ComObject WScript.Shell
$sc  = $ws.CreateShortcut($lnk)
$sc.TargetPath       = 'D:\GlassBoard\GlassBoard.exe'
$sc.WorkingDirectory = 'D:\GlassBoard'
$sc.IconLocation     = 'D:\GlassBoard\GlassBoard.exe,0'
$sc.Save()
```

### 4. 卸载顺序（关键：先优雅退出，再强杀）

该程序的 `DesktopVisibility` / `TaskbarAutoHide` 会用 `ShowWindow` 隐藏 `Shell_TrayWnd`、`Progman` 下的 `SysListView32`（桌面图标），**还原动作挂在 `app.Exit` 钩子里**。直接 `Stop-Process -Force` 会跳过钩子，桌面可能停在隐藏态。本次顺序：

1. 记录外壳基线（任务栏、Progman、`SHELLDLL_DefView`、`SysListView32` 可见性 + `StuckRects3` 自动隐藏字节）；
2. 尝试 `CloseMainWindow()`，3 秒无响应再 `Stop-Process -Force`；
3. 结束进程后**重新复核**外壳状态，需要时用 `ShowWindow(h, 5)` 把 Progman/DefView/SysListView32 显示回来；
4. 再删目录与用户数据。

删除清单（全部逐项 `Test-Path` 复核）：

| 对象 | 说明 |
|---|---|
| `C:\Users\Admin\Desktop\GlassBoard.lnk` | 桌面快捷方式（715 B） |
| `D:\GlassBoard` | 程序目录，223 文件 / 3.55 MB |
| `C:\Users\Admin\AppData\Local\GlassBoard` | 运行时用户数据：`layout.json`（73.5 KB）+ `.last-good` + `.previous`、`notes.json`、`removed.json`、`session.log`、`error.log`、`snapshots\` 10 个布局快照 |
| `%TEMP%\gb_install` | 下载与解压临时目录 |

## 验证记录

【已验证】安装：

- `[通过]` 仓库 `contents` 接口列出 9 个 zip + README + 说明书；`releases` 接口返回空，确认无 Release 可下载
- `[通过]` 下载体积 2,160,464 B；zip 条目 223 个，含 `GlassBoard/GlassBoard.exe`（1,282,048 B）与 `GlassBoard/lib/NPSMLib.dll`（28,672 B）
- `[通过]` `D:\GlassBoard` 顶层 24 项，`GlassBoard.exe` 直接可见，无多余一层；文件总数 223、总大小 3.55 MB
- `[通过]` 版本 `FileVersion=0.20.2.0`、`ProductVersion=0.20.2`、`FileDescription=GlassBoard`
- `[通过]` 运行时依赖：`HKLM\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full` 的 `Release=533510`（4.8.1），满足 `GlassBoard.exe.config` 声明的 `.NETFramework,Version=v4.8`
- `[通过]` 快捷方式读回：`TargetPath=D:\GlassBoard\GlassBoard.exe`（文件存在）、`WorkingDirectory=D:\GlassBoard`、`IconLocation=D:\GlassBoard\GlassBoard.exe,0`
- `[未执行]` 未启动 exe 做功能冒烟 —— 该程序会接管桌面/Dock，未经同意不主动运行
- 源包 SHA256：`8A4C5D5A3792735CCD51F06F85B6C701C972A578691379C7B8C8A8983EFD1DA9`

【已验证】卸载：

- `[通过]` 结束前进程 `GlassBoard` PID 28248，`StartTime 19:18:34`（本会话未主动启动）
- `[通过]` `CloseMainWindow()` 无响应后强杀，进程清零，`Win32_Process` 查询无 `GlassBoard.exe`
- `[通过]` 三类路径 `Test-Path` 全部 `False`；`D:\` 根、`Downloads`、`%APPDATA%`、`%LOCALAPPDATA%`、开始菜单、Startup、任务栏固定项均无 GlassBoard 残留
- `[通过]` `HKCU:\SOFTWARE` / `HKLM:\SOFTWARE` 下无 GlassBoard 键；两个 Uninstall 根无对应 `DisplayName`；`Run` 键无 GlassBoard 值；`Recent` 无相关 lnk
- `[通过]` 外壳复核：`Shell_TrayWnd` 可见；`StuckRects3` 的 `Settings[8]=2`（自动隐藏关）；`Progman` / `SHELLDLL_DefView` / `SysListView32` 的 `WS_VISIBLE` 样式位为真且 `IsWindowVisible` 为真
- `[通过]` `%TEMP%\gb_install` 已删；本轮无新增临时文件
- `[通过]` 桌面目录仅 `desktop.ini`，用户文件未被触碰

## 踩坑

### 坑 1：文件名版本号与"最新"不一致，且有 `_Test` 后缀

- 问题：根目录同时有 `0.2.0_Test`、`0.20.2_Wheel_Test`、`0.9.2~0.9.17_User` 三套命名，按 semver 直觉或按 "User 才是正式版" 都会选错。
- 根因：作者迭代顺序是 0.9.x → 0.2.0_Test → 0.20.2_Wheel_Test（提交信息「2026.11.9最新版本」），版本号不单调递增，正式/测试后缀与时序无关。
- 解法：以 `commits?path=<文件>` 的最后提交时间为准，commit message 交叉验证；把次新与最"正式"的包都记进报告作回退候选。
- 验证：9 个 zip 的提交时间被逐个拉取并列成表。
- 边界：适用于作者直接在仓库根上传发布包、不用 Releases 的仓库。若仓库有 Releases，应优先看 `published_at` 与 `prerelease` 标志。

### 坑 2：zip 顶层目录导致多嵌套一层

- 问题：按用户要求"解压到 `D:\GlassBoard`、进去即见 exe"，直接解压得到 `D:\GlassBoard\GlassBoard\GlassBoard.exe`。
- 根因：包内是单一顶层目录 `GlassBoard/`（223 条目全部在其下）。
- 解法：先解压到 `$env:TEMP\stage`，再 `Copy-Item stage\GlassBoard\* -> D:\GlassBoard`；复制前先 `Test-Path` 目标，存在即中止不覆盖。
- 验证：目标顶层 24 项、exe 直接可见。
- 边界：只对"单顶层目录"的包成立；多顶层目录的包要判断是否该保留目录名。

### 坑 3：强杀进程会让桌面/任务栏可能停在隐藏态

- 问题：该工具会隐藏任务栏和桌面图标，本次 `CloseMainWindow()` 无响应需要强杀。
- 根因：还原动作只挂在 `Application.Exit` 事件（源码 `GlassBoard.cs` 1261 行附近 `DesktopVisibility.RestoreOriginal()` / `TaskbarAutoHide.Restore()`），`TerminateProcess` 不触发；另 1252 行的 `--restore-shell` 分支会先给运行实例发 `WM_APP+47`（`0x802F`，窗口标题 `GlassBoard Dock`），失败则自己恢复并弹 MessageBox。
- 解法：先用 `EnumWindows` 记基线 → 尝试优雅关闭 → 强杀 → 再复核 → 需要时手工 `ShowWindow(...,5)` 复原。
- 验证：本轮强杀后复核，任务栏与桌面图标均正常，无需手工复原。
- 边界：若复核发现图标仍隐藏，手工复原顺序应是 Progman → SHELLDLL_DefView → SysListView32；仍不恢复时重启 explorer.exe。

### 坑 4：`FindWindow` 传空类别在 PowerShell 里结果不可靠，导致误判"桌面图标被隐藏"

- 问题：卸载后一次检查报 `Progman`/`SHELLDLL_DefView`/`SysListView32` 全部 `IsWindowVisible=False`，据此差点对正常桌面做"修复"。
- 根因：`FindWindow('Progman', $null)` 的 `$null` 参数封送不稳定（同一会话内多次调用返回 `0` 或不同句柄），拿不到句柄时 `IsWindowVisible(0)` 恒为 False；另外 `IsWindowVisible` 会连带检查祖先链，任一祖先没 `WS_VISIBLE` 就整链为假。
- 解法：改用 `EnumWindows` 枚举 + `GetClassName` 匹配拿到真实句柄，再同时看 `GetWindowLong(h, GWL_STYLE) & 0x10000000`（窗口自身样式位）与 `IsWindowVisible`（含祖先链）。
- 验证：改写后输出 `Progman h=0x10212 WSVISIBLE_STYLE=True IsWindowVisible=True`，子窗口 `SHELLDLL_DefView 0x30010` / `SysListView32 0x30100` 同样为真，确认桌面正常。
- 边界：多显示器/多 WorkerW 场景下要枚举全部 `Progman`+`WorkerW`，不能只取第一个。

### 坑 5：已运行实例有单实例锁

- 问题：程序运行中再启动同一版本会被拒。
- 根因：`Mutex("Local\\GlassBoard.Desktop.v1")` 创建失败直接弹「已有 GlassBoard 在运行」并返回 0。
- 解法：先退出已有实例；`--restore-shell` 分支写在 mutex 之前，可独立执行。
- 验证：源码 `GlassBoard.cs` 1251–1255 行确认分支顺序。
- 边界：只针对该程序这一版；不同版本互不兼容布局。

## 可复用内容

1. **无 Release 仓库里定最新包**：`contents` + `commits?path=` 组合，见上文脚本；比"点开仓库看文件名"可靠。
2. **便携包剥离顶层目录落到固定路径**：stage 解压 → `Test-Path` 目标 → `Copy-Item`，并把"进入即见 exe"作为验收条件写进 `Test-Path D:\<目录>\<exe>`。
3. **快捷方式必须写 `WorkingDirectory`**：`WScript.Shell.CreateShortcut` 后立刻读回三项（TargetPath/WorkingDirectory/IconLocation）作为验证。
4. **桌面类工具的卸载模板**：进程 → 快捷方式 → 程序目录 → `%LOCALAPPDATA%\<名>` / `%APPDATA%\<名>` → Run 键 → 开始菜单/Startup/任务栏固定 → Uninstall 键 → Recent → 临时目录，共 9 类检查点。
5. **判定桌面图标是否被隐藏（C# 片段）**：

```csharp
[DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr p);
[DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
[DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);   // GWL_STYLE = -16
// 自身 WS_VISIBLE = 0x10000000；再配合 IsWindowVisible 判"含祖先链是否真的显示"
```

6. **.NET 版本判定**：`HKLM\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full` 的 `Release` 值 ≥528040 即 4.8，本机 533510 对应 4.8.1。

## 交付物与关联

- 本次对话无独立产物文件；安装物已按用户要求删除，仅留本报告。
- 关联历史任务：`2026-12-05_Pavise部署`（同为「GitHub 便携包 → D 盘固定目录 + 桌面快捷方式」套路，可对照）。
- 关联源码事实依据：包内 `src/GlassBoard.cs`（`DesktopVisibility`、`TaskbarAutoHide`、`Native.RestoreMessage`、mutex 分支）。

## 风险与下一步

- 【未验证】exe 功能未做冒烟：安装轮按"不擅自运行"原则未启动，用户自行双击启动（19:18:34）后即要求卸载，故 Dock/小球/组件等功能表现均无实测结论。
- 【已验证】exe 未数字签名（`NotSigned`），来自个人仓库，首次运行会被 SmartScreen 拦截；本次已按用户要求全部删除，未在系统留下信任记录。
- 【部分验证】所选 0.20.2 为 `_Wheel_Test` 包，虽为最新提交但非 "User" 正式命名；若日后重装遇异常，回退 `GlassBoard_v0.9.17_User.zip`（2026-10-20）。
- 下一步：无需操作。若再装，建议先跑一次 `Start.cmd` 冒烟，确认 Dock 与任务栏能正常还原后再长期使用。