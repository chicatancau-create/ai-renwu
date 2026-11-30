---
title: CrossDesk 防窥屏报「Capture changed」异常：断开自动锁屏导致锁屏态重连竞态
date: 2026-11-26
domain: common
category: 03-调试与验证
status: verified
severity: medium
stack: [CrossDesk v1.7.7-20261124, Windows 11, WGC/DXGI 捕获, 隐私屏]
tags: [CrossDesk, 隐私屏, 防窥屏, CaptureChanged, lock_on_disconnect, 安全桌面, 竞态]
---

# 一句话结论

手机端菜单里「隐私屏异常：Capture changed; privacy screen is being turned off」不是隐私屏功能坏了，而是 `lock_on_disconnect = true` 让每次远端断开都锁机，下一次重连发生在锁屏（credential-ui）上；解锁恢复捕获时后端重启发出的 capture-stop 通知撞上正在生效的隐私自动启用，控制器按设计 FailLocked。把两处配置的 `lock_on_disconnect` 改 false 即消除该触发链。

# 触发条件

- CrossDesk 安装版（无人值守已开），GUI 配置 `enable_privacy_screen = true`（连接时自动开隐私屏）。
- `lock_on_disconnect = true`（默认值）：最后一个控制端断开 → 主机锁屏。
- 手机在锁屏状态下重连，或断开后立刻重连；用户随后解锁。

# 复现与证据（2026-11-26 实测日志）

GUI 日志 `C:\Users\Admin\AppData\Local\CrossDesk\logs\crossdesk.log`：

- `[13:39:27.783] connection_runtime.cpp:264 Requested screen lock after last controller disconnected` —— 断开即锁机的直接证据。
- `[13:38:21.380] screen_capturer_win.cpp:1745 secure desktop state: active=true, stage='credential-ui'` —— 重连时处于锁屏。
- `[13:38:20.947] screen_capturer_dxgi.cpp:279 DXGI: DuplicateOutput failed, hr=-2147024891`（E_ACCESSDENIED，安全桌面下属正常）→ 回退 WGC。
- `[13:39:03.624] privacy_controller.cpp:64 Privacy: state=2 ... reason=Enabling privacy on connection`（解锁后恢复重试）。
- `[13:39:03.667]` 与 `[13:39:04.701] privacy_controller.cpp:64 Privacy: state=5 ... reason=Capture changed; privacy screen is being turned off`。
- `[13:39:04.690] privacy_band_guard.cpp:253 Privacy high-band broker ready` + `privacy_backend_win.cpp:462 reconciled local cover` —— 本地黑罩其实已建好，但随即被控制器撤掉（手机侧因此报异常、按钮灰）。
- 服务日志 `C:\ProgramData\CrossDeskUnattended\logs\` 同见 `state=0 Privacy screen requires the unlocked Default desktop` 与 `state=1 High-band privacy screen available` 随锁/解振荡。

# 根因（源码行号，副本在 G:\数据备份\CrossDesk-portable-20261126\src\）

- `privacy_controller.cpp:171-181` `CaptureChanged(bool running)`：`!running` 且不在 `waiting_for_initial_capture` → `FailLocked("Capture changed; privacy screen is being turned off")`。
- `privacy_controller.cpp:136-150`：`SuspendForDesktop` 置 `resume_after_unlock_`；`ResumeAfterDesktopRecovery` 在 `capture_running_` 时重新 `EnableOnConnection`。
- `screen_capturer_win.cpp:454-457` `NotifyPrivacyCapture` → `privacy_->CaptureChanged`；`:461` Init 通知 false；`:1140/1225/1256` 安全桌面恢复重启捕获后端时再通知 false。
- 竞态窗口：解锁恢复 → 先 `ResumeAfterDesktopRecovery` 开始启用隐私（state=2），紧接着后端重启的 capture-stop 通知到达 → `CaptureChanged(false)` 判失败 → state=5。属上游时序缺陷，二进制不可改，只能消除触发条件（锁屏态重连）。

# 最小修复（已执行 13:47）

1. 备份：`G:\数据备份\crossdesk-config-backup-20261126\{config.ini,shared-identity.json}`。
2. 提权：`taskkill /IM CrossDesk.exe /F` → `CrossDesk.exe --service-stop`。
3. 两文件字符串替换 `lock_on_disconnect = true` → `false`：
   - GUI：`C:\Users\Admin\AppData\Local\CrossDesk\cache\config.ini`；
   - 服务共享：`C:\ProgramData\CrossDeskUnattended\shared-identity.json` 内嵌 host_config INI 串（同键同格式）。
4. `--service-start`；服务自动拉起新 GUI。复核两文件均 false、`enable_privacy_screen = true` 保留、服务 Running+Automatic。
5. 脚本与日志：`%TEMP%\privacy-fix.ps1` / `%TEMP%\privacy-fix.txt`。

# 验证

- 配置复核通过；服务与 GUI 重启正常（新 GUI pid 36876）。
- 断开不再锁机 ⇒ 重连落在已解锁桌面 ⇒ 不再进入安全桌面恢复竞态链。
- 手机端「连接时自动开隐私屏 → 本地黑罩」的端到端确认需用户重连一次（待真机验证，见剩余风险）。

# 可复用规则

- 隐私屏/防窥类「异常」先查会话是否发生在安全桌面（锁屏/凭据 UI/UAC）：日志搜 `secure desktop state`、`requires the unlocked Default desktop`、`DuplicateOutput failed`。
- `Capture changed` 是控制器对捕获中断的保护性失败，不等于功能损坏；找谁在启用窗口内发了 capture-stop。
- CrossDesk 双配置源：登录后的会话读 GUI cache `config.ini`；登录前服务读 `shared-identity.json` 内嵌 host_config。改策略要两处同改，且先停 GUI+服务再改（运行中 GUI 会回写）。
- 取舍要写明：关 `lock_on_disconnect` 后断开不再自动锁机，本地物理安全下降；会话内防窥罩仍挡本地视线。

# 适用与剩余风险

- 适用 CrossDesk v1.7.7-20261124 安装版 + Windows 11；便携版无此隐私屏路径组合时不适用。
- 剩余风险：用户手动 Win+L 后在锁屏态重连，仍可能复现同一上游竞态（先解锁再重连可避）；端到端真机确认待用户重连。
- 回滚：还原备份两文件，或把键改回 true 后重启服务与 GUI。

# 关联

- `03-通用/03-调试与验证/踩坑-CrossDesk便携版开不了登录前无人值守-三层门禁与CLI输出只上控制台.md`
- 归档：`G:\AIrenwu\01_任务归档\2026-11-26_远控部署与虚拟屏拓扑修正\01_报告\2026-11-26_远控部署与虚拟屏拓扑修正.md`