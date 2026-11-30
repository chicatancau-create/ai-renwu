---
title: SnugWin 加手机屏"安全中止"实为克隆到达误报——扩展拓扑存库修复
date: 2026-11-26
domain: common
category: 03-调试与验证
status: verified
severity: high
stack: [Windows, WPF, IddCx, virtual-display-rs, CCD/SetDisplayConfig]
tags: [SnugWin, 虚拟显示, 克隆, 扩展拓扑, SetDisplayConfig, QueryDisplayConfig, 管道协议]
---

# 一句话结论
SnugWin「加手机屏失败：建屏过程中原主显示器脱离活动桌面」是**误报**：驱动新屏以克隆挂到物理屏同源，使物理屏 dedicated 身份哈希改变触发其保护中止；用「保持管道连接 Add → 纯拓扑旗标运行时扩展 → QueryDisplayConfig 原始字节块回传 SDC_SAVE_TO_DATABASE 存库 → Remove 复原」两段式修复后，常驻手机屏到达即扩展、建屏一次就绪（已验证）。

# 触发条件
- Windows 11 + SnugWin v1.4.0 + virtual-display-rs v0.3.1 驱动（管道 `\\.\pipe\virtualdisplaydriver`）。
- 单物理屏笔记本（本机 NE160QDM-NZL 2560x1600@300Hz 125%），设置常驻手机屏或点「设为常驻」后建屏即报中止；重启 SnugWin 复现。

# 复现与证据
- 日志 `%LocalAppData%\SnugWin\logs\snug-YYYYMMDD.log`：「加手机屏失败：建屏过程中原主显示器脱离活动桌面，已中止以保护桌面输出」「检测到显示拓扑异常（原有显示器丢失或身份安全中止），停止本次会话加屏重试」。
- CCD 60ms 轮询实测：建屏瞬间物理屏从未离开活动路径；Cherry 以**克隆**挂到同源 DISPLAY1。
- 源码：`src/SnugWin.Windows/Display/DisplayConfigService.cs:84-85` `stableId = dedicated ? HashCode.Combine(luid, source.Id, hash(TargetPath)) : hash(GDI名)`，`dedicated = source.TargetPath.Length != 0`；`CcdTopology.ActiveSources()` 对同 GDI 名克隆源覆写 `target=string.Empty` → 物理屏 dedicated 变 false → StableId 换哈希 → `PhoneDisplayService.EnsureNonCherryIntact(baseline)` 判脱离而中止回滚。

# 根因
克隆到达改变物理屏的 StableId 计算输入，保护逻辑把"身份哈希变化"误读为"物理屏脱离活动桌面"。

# 最小修复（已验证）
1. 清场：保持管道连接写 `"RemoveAll"`（必要时 `{"Remove":[0]}`），用 `GetDisplayConfigBufferSizes(QDC_ONLY_ACTIVE_PATHS=2,…)` 的 pc 判活动路径回到 1（**别用 WinForms AllScreens**：克隆共用 GDI 名会少算）。
2. 保持同一管道句柄写 `{"Add":[{"id":0,"modes":[{"width":1080,"height":1900,"refresh_rate":60}]}]}`（v0.3.x 只写、raw JSON 无 EOT；跨新连接 Remove 会被忽略）。
3. 按 pc 判到达=2 后 `SetDisplayConfig(0,None,0,None, SDC_APPLY|SDC_TOPOLOGY_EXTEND)`（0x80|0x4）运行时扩展。
4. `QueryDisplayConfig(2,&pc,pathsBlob,&mc,modesBlob,NULL)` 取原始字节块（PATH_INFO=72B、MODE_INFO=64B，**不解析**），原样回传 `SetDisplayConfig(pc,pathsBlob,mc,modesBlob, 0x80|0x20|0x200|0x400)` 存库。
5. 保持连接写 `{"Remove":[0]}` 复原；数据库按目标记忆扩展布局，之后 SnugWin 建屏到达即扩展、误报消失。
6. 编排：清场 → 重启 SnugWin 建屏 → **建屏完成后**再重启 CrossDesk 服务/GUI 重枚举（先重启服务会留「看不到 Snug 的屏」警告）。

# 验证
- 2026-11-26 11:37 实测：stageA err 0、stageB err 0（paths 2 modes 4）、Remove 后 pc=1；SnugWin 重启后「Cherry 手机屏 #0 已按 EDID 确认并切到 540x924」「虚拟屏『Snug 手机屏』#0 已就绪（540 宽）」，无中止错误；AllScreens 出现 `\\.\DISPLAY20 {X=2048,Y=0,Width=617,Height=1056}`（175% 缩放，617×1.75≈1080）；CrossDesk 日志 `monitors=2`、DXGI slot1 DISPLAY20 available=true。
- 脚本与留证：`D:\SnugWin\fix-topology4.py`、`D:\SnugWin\clean-screens.py`、`D:\SnugWin\fix-final.ps1`、`D:\SnugWin\fix-enum.ps1`、`D:\SnugWin\fix-topology.txt`、`D:\SnugWin\final.txt`、`D:\SnugWin\final2.txt`。

# 可复用规则
- 拓扑类旗标（SDC_TOPOLOGY_*）只能与 SDC_APPLY 同用且零路径零模式；与 SDC_SAVE_TO_DATABASE/SDC_ALLOW_CHANGES 混用返回 87。存库必须走 supplied-config 族（0x20|0x200|0x400|0x80）。
- `QueryDisplayConfig` 的 topologyId 出参仅 QDC_DATABASE_CURRENT 可收；QDC_ONLY_ACTIVE_PATHS 传非 NULL 返回 87。
- 判虚拟屏在否/到达/移除只比 CCD 活动路径条数；手工拼 DISPLAYCONFIG 结构体极易错位，优先原始字节块往返。
- 失败轮次会遗留占位虚拟屏（baseline 2~3 条），重试前必须 RemoveAll 清场，否则 Add 同 id 变 no-op。
- 「手机屏已创建但系统未将其上线」（attachedName=null 而 activeCherry 已列）是 EDID/名字确认竞态，清场重建可解。
- 提权执行显示拓扑脚本用 `Start-Process pwsh -Verb RunAs -WindowStyle Hidden -Wait`；控制台「选择」标记模式会阻塞 WriteConsole 致整链挂起。

# 适用与剩余风险
- 适用：SnugWin v1.4.0 + v0.3.x 驱动的单/多物理屏 Windows 11；其他 IddCx 虚拟屏克隆误报同思路。
- 剩余：CrossDesk 默认推送格为主屏（slot1 selected=false），手机会话内切换屏幕格；真实重启后的自愈链路（SnugWin 登录自启→自动重启 CrossDesk）未经历重启验证。

# 关联
- 同任务归档：`G:\AIrenwu\01_任务归档\2026-11-26_远控部署与虚拟屏拓扑修正\01_报告\2026-11-26_远控部署与虚拟屏拓扑修正.md`
- 姊妹条目：`踩坑-CrossDesk便携版开不了登录前无人值守-三层门禁与CLI输出只上控制台.md`

# 后续收尾（2026-11-26 13:37，用户决策卸载 SnugWin）
- 实测新事实：CDS_SET_PRIMARY 对 IddCx 虚拟屏返回 -2（BADPARAM，间接显示不能当主屏）；CCD sourceId 按适配器独立编号（两路皆 0），「换源编号排 slot0」不成立；CrossDesk 全天日志 0 条手机端 select_display（手机从未切格）。
- watcher v2「会话期间物理屏脱离成单屏」方案真实会话实测 err87（子集路径 SDC_USE_SUPPLIED 应用参数错），未解决，随卸载废弃。
- 已移除：SnugWin.App 进程、SnugWinAutoStart 与 SnugPrimaryWatch 任务、virtual-display-rs 驱动（官方脚本 Uninstall）、root 与 TrustedPublisher 库中指纹 5DFA7E68997ED52D4B10420407860D1C29B6F427 证书、D:\SnugWin、%LocalAppData%\SnugWin、%ProgramData%\SnugWin、H:\下载 的 SnugWin 安装包与 checksums；空目录 D:\SnugWin 被进程占用删除失败，已登记 PendingFileRenameOperations 重启时删除。
- 卸载后复核：CrossDesk 服务 Running/Automatic、无人值守 online=true、单屏 DISPLAY1；保留件未动。
- 可复用补充：卸载 IddCx 虚拟屏伴侣软件前先停拓扑 watcher 并还原双屏存档，再卸驱动与证书，避免残留单屏拓扑或信任证书。