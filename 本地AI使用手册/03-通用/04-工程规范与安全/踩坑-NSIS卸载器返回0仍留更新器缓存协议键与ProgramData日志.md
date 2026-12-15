---
title: NSIS/Electron 应用官方卸载器返回 0 仍有残留：更新器缓存、ProgramData 日志与协议/磁贴键
date: 2026-12-10
domain: common
category: 04-工程规范与安全
status: verified
severity: medium
stack: [Windows 11, PowerShell 7, NSIS, Electron, 商汤小浣熊 1.3.0 / 1.3.2]
tags: [卸载, 残留扫描, NSIS, Electron, AppData, ProgramData, ACL, 注册表, 提权, TEMP, 扫描面]
---

# 一句话结论

官方卸载器（NSIS 打包，`/allusers /S` 静默）返回 **退出码 0 只代表“卸载脚本跑完了”**，不代表删干净：本次商汤小浣熊留下 6 类残留——426 MB 更新器缓存、`%APPDATA%` 设备标识、`C:\ProgramData` 安装日志（普通权限删不掉）、`HKCU\Software\Classes` 协议键与 `Start\TileProperties` 磁贴键、`%USERPROFILE%\.<app>` 用户级点目录（可达 4.9 GB）、`%TEMP%\~nsu*.tmp` 卸载器自身临时副本；必须按「卸载后逐位置复扫」清单验收，且**注册表要整树深搜，不能只枚举 `SOFTWARE` 直接子键**。

# 触发条件与影响

- 项目或功能：Windows 桌面软件彻底卸载（Electron + NSIS + 自带更新器）
- 环境与版本：Windows 11 / PowerShell 7.6.4；商汤小浣熊 1.3.0（Publisher `Raccoon Team`），装在 `D:\商汤小浣熊`，含 `@raccoonoffice-desktop` 子目录
- 触发条件：用户“删干净”要求下，仅执行官方卸载器就以为结束
- 影响范围：残留约 426 MB 缓存 + 一个设备标识文件 + 注册表两个协议键/一个磁贴键；用户视角「已卸载但仍占空间、仍被识别为已安装设备」

# 复现步骤

1. 前置条件：安装该应用并至少启动一次（会产生用户数据与更新器缓存）
2. 操作或命令：
   - 杀进程：`Get-Process -Name '商汤小浣熊' | Stop-Process -Force`（本次 5 个进程）
   - 静默卸载：`Start-Process '<真实安装目录>\Uninstall 商汤小浣熊.exe' -ArgumentList '/allusers','/S' -Wait -PassThru`
   - 路径取自注册表 `UninstallString`：1.3.0 在 `D:\商汤小浣熊`，重装的 1.3.2 变成 `D:\1\@raccoonoffice-desktop`
3. 预期结果：安装目录与所有数据目录消失
4. 实际结果：退出码 0；主程序文件、两个 `.lnk`、`HKLM\...\Uninstall\{90a89ad7-…}` 已消失，但上述 4 类残留仍在（详见证据）

# 证据

脱敏后的实测输出（用户名目录记为 `C:\Users\<已脱敏>`）：

```text
# 卸载后安装目录仍在（空壳）
D:\商汤小浣熊\@raccoonoffice-desktop      （0 文件）
# 更新器缓存
C:\Users\<已脱敏>\AppData\Local\@raccoonoffice-desktop-updater\installer.exe   426.06 MB
# 用户数据
C:\Users\<已脱敏>\AppData\Roaming\office-raccoon\desktop-device-identity.json
# 安装/卸载日志（Owner = BUILTIN\Administrators）
C:\ProgramData\office-raccoon\logs\installer\2026...-install-*/install.log 等 3 份
# 注册表深搜仍有命中
HKEY_CURRENT_USER\Software\Classes\office-raccoon
HKEY_CURRENT_USER\Software\Classes\raccoon-work
HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Start\TileProperties\W~com.sensetime.desktop.raccoon.v6
# 普通权限删 ProgramData 日志
Remove-Item 'C:\ProgramData\office-raccoon' -Recurse -Force
→ Access to the path '...\install.log' is denied.
```

第 2 轮实测（2026-12-14，1.3.2 重装后复删，脱敏同上）：

```text
# 安装路径随重装变化，不能沿用旧报告的路径
D:\1\@raccoonoffice-desktop                        1,142.8 MB
# 第 6 类残留：卸载器把自己解包到 TEMP 的副本
%TEMP%\~nsu.tmp、%TEMP%\~nsu1.tmp                  各含一份卸载器 exe
# 用户级点目录清过一次后重新长回 4.9 GB（重装后首次启动即下载运行时）
C:\Users\<已脱敏>\.office-raccoon                  4,905.54 MB（agent 2,398.9 + user-data 2,506.3；workspace 为空）
# 协议键/磁贴键被安装包重新写回，本轮初查漏检、归档复核才发现
HKEY_CURRENT_USER\Software\Classes\office-raccoon                  Test-Path = True
HKEY_CURRENT_USER\Software\Classes\raccoon-work                    Test-Path = True
HKEY_CURRENT_USER\...\Start\TileProperties\W~com.sensetime.desktop.raccoon.v6   存在
# 两次卸载的共同点：.lnk 与 HKLM 卸载项都由卸载器自己删掉了
```

# 根因分析

- 已确认的根因（三条，互不覆盖）：
  1. NSIS 卸载清单只登记安装器自己写入的文件，**不登记运行时生成的 AppData/ProgramData 数据**与**自动更新器下载的整包安装器**；
  2. 安装器以管理员身份写 `C:\ProgramData\<app>` 日志，文件 Owner 为 `BUILTIN\Administrators`，普通令牌无删除权（`IsInRole(Administrator)` 为 False 时必失败）；
  3. 应用自注册的协议/自定义类（`HKCU\Software\Classes\<app>`）与开始菜单磁贴缓存（`Start\TileProperties\W~<包标识>`）不属于卸载脚本覆盖范围。
- 排除过的假设：不是卸载器失败（退出码 0、主文件与 `.lnk` 确已删除）；不是权限问题导致整体未执行（其他目录删得掉）；不是回收站/安全软件拦截（同类删除在其他路径正常）。
- 问题归属：环境或依赖（打包工具行为），非本次操作引入。
- **第 5 类残留（2026-12-11 复核补充）**：用户级数据目录 `C:\Users\<已脱敏>\.office-raccoon` **4.8 GB** 卸载器同样不清理，内含应用自带运行时——内嵌 Python + 便携 Git 1.59 GB、内嵌 LibreOffice + poppler 1.12 GB、运行时资源包 1.09 GB、内嵌 Chromium 0.69 GB、示例场景 + 技能 0.31 GB。2026-12-10 卸载当天（日志末次写入 18:53）之后该目录再无活动；2026-12-11 复核主程序 `D:\商汤小浣熊\`、注册表卸载项、进程、自启动均不存在后，整目录删除，C 盘可用 133.31 → 138.22 GB（回收 4.91 GB）。目录内唯一近似“数据”的只有 `user-data\memory\memory-v2.sqlite`（4 KB）+ 580 KB wal，属软件自身会话记忆，无用户文档/图片。**判据：自带运行时的 Electron/AI 客户端（内嵌 Python/LibreOffice/Chromium 等）卸载后，必须额外检查 `%USERPROFILE%\.<app>` 这类点开头的用户级目录**，它们常以应用名而非包名命名（本例 `.office-raccoon` 对应 `@raccoon/office-desktop`），只在 `%LOCALAPPDATA%`/`%APPDATA%` 下找会漏掉。
- **第 6 类残留（2026-12-14 补充）**：`%TEMP%\~nsu*.tmp`。NSIS 卸载器运行时把自身复制到临时目录执行，正常结束应自删，静默/异常场景会遗留完整卸载器副本（本轮两个：`~nsu1.tmp` 与本轮卸载同分钟、`~nsu.tmp` 属同日更早一次）。卸载后顺手清 `%TEMP%\~nsu*.tmp` 即可，无副作用。
- **第 7 类残留（2026-12-15 补充）**：Windows 防火墙入站放行规则。应用首次联网时系统（或安装器）替它写的「允许入站」规则不会随卸载撤销——本例 `DisplayName` 直接等于应用名，规则名形如 `TCP Query User{<GUID>}D:\<app>\<app>.exe`，`Program` 指向已删除的 exe。这类规则普通令牌删不掉（`Remove-NetFirewallRule` 报「拒绝访问」、`netsh` 报 requires elevation），须 `Start-Process ... -Verb RunAs` 提权删，详见 `03-通用/03-调试与验证/踩坑-删防火墙规则报拒绝访问-普通令牌下netsh与NetSecurity都须提权.md`。
- **本轮漏检的根因（2026-12-14）**：`HKCU\SOFTWARE`、`HKLM\SOFTWARE` 的**直接子键**里确实没有 `raccoon`，据此判定"注册表为零"就错了——协议键在 `HKCU\SOFTWARE\Classes\...`、磁贴键在 `HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Start\TileProperties\...`，都属更深分支。**枚举一层子键 ≠ 深搜**，`reg query <根> /f <关键词> /s /k` 才覆盖；这类误判在文件全部删净时最危险（看起来"零残留"，实际有失效协议处理程序指向已删程序）。
- **`.office-raccoon` 的再生规律（2026-12-14）**：12-11 清过一次 4.80 GB，重装后不到一小时又长到 4.91 GB。体积与使用时长大致无关、与"是否首次启动过"关系更大（首次启动即下载内置运行时与技能包）。整删前只核实了里面的 `workspace` 为空、无用户文档。

# 最小修复

按位置定点清理，不做全盘删除：

1. `Remove-Item -LiteralPath 'D:\商汤小浣熊' -Recurse -Force`（空壳目录）
2. `Remove-Item -LiteralPath "$env:LOCALAPPDATA\@raccoonoffice-desktop-updater" -Recurse -Force`
3. `Remove-Item -LiteralPath "$env:APPDATA\office-raccoon" -Recurse -Force`
4. `%TEMP%\raccoon-browser-view-*` 一并删
5. `Start-Process pwsh -Verb RunAs -ArgumentList '-NoProfile','-Command',"Remove-Item -LiteralPath 'C:\ProgramData\office-raccoon' -Recurse -Force" -Wait`（一次 UAC 提权，实测退出码 0）
6. 删三个 `HKCU` 键（协议/自定义类键删前确认归属本应用）
7. 复扫：`reg query HKCU /f <关键词> /s /k`、`reg query HKLM /f <关键词> /s /k`、`Test-Path` 全部关键路径、进程/服务/计划任务/快捷方式/防火墙各查一遍
8. `%TEMP%\~nsu*.tmp` 一并删（卸载器自己的临时副本，与业务无关）
9. 重装后再删的场合：安装路径、用户目录体积都会变，路径现取注册表、体积重现测，不复用上一次报告里的数字

是否影响接口、数据、配置：无——目标均为本应用私有数据，删后不影响其他软件；重装会重建设备标识与更新器缓存。

# 验证记录

- [x] 格式化或静态检查：不适用（无代码改动）
- [x] 类型检查或编译：不适用
- [x] 单元、集成或端到端测试：不适用
- [x] 构建：不适用
- [x] 启动或手动回归：
  - 卸载器退出码 **0**（实测）
  - 4 个关键路径 `Test-Path` 全部 **False**
  - 进程 0 / 服务 0 / 计划任务 0
  - `reg query HKCU|HKLM /f raccoon /s /k`、`/f 小浣熊` 全部**无匹配**
  - 用户桌面 + `C:\Users\Public\Desktop` + 两处开始菜单无相关 `.lnk`；`D:\` 根目录无相关目录；防火墙规则无相关项；`Get-AppxPackage` 无 `raccoon/sensetime`
  - 回收约 1.7 GB（D 盘可用 105.92 GB）
  - 第 2 轮（2026-12-14，1.3.2）：同上清单复核，文件系统/卸载项/进程/快捷方式零残留，另删 `~nsu*.tmp` 与 `.office-raccoon` 4,905.54 MB，共 6.39 GB；**但 `HKCU` 协议键 2 个 + 磁贴键 1 个仍在（本轮未清，属未完成项）**

# 可复用规则

卸载 NSIS/Electron 类应用时，**官方卸载器只是第一步**，按下面清单逐项验收（每条都要有 `Test-Path`/搜索证据，不能只看退出码）：

1. 卸载器退出码与「安装目录是否还在」分开记录；空壳目录要单独删。
2. `%LOCALAPPDATA%\<app>`、`%LOCALAPPDATA%\<app>-updater`、`%APPDATA%\<app>`、`C:\ProgramData\<app>` 四个数据位各查一遍；`-updater` 目录常藏着整包安装器（本次 426 MB）。
3. `C:\ProgramData\<app>` 若 Owner 是 `BUILTIN\Administrators`，普通会话必拒绝访问 → 用 `Start-Process -Verb RunAs` 提权删，别去改 ACL。
4. `HKCU\Software\Classes\<app>`（协议/自定义类）与 `…\Start\TileProperties\W~<包标识>` 卸载器一律不清，且**必须整树深搜**：`reg query "HKCU" /f <关键词> /s /k`（PowerShell 侧 `Get-ChildItem 'HKCU:\Software' -Recurse -Force`）。只枚举 `SOFTWARE` 的直接子键会漏掉这两个分支——2026-12-14 就是这么漏掉 3 个键、误报"注册表零残留"的。
5. 卸载前必须先杀进程（Electron 常有 5+ 同名进程），否则文件占用导致半途失败。
6. 复扫包含：进程名、服务、计划任务、四处快捷方式、防火墙规则、`Get-AppxPackage`、`%TEMP%` 同名目录与 `~nsu*.tmp`。
7. 用户级点目录 `%USERPROFILE%\.<app>` 整删前，先确认里面的 `workspace`/文档目录没有非缓存文件；空的才可整目录删，否则先问。
8. 重装后再删时，安装路径与体积都会变（1.3.0 在 `D:\商汤小浣熊`、1.3.2 在 `D:\1\@raccoonoffice-desktop`），一切现取现测，不复用旧报告。
9. **防火墙规则与桌面壳配置是两条独立残留面**（2026-12-15 补充，Herdsman 实例）：防火墙按 `DisplayName` 查、删除须提权；DeskBox 这类文件夹映射启动器里，同一图标可能在 `widget-layout.json` 同时有 `items` 条目、`fileAddedAt` 时间戳键、`FileStackGroupOrder` 转义字符串三处记录，卸载时要一并清。**扫描陷阱**：`%APPDATA%` 下形如 `<app>-v0.4.2-….exe` 的条目可能是**目录**（`Mode d----`，WebView2 用户数据），按单文件体积判断会看错，务必先看 `Mode`。

# 适用范围与不适用范围

- 适用：NSIS 打包、带独立更新器的 Electron 桌面应用；Windows 10/11 上以管理员安装、普通用户会话卸载的场景。
- 不适用：MSI/MSIX 安装包（卸载路径与数据位不同，MSIX 走 `Get-AppxPackage` 体系）；绿色/便携版（无卸载器，直接删目录即可，参见 alist-desktop 任务）；服务端组件（还要额外查服务与内核驱动）。

# 剩余风险

- **本机当前状态（2026-12-14 归档复核时）**：程序与数据目录已删净，但 `HKCU\Software\Classes\office-raccoon`、`raccoon-work` 与 `Start\TileProperties\W~com.sensetime.desktop.raccoon.v6` 三处仍在，指向已删除的 exe（失效协议处理程序）。删除只需删这 3 个 `HKCU` 键、无需提权，但归档轮次不执行归档外操作，待用户确认后执行。
- 未做全盘逐字节扫描，理论上仍可能有其他位置（如系统还原点、`$Recycle.Bin`）留存镜像；本次按常规残留位置全部核对为零命中。
- 提权删除依赖 UAC 交互（本机 `ConsentPromptBehaviorAdmin=0` 时可静默，但需要有一次提权调用）；若用户拒绝 UAC，`C:\ProgramData\<app>` 会留日志。
- 重装同一应用会重新生成设备标识，若服务端按设备识别，属于新设备。

# 关联

- 相关记录：`规则-卸载删除软件必须连快捷方式与全部残留一起清干净.md`（用户长期规则与全清单）、`经验-源码版Electron应用干净卸载三处与DeskBox格子快捷方式真身位置.md`（源码版 Electron 三处）、`规则-本机管理员提权可静默完成不要推给用户.md`（提权方式）
- 相关分类：`03-通用/04-工程规范与安全`
- 相关代码、命令或文档：执行记录 `01_任务归档/2026-12-10_商汤小浣熊彻底卸载/01_报告/2026-12-10_商汤小浣熊彻底卸载.md`（1.3.0 与 1.3.2 两轮都在这一份，含第 2 轮任务清单与踩坑）；第 5 类残留的取证在 `01_任务归档/2026-12-11_C盘体检与小浣熊残留清理/01_报告/2026-12-11_C盘体检与小浣熊残留清理.md`