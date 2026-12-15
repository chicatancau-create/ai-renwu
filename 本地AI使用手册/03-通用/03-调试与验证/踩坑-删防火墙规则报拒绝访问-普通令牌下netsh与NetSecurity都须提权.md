---
title: "删软件残留的 Windows 防火墙放行规则报「拒绝访问」：普通令牌下 NetSecurity 与 netsh 都须提权"
date: 2026-12-15
domain: common
category: "调试与验证"
status: verified
severity: low
stack: [Windows 11, Windows Defender Firewall, PowerShell 7.6.4, NetSecurity 模块, netsh advfirewall, UAC]
tags: [防火墙, firewall, 卸载残留, 提权, UAC, RunAs, Remove-NetFirewallRule, netsh]
---

# 问题：删软件残留的防火墙放行规则一直「拒绝访问」

## 一句话结论

软件卸载后遗留的 Windows 防火墙放行规则（`DisplayName` 常等于软件名、`Program` 指向已删除的 exe），在普通令牌会话里 `Remove-NetFirewallRule` 报「拒绝访问」、`netsh advfirewall firewall delete rule` 报 `The requested operation requires elevation`；`IsInRole(Administrator)` 为 `False` 即为提权问题，用 `Start-Process powershell -Verb RunAs` 跑一次性脚本即可删除（会弹一次 UAC），删除后必须复扫确认 0 条。

## 触发条件与影响

- 项目或功能：软件彻底卸载后的残留清理（NSIS/Electron 类应用尤甚，它们常带"允许入站"的自动放行）
- 环境与版本：Windows 11；PowerShell 7.6.4；NetSecurity 模块（`Get-NetFirewallRule`/`Remove-NetFirewallRule`）；`netsh advfirewall`
- 触发条件：在非管理员（UAC 过滤令牌）会话里按 `DisplayName` 删规则
- 影响范围：规则删不掉，卸载后仍留「允许入站」策略指向已删除的 exe；按常规清单复扫会误报"零残留"

## 复现步骤

1. 前置条件：普通（非提权）PowerShell 会话；存在一条 `DisplayName='<软件名>'` 的入站放行规则
2. 操作或命令：`Remove-NetFirewallRule -DisplayName '<软件名>'`；或 `netsh advfirewall firewall delete rule name="<软件名>"`
3. 预期结果：规则被删除
4. 实际结果：前者返回 `拒绝访问。`；后者返回 `The requested operation requires elevation (Run as administrator).`；`IsInRole(Administrator)` 为 `False`

## 证据

脱敏后的实测输出（2026-12-15，卸载 Herdsman 后的残留规则）：

```text
管理员权限: False
Remove-NetFirewallRule -DisplayName 'Herdsman'      → 拒绝访问。
netsh advfirewall firewall delete rule name="Herdsman"
    → The requested operation requires elevation (Run as administrator).

删除前：Get-NetFirewallRule -DisplayName 'Herdsman'
    2 条：Inbound / Allow / Enabled=True / Profile=Private,Public
    规则名形如 TCP Query User{<GUID>}<安装目录>\<app>.exe 与 UDP 版

提权脚本执行后：日志 SUCCESS，复扫 Get-NetFirewallRule -DisplayName '<软件名>' → 0 条
```

注意：提权子进程的 stdout 不会回到当前会话，靠日志文件回读。

## 根因分析

- 已确认的根因：防火墙策略存储只接受持有 elevated token 的调用方修改；标准用户/过滤令牌即便属于 Administrators 组，`Remove-NetFirewallRule` 与 `netsh advfirewall` 都会被拒。`IsInRole(Administrator)=False` 是判据。
- 排除过的假设：不是规则被组策略锁定（`Get-NetFirewallRule` 读得到、`Enabled` 读得到）；不是安全软件拦截（同会话删普通文件正常）；不是 NetSecurity 模块缺失（读取类 cmdlet 可用）。
- 问题归属：环境（UAC 标准行为），非本次操作引入。

## 最小修复

把删除与复查写进临时 `.ps1`（UTF-8 带 BOM + CRLF，管理员 PowerShell 读无 BOM 中文脚本会按 GBK 解析报错）：

```powershell
try {
  Remove-NetFirewallRule -DisplayName '<软件名>' -ErrorAction Stop
  "SUCCESS" | Out-File -LiteralPath '<日志路径>' -Encoding utf8
} catch {
  "FAILED: $($_.Exception.Message)" | Out-File -LiteralPath '<日志路径>' -Encoding utf8
}
Get-NetFirewallRule -DisplayName '<软件名>' -ErrorAction SilentlyContinue |
  ForEach-Object { $_.DisplayName + ' | ' + $_.Enabled } | Add-Content -LiteralPath '<日志路径>' -Encoding utf8
```

再提权执行并回读日志：

```powershell
Start-Process powershell.exe -Verb RunAs -PassThru -Wait `
  -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','<临时脚本路径>'
Get-Content -LiteralPath '<日志路径>'
```

跑完删掉临时脚本与日志。不影响其他规则、不影响网络连通性（删的只是已卸载程序自己的放行项）。

## 验证记录

- [x] 静态检查：删前 `Get-NetFirewallRule -DisplayName` 2 条（Enabled=True）
- [x] 端到端：提权脚本日志 SUCCESS，删后同命令 0 条
- [x] 手动回归：规则指向的 exe 与安装目录均已不存在，删除未影响其他防火墙规则
- [ ] 单元/集成/构建：不适用

## 可复用规则

1. **卸载复扫清单里必须有防火墙一项**：`Get-NetFirewallRule -DisplayName '<软件名>'`；规则的 `Program` 指向已删 exe 即属残留。
2. **删这类规则一律走提权**：`Start-Process ... -Verb RunAs`，普通会话里两种命令都会失败，反复重试无意义。
3. **提权脚本把结果写文件回读**，别指望 stdout 或退出码回传；UAC 会弹窗，属预期副作用。
4. **只按 `DisplayName` 精确匹配删除**，不要 `*软件名*` 通配批量删——同名规则可能属于仍在用的程序。
5. 判断是不是提权问题：先看 `IsInRole(Administrator)`，再看报错文案（`拒绝访问` vs `requires elevation`）；两者一致即可定性，不必反复换命令试。

## 适用范围与不适用范围

- 适用：Windows 10/11 本机，卸载软件后清理残留防火墙规则。
- 不适用：域环境里由组策略下发的规则（删了会被策略刷回，先看 `(Get-NetFirewallRule -DisplayName '<名>').PolicyStoreSourceType` 是否 `GroupPolicy`）。

## 剩余风险

未发现已知剩余风险。若用户拒绝 UAC，规则会保留，需确认后再删；该规则指向的 exe 已删除时不再产生实际放行效果，但复扫仍应记为残留。

## 关联

- 相关记录：`03-通用/04-工程规范与安全/踩坑-NSIS卸载器返回0仍留更新器缓存协议键与ProgramData日志.md`（第 7 类残留）、`03-通用/03-调试与验证/修复-Windows防火墙长期全关后安全开启与远程工具放行.md`、`03-通用/03-调试与验证/踩坑-PsExec在普通shell装服务被拒需Start-Process提权.md`
- 相关分类：`03-通用/03-调试与验证`
- 相关代码、命令或文档：`01_任务归档/2026-12-15_卸载Herdsman/01_报告/2026-12-15_卸载Herdsman.md`
