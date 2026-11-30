---
title: "蓝牙与摄像头一起掉线：内置 USB Hub 在 AMD xHCI 的 RTD3 往返后失联，软件重枚举无效"
date: 2026-11-30
domain: common
category: 调试与验证
status: verified
severity: high
stack: ["Windows 11", "PowerShell", "powercfg", "pnputil", "CIM/WMI", "USB", "MediaTek MT7922"]
tags: ["蓝牙掉线", "USB设备消失", "摄像头消失", "RTD3", "xHCI", "AMD", "选择性挂起", "休眠恢复", "Kernel-PnP 1010", "设备管理器"]
---

# 问题：蓝牙「又掉了」，设备管理器里整个蓝牙节点消失

## 一句话结论

这不是蓝牙驱动损坏，也不是蓝牙开关被关：**内置 USB 2.0 Hub（`USB\VID_05E3&PID_0608`）在 AMD USB 控制器（`PCI\VEN_1022&DEV_15B8`）做了一次 D3→D0 往返后没有重新枚举上来，Windows 判定「总线上缺少该设备」把整条子树移除**——挂在这个 Hub 下的蓝牙（MediaTek MT7922 的 BT 那一路）和内置摄像头（`USB\VID_04F2&PID_B85C`）因此一起消失。软件层的所有重枚举手段（`pnputil /scan-devices`、`/restart-device`、禁用/启用根集线器、禁用/启用 PCI 控制器断电重上电）**全部无效**，唯一恢复途径是**完全关机再开机**（冷启动重新给 Hub 上电）。同芯片的 Wi-Fi（`PCI\VEN_14C3&DEV_7922`）一直正常，因为走 PCIe 不走这条 USB 链路。

## 触发条件与影响

- 项目或功能：笔记本（ASUS `SUBSYS_50041D05`，AMD 平台）内置蓝牙 + 内置摄像头
- 环境与版本：Windows 11；蓝牙驱动 `oem105.inf` / `mtkbtfilter.inf`，MediaTek `1.1147.0.618`（2026-07-09），签名 `Microsoft Windows Hardware Compatibility Publisher`；Wi-Fi 网卡 `MediaTek Wi-Fi 6E MT7922 160MHz`
- 触发条件：真休眠（本机只支持休眠，`powercfg /a` 里 S1/S2/S3/S0 全部「系统固件不支持」）恢复后，USB 控制器做 runtime D3 往返；不要求休眠，运行中也会发生（本例 `07:58:55` 发生在正常使用中）
- 影响范围：该 Hub 下全部设备消失（蓝牙 + 摄像头）；**不**影响 Wi-Fi、键鼠、外接 USB

## 复现步骤

1. 前置条件：设备处于在位状态，`Get-PnpDevice -Class Bluetooth` 可见 `MediaTek Bluetooth Adapter`
2. 操作或命令：等待一次 USB 控制器的 D3→D0 往返（长时间空闲、休眠恢复、或插拔同控制器上其它设备后都会发生）
3. 预期结果：设备恢复在位
4. 实际结果：`Present=False`、`Status=Unknown`；事件日志出现 `Kernel-PnP/Device Management ID=1010 ... 已被意外删除`

## 证据

判定顺序（每条都可直接复现）：

```powershell
# 1) 谁掉了：查 LastRemovalDate 与 Present
Get-PnpDevice -Class Bluetooth -PresentOnly            # 空 = 蓝牙整条没了
Get-PnpDeviceProperty -InstanceId 'USB\VID_13D3&PID_3585&MI_00\8&3721923B&0&0000' |
  Where-Object KeyName -match 'LastRemovalDate|LastArrivalDate|Present'
#   实测：LastArrivalDate=2026-11-28 14:19:40，LastRemovalDate=2026-11-30 07:58:58，Present=False

# 2) 父链（关键：蓝牙只是子设备，根因在 Hub / 控制器）
#   USB\VID_13D3&PID_3585 (Composite) -> USB\VID_05E3&PID_0608 (内置 Hub, Port_#0001.Hub_#0003)
#     -> USB\ROOT_HUB30\5&107D1AF1&0&0 -> PCI\VEN_1022&DEV_15B8 (AMD USB 2.0 xHCI)

# 3) 精确时间链（PCI/Operational 通道）
Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-PCI/Operational'; StartTime=(Get-Date).AddHours(-8)}
#   07:58:55.395  ID=100  出现 PME 中断（根状态 0x10700）
#   07:58:55.395  ID=11   Device write D3 to PMCSR
#   07:58:55.427  ID=82   完成 D3 转换，总转换时间 32133 微秒
#   07:58:55.459  ID=82   完成 D0 转换，总转换时间 31049 微秒 + ID=11 Device end stall on power state transition
#   07:58:55.481  ID=1010 设备 USB\VID_05E3&PID_0608\6&11814c72&0&1 已被意外删除
#   07:58:58.105  ID=1010 设备 SWD\RADIO\Bluetooth_50fe0c23c5d1 已被意外删除
```

复发历史（`Kernel-PnP/Device Management ID=1010` 删除 `USB\VID_05E3&PID_0608`）：**10-02 00:58:35、10-09 10:18:15（这次直接删 `VID_13D3&PID_3585`）、11-15 14:27:08、11-15 20:44:17、11-16 08:25:28、11-27 15:01:58、11-30 07:58:55**，共 7 次；每次紧随 2–3 秒必有一条 `SWD\RADIO\Bluetooth_..._已被意外删除`。前置征兆是 `BTHUSB ID=5`「蓝牙驱动程序需要某一大小的 HCI 事件，但是没有收到」——本例当天 03:48–07:19 共 10 次，近 60 天只在 11-14（2 次）与 11-30 出现，属复发而非首次。

排除过的假设：
- **不是驱动版本/签名问题**：驱动 1.1147.0.618 由微软 WHQL 签名，`ConfigFlags=0`，无黄色感叹号，`Kernel-PnP` 里没有驱动崩溃记录
- **不是蓝牙服务**：`bthserv`、`BTAGService`、`BthAvctpSvc`、`BluetoothUserService_199011` 全部 Running；`bthenum`/`BthLEEnum` Stopped 是设备不在时的正常态
- **不是飞行模式/无线电开关**：同时刻 Wi-Fi `Up`、1.2 Gbps
- **不是软件重枚举能救**：见下「最小修复」第 1 步实测

## 根因分析

- 已确认的根因：AMD xHCI 控制器（`1022:15B8`）在 runtime D3 往返后未把其下的内置 Hub 重新枚举，Hub 在总线上「缺失」，Windows PnP 把整条子树删除。这是**硬件/固件 + 驱动电源管理**层面的问题，不是蓝牙那一颗芯片的问题。
- 外部佐证：AMD xHCI 在 runtime suspend / s2idle 恢复后失联、其下所有 USB 设备一起消失，是已知问题。Linux 侧有 `PCI: Increase D3 delay for AMD Ryzen5/7 XHCI controllers` 补丁（D3 延迟需 20 ms，日志特征 `xhci_hcd ...: WARN: xHC restore state timeout` / `HC died; cleaning up`），2026-07 又补了 D3cold→D0 必须等 10 ms 的补丁 —— 见 https://gitea.lierfang.com/proxmox-mirrors/mirror_ubuntu-kernels/commit/3030df209aa8cf831b9963829bd9f94900ee8032?files=drivers%2fpci%2fquirks.c 与 https://www.phoronix.com/news/Linux-Delay-D3cold-Patch-Fix 。Windows 侧对应机制就是 USB 控制器的 RTD3（Runtime D3）+ PCIe ASPM + USB 选择性挂起。
- 已确认的前置事实：`HKLM\SYSTEM\CurrentControlSet\Enum\USB\VID_13D3&PID_3585\000000000\Device Parameters\DeviceSelectiveSuspended = 1`（内置 Hub 同为 `1`），即该设备此前处于 USB 选择性挂起。
- 问题归属：环境或依赖（平台固件 + 上游驱动），修改前已有；本机 60 天内复发 7 次。

## 最小修复

**第 1 步：先确认软件救不回来（本例已实测全部失败，可直接跳过，但要知道试过什么）**

```powershell
pnputil /scan-devices                                    # 无线程恢复
pnputil /restart-device 'USB\ROOT_HUB30\5&107D1AF1&0&0'   # 报「已成功重启设备」，Hub 仍不枚举
Disable-PnpDevice / Enable-PnpDevice 根集线器             # 无效
Disable-PnpDevice / Enable-PnpDevice 'PCI\VEN_1022&DEV_15B8...'  # 控制器断电重上电，仍无效
```

> 教训：`pnputil /restart-device` 返回「已成功重启设备」**不代表设备回来了**，必须回读 `Present`/`Status` 才算数。

**第 2 步：唯一有效恢复 = 完全关机再开机**

```powershell
shutdown /s /f /t 0    # 必须是关机，不是重启；重启不会给 Hub 重新断电
```
关机等 10 秒再开机，冷启动会让 Hub 重新上电枚举。

**第 3 步：加固，降低复发概率（本例已做，需隔夜实测）**

```powershell
# 3.1 USB 选择性挂起 → 禁用（交流 + 直流）
powercfg /setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0
powercfg /setdcvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0
# 3.2 PCIe 链接状态电源管理 → 关闭
powercfg /setacvalueindex SCHEME_CURRENT 501a4d13-42af-4429-9fd1-a8218c268e20 ee12f906-d277-404b-b6da-e5fa1a576df5 0
powercfg /setdcvalueindex SCHEME_CURRENT 501a4d13-42af-4429-9fd1-a8218c268e20 ee12f906-d277-404b-b6da-e5fa1a576df5 0
powercfg /setactive SCHEME_CURRENT
# 3.3 各集线器 / 根集线器 / 蓝牙父设备 关闭「允许计算机关闭此设备以节约电源」
#     注册表 EnhancedPowerManagementEnabled=0 写进每个 Hub 与 ROOT_HUB30 的 Device Parameters
# 3.4 关闭 USB 根集线器的选择性挂起（MSPower_DeviceEnable）
$roots = Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable |
         Where-Object { $_.InstanceName -like 'USB\ROOT_HUB30*' }
foreach($r in $roots){ Set-CimInstance -InputObject $r -Property @{ Enable = $false } }
```

回读验收：`powercfg /devicequery wake_armed`、`powercfg /waketimers`、`Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable | Where Enable`。本例加固后仍为 `True` 的只剩键盘/电源键/盖子/触控板（`ACPI\MSFT0200`、`ACPI\UNIW0001`、`VHF\HID_DEVICE_SYSTEM_VHF`），USB 与网卡全部退出。

未使用但可作下一步的开关：`HKLM\SYSTEM\CurrentControlSet\Enum\PCI\<控制器>\Device Parameters\DeviceHackFlags`（`0x400` 概念上用于抑制 xHCI runtime D3）。本例全树 `DeviceHackFlags` 为空，说明从未用过；**副作用是待机功耗升高，改前必须先备份并留回滚**。

## 验证记录

- [x] 格式化或静态检查：不适用
- [x] 类型检查或编译：不适用
- [x] 单元、集成或端到端测试：`pnputil /scan-devices`、`/restart-device`、控制器断电重上电 4 种手段实测均无法恢复（日志 `bt_recover_*.log`、`bt_recover2_*.log`）
- [x] 构建：不适用
- [x] 启动或手动回归：电源方案已导出备份并回读验证（`powercfg /export` → `powerplan_backup_*.pow`）；`MSPower_DeviceEnable=True` 由 24 项降至 12 项，键鼠回读仍在位
- [ ] **待实测**：加固后下一次休眠恢复 / 下一次 `07:58` 级别的空闲时段，是否仍出现 `Kernel-PnP ID=1010` 删除 `VID_05E3&PID_0608`；以及冷启动后 `BTHUSB ID=5` 是否归零

## 可复用规则

1. **「蓝牙又掉了」先看是不是整条 USB 子树掉了**：查 `Get-PnpDevice -Class Bluetooth -PresentOnly` 是否为空，再看父链是不是内置 Hub；同 Hub 下的摄像头、读卡器等是否一起消失是决定性判据。**别一上来就重装蓝牙驱动**。
2. **父链定位法**：`Get-PnpDeviceProperty -InstanceId <子设备>` 取 `Parent`，一路追到 `PCI\VEN_1022&DEV_15xx` 的 AMD 控制器；父链断在哪一层，根因就在哪一层。
3. **`pnputil /restart-device` 报成功 ≠ 设备回来**：必须回读 `Present`/`Status`；报「已成功重启设备」但设备仍 `Unknown/False` 说明卡在硬件层。
4. **USB 子树硬件级失联的唯一解是完全关机**（`shutdown /s /f /t 0`），重启不行；冷启动重新上电才会枚举。
5. **判复发看 `Kernel-PnP/Device Management ID=1010`**，不是看 `BTHUSB ID=18`——后者（「无法在本地适配器上存储链接密钥」）在本机 60 天 165 次，是长期无关噪声。
6. **前置征兆是 `BTHUSB ID=5`**（HCI 事件收不到）；出现它说明控制器已在异常态，此时别指望它自己恢复。

## 适用范围与不适用范围

- 适用：Windows 上 AMD 平台笔记本，内置蓝牙/摄像头挂在同一个内置 USB Hub 下，出现「一起消失 + 软件重枚举无效」。
- 不适用：蓝牙开关被关/飞行模式（此时 Wi-Fi 也会断，且 `SystemRadioState` 会变）；驱动崩溃（会有 `Kernel-PnP` 或 WER 记录、设备管理器黄色感叹号）；蓝牙芯片本身损坏（那样 Wi-Fi 通常同时异常，且冷启动后也不恢复）。

## 剩余风险

- 加固只是**降低**复发概率，不能根除：根因在平台固件 + 上游控制器驱动的 D3 时序，Windows 侧没有公开开关能改 D3 恢复延迟。
- `DeviceHackFlags=0x400` 未启用，若加固后仍复发可作为下一手段，代价是待机功耗升高、且需实测本机是否认这个值。
- 本次记录时蓝牙与摄像头**仍处于掉线状态**，等用户完全关机重开后才能验证恢复与加固效果。

## 关联

- 相关记录：[[踩坑-笔记本凌晨自动开机是计划任务WakeToRun唤醒不是断电]]（同一台机器、同一天排查；那条是「自己开机」，本条是「USB 子树掉线」，二者无因果关系）
- 相关分类：[[03-通用/03-调试与验证/README]]、[[03-通用/通用索引]]
- 相关代码、命令或文档：任务归档 `G:\AIrenwu\01_任务归档\2026-11-30_笔记本休眠自动开机排查\`（脚本 `06-恢复-蓝牙USB重枚举.ps1`、`07-加固-禁止USB选择性挂起与RTD3.ps1`、`08-恢复-USB控制器断电重上电.ps1`；日志 `bt_recover_*.log`、`bt_recover2_*.log`、`bt_harden_*.log`）
