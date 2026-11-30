---
title: "踩坑-笔记本凌晨自动开机是计划任务WakeToRun唤醒不是断电"
date: 2026-11-30
domain: common
category: 调试与验证
status: verified
severity: medium
stack: [Windows, powercfg, TaskScheduler, WinEventLog]
tags: [休眠, 自动开机, 唤醒定时器, WakeToRun, 断电, 电源排查, 看门狗]
---

# 问题：笔记本「休眠一段时间后自己开机」，怀疑是断电后来电自启

> `verified`：已复现、已定位根因、已修复并用 `powercfg /waketimers` 与事件日志复核通过。

## 一句话结论

不是断电，是 **计划任务 `\AI-Index-Refresh` 设置了 `WakeToRun=true`，每天 03:30 主动唤醒休眠中的机器**；已在**不删除任务**的前提下把 `WakeToRun` 改为 `false`，`powercfg /waketimers` 已变空。

## 触发条件与影响

- 项目或功能：本机（MECHREVO 蛟龙 JIAOLONG Series，BIOS `N.1.15MRO22` 2025-10-09，OS Build 28000.1）
- 环境与版本：Windows 11（Build 28000.1），电源方案「卓越性能」`2f999320-a8e1-4096-9d26-9c990ae4056d`
- 触发条件：真休眠（`PlatformAoAcOverride=0`，S0 已关）+ 存在 `WakeToRun=true` 且启用中的计划任务
- 影响范围：每夜凌晨机器自己「开机」一次（实际是从休眠镜像恢复，`Kernel-Boot ID=27 boot type 0x2`），随后空转 2–3 分钟做全盘索引重建，白白耗电、打扰用户

## 复现步骤

1. 前置条件：`powercfg /a` 只剩「休眠」可用；机器里有启用中的 `WakeToRun=true` 计划任务
2. 操作或命令（管理员）：
   ```powershell
   powercfg /waketimers
   powercfg /lastwake
   Get-ScheduledTask | Where-Object { $_.Settings.WakeToRun -and $_.State -ne 'Disabled' }
   ```
3. 预期结果：无唤醒定时器、无启用中的 WakeToRun 任务
4. 实际结果：`powercfg /waketimers` 列出唯一一条 ——
   `[SERVICE] ...\System32\svchost.exe (SystemEventsBroker) 设置的计时器在 3:29:31 过期(位于 2026-12-01 上)。原因: Windows 将执行"NT TASK\AI-Index-Refresh"计划的任务，该任务请求唤醒计算机。`

## 证据

**① 唤醒源（`Microsoft-Windows-Power-Troubleshooter` ID=1，`WakeSourceType=8`）**

```
11-27 03:29:51 | 唤醒源: 8 | Windows 将执行"NT TASK\AI-Index-Refresh"计划的任务，该任务请求唤醒计算机。
11-28 03:29:57 | 唤醒源: 8 | 同上
11-29 03:29:48 | 唤醒源: 8 | 同上
```

**② 引导类型统计（`Kernel-Boot` ID=27，近 30 天 101 条）**

- `boot type 0x2`（从休眠镜像恢复）**77 条**
- `boot type 0x0`（冷启动）**24 条**，逐一核对全部对应用户主动关机/重启；其中只有 `2026-11-17 16:29:55` 伴随 `Kernel-Power ID=41`（`BugcheckCode=0`、`SleepInProgress=5`、`PowerButtonTimestamp=0`）与 `EventLog ID=6008`「上一次系统在 11:58:28 的关闭是意外的」——**近 30 天真正的意外掉电只有 1 次**。

**③ 电池报告（`powercfg /batteryreport`）**

- 凌晨唤醒时段机器都在 AC 上，电量不掉：`11-29 03:29:45 Suspended 87%` → `03:30:21 Active AC 88%`；`11-30 03:32:06 Suspended 89%` → `08:03:22 AC 89%`
- 唯一看似「4 小时掉 49%」的 `11-26 23:30:47 → 11-27 03:29:47`，经 `powercfg /sleepstudy` 的 `LocalSprData` 核对：**这 4 小时根本没进休眠**，是机器亮着在电池上跑（≈10 W 平均功耗），不是断电
- 真休眠漏电率实测 **6.7–7.6 W**，整夜 8 小时掉约 7%，属正常范围偏高

**④ 任务本体 `%SystemRoot%\System32\Tasks\AI-Index-Refresh`**

```xml
<Date>2026-11-25T09:43:47</Date>
<Author>ZHOUMO\Admin</Author>
<Settings><WakeToRun>true</WakeToRun>
  <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
  <StartWhenAvailable>true</StartWhenAvailable>
</Settings>
<Triggers><CalendarTrigger><StartBoundary>2026-11-25T03:30:00</StartBoundary>
  <ScheduleByDay><DaysInterval>1</DaysInterval></ScheduleByDay>
</CalendarTrigger></Triggers>
<Actions><Exec><Command>C:\Windows\System32\cmd.exe</Command>
  <Arguments>/c ""D:\PyCharm\Python\python.exe" -X utf8 "D:\AI-Tool-State\fullindex\refresh.py" >> "...\refresh-task.log" 2>&1"</Arguments>
</Exec></Actions>
```

## 根因分析

- **已确认的根因**：`\AI-Index-Refresh`（用户 `ZHOUMO\Admin` 自建，2026-11-25 09:43 创建）开了 `WakeToRun=true`，每天 03:30 请求唤醒；而笔记本的 `SUB_SLEEP\RTCWAKE` 在 **AC 供电时为 1**（允许使用唤醒定时器），所以插着电休眠时它一定能唤醒机器。
- **排除过的假设**：
  - ❌ 「AC 掉电后自动上电（BIOS After Power Failure = Power On）」——若是这样，日志会呈「无 6006 正常停止 → 冷启动 0x0 + ID=41」；实际凌晨全是 `0x2` 休眠镜像恢复，且机器当时在 AC 上没掉电，近 30 天只有 11-17 一次真掉电且发生在白天插电正常使用时
  - ❌ 「网卡魔术包唤醒」——30 天唤醒源里没有网卡记录；`wake_armed` 虽含 `Realtek Gaming 2.5GbE` 与 `MediaTek Wi-Fi 6E MT7922`，但无线网卡 `WakeOnMagicPacket=Disabled`，有线网卡无对应唤醒事件
  - ❌ 「系统崩溃后自动重启」——`ID=41` 的 `BugcheckCode=0`，30 天内无 `1001/BugCheck`
  - ❌ 「电池/电源适配器故障」——`DESIGN CAPACITY = FULL CHARGE CAPACITY = 80080 mWh`、`BatteryCycleCount=0`，零损耗
- **问题归属**：环境或依赖（用户自建计划任务的默认行为）

## 最小修复

不删除任务、不改触发器时间、不动动作，只关掉「唤醒计算机」这一项：

```powershell
# 管理员 PowerShell（本机 ConsentPromptBehaviorAdmin=0，Start-Process -Verb RunAs 可静默提权）
$t = Get-ScheduledTask -TaskName 'AI-Index-Refresh'
$t.Settings.WakeToRun = $false
Set-ScheduledTask -TaskName 'AI-Index-Refresh' -Settings $t.Settings
```

- 改动前先导出备份：`Export-ScheduledTask -TaskName 'AI-Index-Refresh' | Out-File 备份.xml -Encoding utf8`（本机备份落在 `G:\AIrenwu\01_任务归档\2026-11-30_笔记本休眠自动开机排查\02_证据日志\AI-Index-Refresh_原始备份_20261130_081406.xml`）
- 不影响接口与数据；任务的 03:30 定时、动作、`StartWhenAvailable=true`（错过就在下次唤醒/开机补跑）全部保留

## 验证记录

- [x] 静态检查：`Get-ScheduledTask` 读回 `WakeToRun=False`、`StartWhenAvailable=True`、`NextRunTime=12/01/2026 03:30:00`、`LastTaskResult=0`
- [x] 唤醒通道：`powercfg /waketimers` → **「系统中不存在活动的唤醒计时器。」**（修复前有 1 条指向 `AI-Index-Refresh`）
- [x] 全系统扫描：`Where-Object { $_.Settings.WakeToRun -and $_.State -ne 'Disabled' }` → **空**（其余 6 个 `WakeToRun=true` 任务均为 `Disabled`）
- [ ] 隔夜实测：等 12-01 03:30 过后复查是否仍出现 `Kernel-Boot ID=27 boot type 0x2`（预计不会再自己醒）
- [x] 手动回归：`powercfg /lastwake` 唤醒源计数 0，符合预期

## 可复用规则

判定「笔记本自己开机」到底属于**断电自启**还是**计划任务唤醒**，按下面顺序查，不要凭感觉：

1. `powercfg /waketimers`（**必须管理员**）——第一条就直说唤醒源是哪个任务，这是最快的判定手段
2. `powercfg /lastwake`——唤醒源计数为 0 说明没登记，不能据此排除
3. `Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-Kernel-Boot'; Id=27}` 看 `BootType`：
   - `0x2` = 从**休眠镜像恢复**（machine was off but state preserved）→ 是被唤醒，不是掉电
   - `0x0` = **冷启动**（POST from scratch）→ 才是关机/掉电/崩溃后重新上电
4. 只有「`0x0` + `Kernel-Power ID=41`（BugcheckCode=0）+ `EventLog ID=6008` 上一次关闭是意外的」三者同时出现，才是真掉电
5. 查 `Get-ScheduledTask | Where-Object { $_.Settings.WakeToRun }`，注意**要看 `State`**——`WakeToRun=true` 但 `Disabled` 的任务不会唤醒

**例外**：若 `powercfg /a` 显示还有 S0 低电量待机（`PlatformAoAcOverride` 未置 0），`powercfg /waketimers` 可能为空却仍被唤醒，此时须改看 `Kernel-Power ID=506/507`。

## 适用范围与不适用范围

- 适用：Windows 10/11 笔记本与台式机，休眠/现代待机后被「自己开机」，且机器能正常进入真休眠（`powercfg /a` 只剩「休眠」）
- 不适用：完全不进休眠、`powercfg /a` 仍显示 S0 低电量待机的机器（先按 `踩坑-电源按钮反复变回睡眠且从不真休眠-S0现代待机未转休眠与组策略硬锁.md` 处理）；也覆盖不了 BIOS 里「AC 恢复后自动上电」这类固件行为——那个必须人进 BIOS 看，`powercfg` 与事件日志都只能看到「已经上电之后」的结果

## 剩余风险

1. **BIOS 无 OEM WMI 可读接口**：`root\HP\InstrumentedBIOS`、`root\dcim\sysman`、`root\Lenovo` 全部「无效命名空间」，机械革命蛟龙没有公开的 WMI BIOS 接口，`AC Power Loss / After Power Failure` 设置项无法程序化读取，只能人工进 BIOS 确认
2. **11-17 那次真正的意外掉电原因未知**：`BugcheckCode=0` 排除蓝屏；30 天仅 1 次，暂按插座/适配器接触不良观察
3. **「进休眠 3–15 秒就被唤醒」的抖动是普遍现象**（近 20 天 50+ 次），来源是 `ID=42` 与紧随其后的 `ID=107`，与本次修复无关，属另一条独立线索，尚未定位
4. 有线网卡 `Realtek Gaming 2.5GbE` 高级属性「关机 网络唤醒=开启」未动；目前无证据表明发生过魔术包唤醒，但若日后真断电后出现网络触发的上电，应优先关这一项

## 关联

- 相关记录：`03-通用\03-调试与验证\踩坑-电源按钮反复变回睡眠且从不真休眠-S0现代待机未转休眠与组策略硬锁.md`（本机真休眠改造与组策略硬锁，本次修复的前提）
- 相关记录：`03-通用\04-工程规范与安全\经验-笔记本凌晨计划任务因休眠与电池限制永不执行.md`（同一台机器的计划任务与休眠冲突问题，视角相反：那条讲「任务不执行」，本条讲「任务把机器叫醒」）
- 相关分类：`03-通用\03-调试与验证\README.md`
- 相关代码、命令或文档：`D:\AI-Tool-State\fullindex\refresh.py`（被唤醒后执行的全盘索引重建脚本，实测耗时 158–174 秒）
- 任务归档：`G:\AIrenwu\01_任务归档\2026-11-30_笔记本休眠自动开机排查\`（`02_证据日志\` 下有 `probe_*.log`、`probe2_*.log`、`sleepstudy.html`、`battery-report.html`、`timeline_11_25_to_now.txt`、`fix_*.log`、`verify_*.log` 与任务 XML 备份）
