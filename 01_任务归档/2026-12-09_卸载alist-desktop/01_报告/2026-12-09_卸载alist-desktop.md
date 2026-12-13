# 卸载 alist-desktop 并清除全部残留

- 开工日期：2026-12-09
- 标签：软件卸载、残留清理、Tauri 应用、WebView2、注册表
- 验证状态：【已验证】删除项逐条 `Test-Path` 复查为不存在，注册表/自启/计划任务/防火墙/端口/PreFetch/Recent 均零残留
- 一句话总结：从开始菜单快捷方式反查到 `D:\alist-desktop`（AList Desktop 3.64.0，Tauri 绿色安装、无卸载注册项），删除程序 199.38 MB、Tauri 数据目录与 WebView2 缓存 31.53 MB 及开始菜单入口，并区分出与 alist 无关的 `.mfalist` / `APC.*` 假信号。

## 目标与结论

用户给出一张开始菜单分组截图，圈中 `alist-desktop` 图标，要求「删干净」。

结论：这是 AList（网盘挂载）桌面版 v3.64.0 的绿色安装，安装时未写卸载注册项，因此「删干净」必须靠手工定位四类位置——程序目录、Tauri 应用数据（按 app identifier `ci.nn.alist` 命名）、WebView2 运行时缓存、开始菜单快捷方式。四类已全部清除，其余系统痕迹（服务、自启、计划任务、防火墙、端口、Prefetch、Recent）经复查本就不存在。

## 核心方案与决策

1. **先定位再动手**：从开始菜单 `.lnk` 解析出目标路径，而不是全盘搜 `alist` 猜目录。快捷方式指向 `D:\alist-desktop\alist-desktop.exe`，工作目录 `D:\alist-desktop`。
2. **不依赖官方卸载器**：目录内 `uninstall.exe` 的版本信息为 `A Tauri App / ProductName=alist-desktop / FileVersion=3.64.0`，属 Tauri 附带卸载存根，而卸载注册表里查不到任何 alist 条目，说明该卸载链不可靠；直接手工删除四类位置更彻底、更可验证。
3. **按 Tauri 约定找数据目录**：Tauri 应用的用户数据落在 `%APPDATA%\<identifier>`、WebView2 缓存落在 `%LOCALAPPDATA%\<identifier>\EBWebView`，本机 identifier 为 `ci.nn.alist`。据此一次性定位到配置、数据库与缓存，避免只删程序目录留下配置。
4. **删除前做最小备份**：把 `config.json`、`data.db` 系列与日志打包为 18.9 KB 压缩包放到临时目录（含存储挂载配置与账号口令，属可回滚件）；用户随后明确要求「删了吧」，备份已删除，本任务最终不留备份。
5. **删除后按六类痕迹复查**：路径、进程、端口、注册表（卸载项 / `ci.nn.alist` / 文件关联）、自启与计划任务、防火墙规则。
6. **假信号不误删**：注册表扫描命中的 `HKCU\SOFTWARE\Classes\.mfalist`（ProgID `APC.LIST`）经查 `shell\open` 指向 `D:\Ashampoo Photo Commander 19\apc.exe`，属 Ashampoo 图片软件的列表文件关联，与 alist 无关，保持原样。

## 验证记录

定位与清理过程（均为实际执行）：

```powershell
# 1. 从开始菜单快捷方式解析目标
$sh = New-Object -ComObject WScript.Shell
$sh.CreateShortcut("$env:APPDATA\Microsoft\Windows\Start Menu\Programs\alist-desktop\alist-desktop.lnk")
# -> TargetPath: D:\alist-desktop\alist-desktop.exe   WorkDir: D:\alist-desktop

# 2. 体积与构成
Get-ChildItem D:\alist-desktop -Recurse -Force   # 4 文件 199.38 MB：alist-desktop.exe / alist.exe / rclone.exe / uninstall.exe
Get-ChildItem "$env:LOCALAPPDATA\ci.nn.alist" -Recurse -Force   # 347 文件 31.53 MB（EBWebView）
Get-ChildItem "$env:APPDATA\ci.nn.alist" -Recurse -Force        # config.json + data.db/-shm/-wal + log\log.log

# 3. 删除（无进程占用，直接递归删除）
Remove-Item -LiteralPath "D:\alist-desktop" -Recurse -Force
Remove-Item -LiteralPath "$env:APPDATA\ci.nn.alist" -Recurse -Force
Remove-Item -LiteralPath "$env:LOCALAPPDATA\ci.nn.alist" -Recurse -Force
Remove-Item -LiteralPath "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\alist-desktop" -Recurse -Force

# 4. 复查：路径全部 False；无 alist/rclone 进程；5244/5245 无监听；卸载项与 HKCU\SOFTWARE 无 alist 键；Run 项与防火墙无 alist
```

结果摘要：

| 检查项 | 结果 |
|---|---|
| 四条路径 `Test-Path` | 全部 False |
| alist / rclone 进程 | 无 |
| 5244、5245 端口监听 | 无 |
| 卸载注册项（HKLM / WOW6432Node / HKCU） | 删除前即无，删除后仍无 |
| `HKCU\SOFTWARE\ci.nn.alist`、文件关联 | 无 |
| `HKCU\...\Run`、启动文件夹、计划任务 | 无 |
| 防火墙应用规则 | 无 |
| `C:\Windows\Prefetch`、`Recent`、下载/桌面安装包 | 无 alist 相关项 |

## 踩坑记录

**问题**：全盘「删干净」时，按名字扫注册表会把无关软件一起卷进来。
根因：`.mfalist` 含 `alist` 字样，但 ProgID 为 `APC.LIST`，实为 Ashampoo Photo Commander 的播放列表扩展名。
解法：命中后必须回读 `shell\open\command` 指向的真实可执行文件，确认归属再决定；无法确认即保留。
验证：`HKCU:\SOFTWARE\Classes\APC.LIST\shell\open\command` = `"D:\Ashampoo Photo Commander 19\apc.exe" "%1"`。
边界：只对「名字相似」类命中有效；若 ProgID 指向的目标已被删除（死链），需另找旁证（安装时间、文件关联数量、同类扩展名簇）。

**问题**：开始菜单里的图标名不一定等于程序名，也不一定是单个 `.lnk`。
现象：截图里 `alist-desktop` 是一个分组图标（显示为文件夹），实际磁盘上是 `Start Menu\Programs\alist-desktop\` 目录内含一个 `.lnk`。
解法：先按名字在开始菜单两处根（用户 / 全体）递归找，再解析 `.lnk` 的 `TargetPath`。

**问题**：Tauri 应用的「程序目录」与「数据目录」完全分离，且数据目录不叫 alist。
现象：删掉 `D:\alist-desktop` 后，配置、账号口令、WebView2 缓存仍在用户目录。
解法：用 `uninstall.exe` 的 `ProductName` 与目录推断 identifier（本机 `ci.nn.alist`），再分别检查 `%APPDATA%` / `%LOCALAPPDATA%`；两个目录都要删。

## 可复用内容

- 绿色/Tauri 应用的「删干净」清单：程序目录 → `%APPDATA%\<identifier>` → `%LOCALAPPDATA%\<identifier>`（含 `EBWebView`）→ 开始菜单与桌面快捷方式 → 卸载注册项 → 服务/驱动 → Run 与启动文件夹 → 计划任务 → 防火墙规则 → 端口 → Prefetch/Recent。
- 归属判定法：注册表或目录名只要「看起来像」，就回读其指向的真实路径或 `UninstallString`，确认后再删。
- 该流程可直接套用于下一次「删干净」类请求（先枚举证据、再删、最后六类复查）。

## 交付物与关联路径

- 本报告：`01_报告\2026-12-09_卸载alist-desktop.md`
- 无脚本、无产物、无原件备份（备份压缩包 18.9 KB 按用户指示已删除）
- 涉及的外部路径（工作区外，仅记录不搬运）：`D:\alist-desktop`（已不存在）、用户目录下 `AppData\Roaming\ci.nn.alist`、`AppData\Local\ci.nn.alist`（均已不存在）

## 风险与下一步

- 剩余风险：无。删除项均验证不存在；未做全盘扇区级擦除（如需彻底不可恢复，属另一类需求）。
- 未验证项：无（未运行项均已说明为「删除前即不存在」）。
- 后续建议：建议回写手册——「绿色/Tauri 应用彻底卸载的定位与复查清单」可沉淀为通用经验；并对「按名字扫注册表易误伤」补一条防误删规则。本轮为受限归档模式，未执行回写。