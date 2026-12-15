---
title: "计划任务的 RestartCount 对被强杀的进程无效，要用重复触发器兜底"
date: 2026-12-14
domain: common
category: 03-通用/03-调试与验证
status: verified
severity: medium
stack: [Windows 11, 计划任务, PowerShell, Python]
tags: [计划任务, 自启动, 守护进程, 崩溃恢复, schtasks]
---

# 问题：守护进程被强杀后，计划任务设了 RestartCount 也不拉起来

## 一句话结论

`RestartCount` / `RestartInterval` 只对「任务动作自己以失败退出」成立，
**外部强杀（TerminateProcess）不算失败退出**：任务停在 Ready，`LastTaskResult=0xFFFFFFFF`，等多久都不会重启。
要兜底就在同一个任务上再加一个 `-Once -At <启动后 1 分钟> -RepetitionInterval 1min` 的重复触发器，
让「任务没在跑就启动」这条规则自己把进程拉回来；重复间隔必须单独挂在一个 `-Once` 触发器上，
不能塞进 `-AtLogOn`（能注册但缺 `StartBoundary`，行为不可靠）。

## 触发条件与影响

- 环境与版本：Windows 11 + PowerShell 7 调 `Register-ScheduledTask`（底层仍走 Task Scheduler 2.0）。
- 触发条件：后台守护进程由计划任务在登录时拉起，用户或别的程序用 `Stop-Process -Force` / 任务管理器结束它。
- 影响范围：看似「已配置崩溃自动重启」，实际一杀就永久停摆；配置界面上 RestartCount 明明是 5。

## 复现步骤

1. 前置条件：注册一个登录触发的任务，动作是常驻进程；任务设置里配 `RestartCount=5`、`RestartInterval=PT1M`。
2. 操作：等进程进入运行态后，`Stop-Process -Id <pid> -Force`。
3. 预期结果：一分钟后任务再次 Running。
4. 实际结果：任务状态停在 `Ready`，`LastTaskResult=4294967295`（0xFFFFFFFF），107 秒后仍无新进程。

## 证据

- 强杀后读任务：`State=Ready`、`LastTaskResult=4294967295`、`LastRunTime` 停在强杀时刻；
  107 秒内该进程名进程数为 0，任务没有重跑记录。
- 同一任务加上重复触发器后重测：强杀分别在第 10 秒、52 秒、56 秒被拉起（三次故障注入均恢复），
  `LastTaskResult` 恢复为 0。
- 反例（不可用写法）：把 `-RepetitionInterval` 加到 `-AtLogOn` 上，注册能过但没有 `StartBoundary`，
  触发时间不可预期；用 `[TimeSpan]::MaxValue` 当 `-RepetitionDuration`，XML 里被序列化成
  `P99999999DT23H59M59S`，属非法值；`Unregister-ScheduledTask` 后立刻 `Register-ScheduledTask` 会撞
  「任务仍在删除中」。
- 权限事实：普通用户注册 `-AtLogOn` 必须带 `-User`；带 `-Principal` 或「不指定用户的 AtLogOn」一律拒绝访问。

## 根因分析

- 已确认的根因：`RestartCount` 的语义是「任务**动作**失败后重启」，判定依据是动作退出码；
  进程被外部终止时任务实例的结束路径不进入这条重试逻辑，于是既不重跑也不报错，只留一个 0xFFFFFFFF。
- 排除过的假设：不是任务被禁用（`Enabled=True`）；不是触发器缺失（登录触发器还在，只是本次登录已消费）；
  不是电源/空闲条件（`DisallowStartIfOnBatteries=False`，无空闲要求）。
- 问题归属：平台机制，非本次代码引入。

## 最小修复

```powershell
# 触发器一：登录即起
$t1 = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
# 触发器二：启动后 1 分钟开始，每 1 分钟重复，不设 -RepetitionDuration 即为无限
$t2 = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 1)
Register-ScheduledTask -TaskName 'XxxGuard' -Trigger $t1, $t2 -Action $act -Settings $set
```

- `$set` 必须含 `MultipleInstances = 'IgnoreNew'`（防重复实例）、`ExecutionTimeLimit`（常驻给 `PT0S` 不限；
  单轮模式给 `PT10M`）、`Hidden = $true`。
- 拉起的进程自身要带单实例锁（锁文件/互斥量），因为重复触发器与登录触发可能同时命中。
- 卸载要等任务真正删完再重注册，中间加短重试等待。

## 验证记录

- [x] 复现：强杀 → `State=Ready`、`LastTaskResult=4294967295`、107 秒无重启。
- [x] 修复后：三次强杀分别在 10 / 52 / 56 秒恢复，进程数回到 1。
- [x] 单实例：连续启动两次，第二次直接退出，进程数仍为 1。
- [x] 卸载/重装：`Unregister` → `Register` 端到端通过（含删除中重试）。
- [ ] 未测：机器休眠唤醒、组策略强制刷新任务定义等场景是否影响重复触发器的节奏。

## 可复用规则

**给后台程序配「异常退出自动重启」时，先问一句：它是自己失败退出，还是会被别人杀掉。**
会被人杀（任务管理器、`Stop-Process`、杀软、更新器）就必须另加重复触发器，间隔取 1 分钟量级即可；
`RestartCount` 只当作动作失败的补充，不当唯一保底。
注册前先确认「普通用户 + AtLogOn + 必须带 -User」这条权限底线，能省一轮拒绝访问。

## 适用范围与不适用范围

- 适用：Windows 计划任务托管的守护进程、本地服务包装程序、开机自启的轮询脚本。
- 不适用：真正的 Windows 服务（由 SCM 管恢复策略，`sc failure` / `Restart-Service` 语义不同）；
  一次性任务（重复触发会反复重跑，应该用 `RestartCount` 或不设保底）。

## 剩余风险

重复触发器是「不管上一次怎么结束，看到没在跑就起」的策略，**如果程序因配置错误秒退，会变成每分钟一次的失败循环**。
所以程序侧必须写 `last_error` 与重试计数，并在连续失败时降级为只记录不重启，避免日志被刷爆。

## 关联

- 相关记录：[[规则-Codex持续模式用派生模型目录防Magpie重写]]（同一套工具的守护进程）、
  [[踩坑-计划任务action裸命令名报0x80070002须写全路径]]（同属计划任务注册类踩坑）
- 相关分类：[[03-通用/03-调试与验证/README|调试与验证]]
- 相关代码、命令或文档：`New-ScheduledTaskTrigger -Once -RepetitionInterval`、`Register-ScheduledTask -Settings`、
  `MultipleInstances`、`ExecutionTimeLimit`
