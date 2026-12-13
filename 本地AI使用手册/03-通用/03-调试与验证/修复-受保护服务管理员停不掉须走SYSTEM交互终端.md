---
title: "受保护服务管理员停不掉须走SYSTEM交互终端"
date: 2026-12-13
updated: 2026-12-13
domain: common
category: 03-通用/03-调试与验证
status: verified
severity: medium
stack: [Windows, PowerShell, PsExec, 服务管理]
tags: [Windows服务, SYSTEM, PsExec, 权限, 剪映, 自我保护]
---

# 问题：受保护的服务用管理员权限停不掉（Access denied），须走 SYSTEM 交互终端

## 一句话结论

厂商做了自我保护的 Windows 服务（实测剪映 CapCutServiceLS），管理员身份下 `Stop-Service`/`sc stop`/`Set-Service` 甚至注册 SYSTEM 计划任务全部被拒（Access denied）；唯一实测通过路径是 **PsExec 以 SYSTEM 弹交互终端，在终端里执行 Stop-Service + Set-Service Disabled**。本机现成工具：桌面「系统维护模式.exe」双击即可获得这种终端。

## 触发条件与影响

- 项目或功能：停用/禁用带自我保护的服务（剪映 CapCutServiceLS 实测；同类厂商守护常见）。
- 环境与版本：Windows 11 26H1，管理员账户（UAC 通过），PsExec 1.25 套件、WindowsTerminal 1.25。
- 触发条件：服务的 ACL 只授予 SYSTEM/TrustedInstaller 控制权，或服务进程有看护逻辑。
- 影响范围：不涉数据，仅服务启停；普通服务（无保护）管理员即可停，不受此限。

## 复现步骤

1. 前置条件：目标服务 Running（如 CapCutServiceLS）。
2. 操作或命令：管理员 PowerShell 里依次跑 `Stop-Service CapCutServiceLS -Force`、`sc.exe stop CapCutServiceLS`、`sc.exe config CapCutServiceLS start= disabled`。
3. 预期结果：服务停止、启动类型改 Disabled。
4. 实际结果：三者全部报「拒绝访问 / OpenService FAILED 5: Access is denied」；`Register-ScheduledTask`（哪怕 principal 指定 SYSTEM、RunLevel Highest）同样被拒——本机 `schtasks /create` 一律拒绝是既有约束。

## 证据

- 管理员下 `sc.exe config CapCutServiceLS start= disabled` → `[SC] OpenService FAILED 5: Access is denied.`（stop 同）。
- `Register-ScheduledTask` → 「拒绝访问。」
- SYSTEM 交互终端（维护终端，身份显示 NT AUTHORITY\SYSTEM）里同三条命令一次通过，回读 `Status=Stopped / StartType=Disabled`；主会话（普通权限）复核一致。

## 根因分析

- 已确认的根因：服务对象的安全描述符不给 Administrator 写权限（DACL 只留 SYSTEM），管理员令牌不带 `SeDebugPrivilege` 启用状态也不够改其配置；SYSTEM 令牌可绕过该 DACL。
- 排除过的假设：UAC 未提权（确认已是 Administrator）；服务进程看护自动拉起（停服务后进程消失，非看护问题）；服务名写错（Get-Service 能读到）。
- 问题归属：环境或依赖（厂商软件设计），非本机配置损坏。

## 最小修复

不改系统。用 PsExec 以 SYSTEM 起交互终端执行两条命令（已封装成桌面「系统维护模式.exe」，见关联）：

```powershell
# 在 SYSTEM 终端里执行（管理员停不掉的服务才需要这一步）
Stop-Service <服务名> -Force
Set-Service <服务名> -StartupType Disabled
```

手工等价命令（一次性）：`D:\Tools\superuser\PsExec64.exe -accepteula -i -s powershell` 弹出的窗口即 SYSTEM。注意 `psexec -s` 起的窗口身份是 SYSTEM，但**拉起的应用默认仍是 SYSTEM 上下文**；不要在该终端里跑来路不明的程序。

## 验证记录

- [x] 复现：管理员三连拒（Stop-Service/sc config/sc stop）。
- [x] 修复：SYSTEM 终端执行成功，服务 Stopped+Disabled。
- [x] 回归：主会话 `Get-Service` 复核一致；进程不在。

## 可复用规则

- **判据顺序**：停服务被拒（Access denied）→ 先确认自己真是管理员 → 仍拒 = 服务有 DACL 保护 → 直接走 SYSTEM 终端，**不要反复重试管理员命令、也不要改服务 ACL**（改 ACL 影响面更大）。
- 停完必须 `Get-Service` 回读 `Stopped + Disabled` 双确认，只看命令不报错不算成（sc 曾有返回 0 但没停的假成功）。
- 临时用完的服务若需要「下次用时自动起」，用 Disabled 而非删除服务；主程序启动时通常会按需拉起（剪映实测）。
- 适用条件：单机个人环境、服务无防篡改审计要求。企业域环境受 GPO 管控时先看策略，勿硬停。

## 适用范围与不适用范围

- 适用：本机管理员账户 + 厂商自保护服务（剪映 CapCutServiceLS、各类「XX 服务/守护」后台件）。
- 不适用：驱动级保护（需安全模式）、带 TP/防作弊内核模块的服务、企业托管服务。

## 剩余风险

- 系统更新或厂商更新可能重置服务启动类型（Disabled → Automatic），重查一遍即可。
- SYSTEM 终端权限极高，误敲命令后果直接；用完即 exit。

## 关联

- 相关记录：[[修复-FlClash关闭后悬空系统代理的常驻守卫与自动运行]]（同为常驻服务治理）、[[经验-微软预装应用批量清理按ABC分类分批提权卸载]]
- 相关分类：03-通用/03-调试与验证
- 相关代码、命令或文档：任务夹 `G:\AIrenwu\01_任务归档\2026-12-13_守护进程体检与超权模式工具\01_报告\2026-12-13_守护进程体检与超权模式工具.md`；工具留档 `G:\AIrenwu\脚本库\13_超权模式\README-使用与重建说明.md`
