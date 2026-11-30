---
title: "Windows 防火墙长期全关后安全开启：三 profile 入站 Block + 远程工具程序级放行 + 丢包日志"
date: 2026-11-26
domain: common
category: "调试与验证"
status: verified
severity: high
stack: [Windows 11, Windows Defender Firewall, netsh advfirewall, PowerShell, NetSecurity 模块, FlClash, UU远程 GameViewer, Radmin VPN]
tags: [防火墙, firewall, 入站放行, 远程桌面, UU远程, RadminVPN, 丢包日志, 静默提权, 网络类别]
---

# 问题：防火墙三 profile 长期全关，要开启又怕断远程/断网

> `verified`：2026-11-26 21:52–21:57 本机实测完成，开启后全链路（直连/代理/回环/远程工具）回归通过。

## 一句话结论

本机 Domain/Private/Public 三个防火墙配置文件长期 `Enabled=False`、`DefaultInboundAction=NotConfigured`（等于全裸）；开启的正确姿势不是「一把 `state on`」而是 **`state on` + `firewallpolicy blockinbound,allowoutbound` + 按程序/接口补齐必要入站放行 + 开 blocked 丢包日志**，否则远程控制类工具（UU远程 / Radmin VPN）会直接连不进来。

## 触发条件与影响

- 项目或功能：本机网络安全基线（用户 2026-11-26 要求「把防火箱打开，不要到时候出问题」）
- 环境与版本：Windows 11；WLAN 网络类别 = Public（手机热点 K90 Max 191）；Radmin VPN 虚拟网卡 26.197.174.157/8 类别原为 Public
- 触发条件：直接 `netsh advfirewall set allprofiles state on`
- 影响范围：所有依赖**入站**的服务（远程桌面 3389、远程控制软件、局域网共享、局域网传文件）全部被默认 Block 挡住；出站与回环（127.0.0.1）不受影响

## 复现步骤

1. 前置条件：三 profile `Enabled=False`
2. 操作：`netsh advfirewall set allprofiles state on`
3. 预期结果：网络仍通、远程工具仍可用
4. 实际结果：直连/代理/回环全通，但**远程控制类软件（走虚拟网卡或需要入站打洞的）连不进来**——必须先补放行

## 证据

- 开启前：`Domain=False, Private=False, Public=False`，`DefaultInboundAction=NotConfigured`；mpssvc/BFE 本就在 Running/Automatic（服务活着、只是策略没开）
- 开启后：三 profile `Enabled=True In=Block Out=Allow`，`LogBlocked=True LogAllowed=False`
- 备份产物（可回滚）：`G:\AIrenwu\01_任务归档\2026-11-26_梯子关闭断网检测\02_证据日志\` 下 `firewall-backup-20261126.wfw`(229376B)、`firewall-registry-backup-20261126.reg`、`firewall-rules-before-20261126.csv`(43833B)
- 回归：`direct baidu 200 0.10s`、`proxy google204 204 0.72s`、回环 49714/8787/7890 全 True、`ProxyEnable=1`、守卫心跳正常
- 拦截有效性：本机非回环监听端口从 LAN IP 连全部 `False`

## 根因分析

- 已确认的根因：Windows 防火墙从未配置过（不是「被关掉」，是 `NotConfigured` 初始态），而网络类别是 Public ⇒ 一旦 `state on` 立即生效最严策略
- 排除过的假设：①「火绒接管了防火墙所以不用开」——**错**：火绒只在 `SecurityCenter2 AntiVirusProduct` 登记（productState 270336），`FirewallProduct` 只登记 Windows Defender，火绒不做系统防火墙接管，`HipsDaemon` 是驱动层网络防护，与 Windows 防火墙可共存；②「mpssvc 没跑所以开不了」——错，服务一直在跑
- 问题归属：环境（本机从未配置）

## 最小修复

```powershell
# 1) 开三 profile + 显式默认动作
netsh advfirewall set allprofiles state on
netsh advfirewall set allprofiles firewallpolicy blockinbound,allowoutbound
# 2) 开 blocked 丢包日志（参数名是 droppedconnections，不是 blocked！）
netsh advfirewall set allprofiles logging droppedconnections enable
netsh advfirewall set allprofiles logging allowedconnections disable
```

再按需补放行（**按程序 / 按接口，别开全端口**）：

```powershell
# UU远程 GameViewer（实测是出站+打洞模式，本地随机端口连 60.188.233.97:443，程序级放行是冗余保险）
New-NetFirewallRule -DisplayName 'AI-Fix-GameViewer-1-TCP-In' -Direction Inbound -Action Allow `
  -Program 'D:\UU远程\GameViewer\bin\GameViewer.exe' -Protocol TCP -Profile Any
# 远程桌面 3389（fDenyTSConnections=0 时应放行，否则开了就断）
New-NetFirewallRule -DisplayName 'AI-Fix-RDP-TCP-In' -Direction Inbound -Action Allow -Protocol TCP -LocalPort 3389 -Profile Any
# Radmin VPN：虚拟网卡类别改 Private + 接口级放行（只放开这块虚拟网卡）
Set-NetConnectionProfile -InterfaceAlias 'Radmin VPN' -NetworkCategory Private
New-NetFirewallRule -DisplayName 'AI-Fix-RadminVPN-Interface-In' -Direction Inbound -Action Allow -InterfaceAlias 'Radmin VPN' -Profile Any
```

关键点：
- **`netsh ... logging blocked enable` 是错的**，正确参数是 `droppedconnections` / `allowedconnections`，写错会回一屏中文语法帮助且 `exit=1`，但脚本若不查 exit code 会误以为成功（本轮就踩了）
- 程序级放行用 `-Program`，接口级用 `-InterfaceAlias`，两者都不要写成「全端口 Any」除非确有需要
- `Set-NetConnectionProfile` 改类别会让网络位置感知短暂重算，改完必须重测链路

## 验证记录

- [x] 静态检查：三 profile `Enabled=True In=Block Out=Allow`、`LogBlocked=True`
- [x] 单元/集成：直连 200、代理 generate_204 204、回环三点全通
- [x] 端到端：`AI-Fix-*` 九条规则 `Enabled=True`；LAN IP 连本机非回环端口全部 False（防火墙确实在拦）
- [x] 手动回归：守卫心跳 <180s、`ProxyEnable=1`、LAN 7890 不可连（allow-lan 锁死）

## 可复用规则

1. 见 `Enabled=False` + `DefaultInboundAction=NotConfigured` ⇒ 这是「从没配过」，开启前先 `netsh advfirewall export` 备份 `.wfw`（`import` 即可整体回滚）。
2. 开启前先列**入站依赖清单**：远程桌面、远程控制软件、局域网共享、VPN 虚拟网卡、开发调试端口。逐项决定放行还是接受被拦。
3. 杀软是否接管防火墙，看 `SecurityCenter2` 里有没有 `FirewallProduct` 登记，**不能凭「装了杀软」推断**；杀软进程在跑 ≠ 它在管防火墙。
4. 丢包日志参数是 `droppedconnections`；nether `blocked` 之类的近义词，写错只回语法帮助，务必校验 `$LASTEXITCODE`。
5. 虚拟局域网/远程控制类软件优先「改网络类别为 Private + 接口级放行」，比给它开全端口更精准。

## 适用范围与不适用范围

- 适用：Windows 8/10/11 本机防火墙从裸奔转为启用；需要保留远程控制能力的场景
- 不适用：组策略强制管理防火墙的企业域环境（要先看 `HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall`）

## 剩余风险

- WLAN（手机热点）保持 Public + 入站 Block ⇒ **手机/同网段设备无法再访问本机**（局域网传文件、手机投屏类功能会失效）。这是安全换来的预期副作用，需要时再单独放行，不要整体降级成 Private。
- 火绒「断网修复」历史上会清零 `ProxyEnable`；现由常驻守卫条件补开兜底（见 [[修复-FlClash关闭后悬空系统代理的常驻守卫与自动运行]]）。
- 丢包日志默认上限 32767KB 后自动覆盖，长期开启不影响磁盘。

## 关联

- 相关记录：[[修复-FlClash关闭后悬空系统代理的常驻守卫与自动运行]]、[[踩坑-杀软断网修复清零系统代理且StateListen过滤假报端口死]]、[[踩坑-FlClash升级0.9.5删helper服务与allow-lan覆写键未生效]]
- 相关分类：03-通用/03-调试与验证
- 相关代码、命令或文档：`G:\AIrenwu\01_任务归档\2026-11-26_梯子关闭断网检测\03_工具脚本\firewall_enable_worker.ps1`、`firewall_logging_worker.ps1`、`radmin_vpn_allow_worker.ps1`
