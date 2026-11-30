---
title: 源码版 Electron 应用干净卸载三处；DeskBox 格子快捷方式真身在 E:\DESKBOX\<格子名>\
date: 2026-11-26
domain: common
category: 04-工程规范与安全
status: verified
severity: low
stack: [Super Productivity, Electron, DeskBox, Windows 11]
tags: [卸载, 源码版, Electron, DeskBox, 桌面整理, 快捷方式, git bundle, userdata]
---

# 一句话结论

源码跑起来的 Electron 应用（本例 Super Productivity）没有卸载注册表键也没有卸载器，「删干净」= 删仓库目录 + 删 `%APPDATA%\<appname>` userdata + 删桌面整理工具格子里的快捷方式；本机 DeskBox 的格子快捷方式真身存在 `E:\DESKBOX\<格子名>\*.lnk`（桌面与开始菜单看起来是空的），删掉 lnk 格子图标即时消失（DeskBox 实时扫文件夹），不必改 `widget-layout.json` 也不必重启 DeskBox。

# 触发与识别

- 用户给的是 DeskBox 格子截图，图标名截断（`SUPERPRO DUCTIVI...` = SUPERPRODUCTIVITY）。
- 开始菜单（用户+ProgramData）、卸载注册表三处（HKCU/HKLM/WOW6432Node Uninstall）、Run 键、计划任务全 0 命中 ⇒ 不是安装版。
- `D:\` 顶层目录列表见 `Super Productivity（任务管理工具）`：含 `.git`、`node_modules`、`electron/`、`启动 Super Productivity.bat`（内容 `start "" "%~dp0node_modules\electron\dist\electron.exe" "%~dp0."`）⇒ 源码版。
- 格子条目定位：`%LOCALAPPDATA%\DeskBox\data\widget-layout.json` 里 `Item:E:\DESKBOX\学习软件\SUPERPRODUCTIVITY-X64.LNK`；WScript.Shell 读 lnk 目标确认指向仓库内 bat。

# 最小修复（2026-11-26 实测顺序）

1. 备份到 `G:\数据备份\superProductivity-backup-20261126\`：
   - `userdata\`：robocopy `%APPDATA%\superProductivity` /E，/XD 纯缓存（Cache、Code Cache、GPUCache、DawnGraphiteCache、DawnWebGPUCache、blob_storage）；任务数据在 IndexedDB/Local Storage/WebStorage，必须留。
   - `repo.bundle`：`git bundle create … --all`（166907794 字节）；删前先查 `git status --short` 与 `git log @{u}..HEAD`，本例与 origin 同步无未推送提交仍 bundle 兜底。
   - lnk 副本 + `README.txt`（origin/upstream URL、commit、运行方式、恢复步骤）。
2. 删 `E:\DESKBOX\学习软件\SUPERPRODUCTIVITY-X64.LNK` → 被动全屏截图确认格子图标已消失。
3. `cmd /c rmdir /s /q "D:\Super Productivity（任务管理工具）"`（node_modules 超长路径 rmdir 可过）。
4. 删 `%APPDATA%\superProductivity`。
5. 残留扫描：E:\DESKBOX 全格子 + 开始菜单所有 lnk 的目标匹配 0；卸载/Run 注册表、`HKCU:\Software\superProductivity`、进程、AppData 目录均 0。

# 可复用规则

- 卸载请求先判安装形态：安装版有 Uninstall 键/卸载器；便携版只有目录；源码版＝仓库+启动 bat+userdata，三处都要清。
- 桌面整理工具（DeskBox）会把快捷方式搬进自己的存储目录，「桌面为空」不等于没有快捷方式；找格子图标真身先读 `widget-layout.json` 的 `Item:` 路径。
- 计划任务/进程名按关键词扫残留时注意误伤：本例 `super` 命中无关的 `DSH-SuperAgent-AutoUpdate`，只看不删。
- `widget-layout.json` 删 lnk 后仍留一条排序缓存引用，属无害（渲染以文件夹扫描为准），不要为此改运行中应用的配置或重启它。

# 剩余风险与恢复

- 恢复：代码可从 origin 重 clone（chicatancau-create/super-productivity，master b19163c32，fork 提交已推送）；**本地备份目录 `G:\数据备份\superProductivity-backup-20261126`（含 userdata 与 repo.bundle）已于 2026-11-26 16:2x 应用户「把备份也清干净」要求整目录删除**，任务数据本机不可恢复；格子图标恢复＝重建指向启动入口的 lnk 放回 `E:\DESKBOX\<格子名>\`。本条目备份步骤是通用纪律，不代表本例备份仍存在。
- 若应用曾在运行，先结束进程再删目录，否则 rmdir 报占用。

# 关联

- `03-通用/04-工程规范与安全/规则-批量删除前先落全量快照且多会话破坏性操作要互斥.md`（删前备份纪律）