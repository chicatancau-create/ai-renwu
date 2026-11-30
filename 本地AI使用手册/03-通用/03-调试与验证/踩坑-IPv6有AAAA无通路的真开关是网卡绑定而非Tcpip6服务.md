---
title: "踩坑-IPv6「有 AAAA 无通路」：真开关是网卡 ms_tcpip6 绑定，Tcpip6 服务 Stopped 是正常态"
date: 2026-11-28
domain: common
category: 03-通用/03-调试与验证
status: verified
severity: medium
stack: ["Windows 11", "IPv6", "PowerShell 5.1", "netsh", "MediaTek Wi-Fi 6E MT7922"]
tags: ["IPv6", "ms_tcpip6", "Tcpip6服务", "DisabledComponents", "有AAAA无通路", "RA", "240e"]
---

# 踩坑：IPv6「有 AAAA 无通路」——真开关是网卡绑定，不是 Tcpip6 服务

> `verified`：2026-11-28 在本机 WLAN 上完整复现、修复并实测连通（上行热点真实发放 240e: 前缀）。

## 一句话结论

本机 IPv6「能解析出 AAAA 但完全连不通」的**唯一真开关是网卡是否绑定 `ms_tcpip6` 组件**；`Tcpip6` 服务显示 `Stopped / Manual` 是**正常状态、不是故障**（IPv6 协议栈以内核驱动方式随网卡绑定加载，`Start-Service Tcpip6` 必然报「无法启动服务」）。`DisabledComponents=0x8` 存在也不影响——它只管部分 IPv6 能力，不禁用整体。

## 触发条件与影响

- 项目或功能：本机网络 / IPv6 通路
- 环境与版本：Windows 11；WLAN = MediaTek Wi-Fi 6E MT7922；上行热点 SSID「K90 Max 192」（手机热点，**确实发放 IPv6**）
- 触发条件：`Get-NetAdapterBinding -Name WLAN -ComponentID ms_tcpip6` 的 `Enabled` 为 `False`（历史上被某次「网络优化/加速球/测速工具一键优化」关掉）
- 影响范围：所有优先走 IPv6 的程序首连变慢或失败（浏览器 Happy Eyeballs 会回退但要多等一轮）、`ping -6` 直接报 `transmit failed. General failure`、`Test-NetConnection` 走 IPv6 全红

## 复现步骤

1. 前置条件：WLAN 已连接；`Disable-NetAdapterBinding -Name 'WLAN' -ComponentID ms_tcpip6`
2. 操作或命令：`Get-NetIPAddress -AddressFamily IPv6 -InterfaceAlias WLAN`、`ping -6 2400:3200::1`
3. 预期结果：有 GUA 地址、能 ping 通
4. 实际结果：只有 `fe80::` 链路本地地址，无 GUA、无 IPv6 默认路由；`ping -6` 报 `transmit failed. General failure`。但 `nslookup` 照样返回 AAAA，浏览器/curl 也照样解析到 AAAA ⇒ 表现为「有 AAAA 无通路」

## 证据

修复前：

```
Get-NetAdapterBinding -Name 'WLAN' -ComponentID ms_tcpip6   ->  Enabled = False
Get-Service Tcpip6                                          ->  Status = Stopped, StartType = Manual
HKLM\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters
    DisabledComponents = 0x8
Get-NetIPAddress -AddressFamily IPv6 -InterfaceAlias WLAN   ->  仅 fe80:: 链路本地
Get-NetRoute -AddressFamily IPv6                            ->  无 ::/0 默认路由
ping -6 2400:3200::1                                        ->  transmit failed. General failure
```

修复后（`Enable-NetAdapterBinding` + `Restart-NetAdapter`）：

```
GUA(RA)    : 240e:469:289:3aeb:81fc:edd8:c105:59cb/64
临时地址    : 240e:469:289:3aeb:d57d:319f:737c:fe6/128  (Random, Preferred)
默认路由    : WLAN -> fe80::a47a:7ff:fe16:bcb8   metric 16 / InterfaceMetric 30
IPv6 DNS   : 240e:469:289:3aeb::1a  (来源 = RouterAdvertisement)
NlMtu      : 1432
ping 2400:3200::1            -> 通 22ms
ping 2001:4860:4860::8888    -> 通 243ms
ping 240e:97c:2f:201e::2a    -> 通 36.5ms
curl -6 https://ipv6.baidu.com         -> HTTP 200 (0.18–0.20s)
curl -6 http://[2400:3200::1]/         -> HTTP 404（正常，该地址是 DNS 服务器，无 HTTP 服务）
curl -6 https://ipv6.taobao.com        -> 000（该站本身不通，非本机问题）
```

`Start-Service Tcpip6` 的真实报错（说明它本就不该被启动）：

```
Start-Service : 无法启动计算机 "." 上的服务 Tcpip6。
```

## 根因分析

- 已确认的根因：网卡缺少 `ms_tcpip6` 绑定 ⇒ 该接口上没有 IPv6 协议栈实例 ⇒ 无 RA 接收、无 GUA、无默认路由。DNS 侧不受影响（DNS 走 IPv4 也照样查 AAAA 记录），因此呈现「有 AAAA 无通路」的割裂现象。
- 排除过的假设：
  - 「`DisabledComponents=0x8` 禁用了 IPv6」→ 排除。改成 0 不是必需的；0x8 只屏蔽部分过渡技术（如 Teredo/ISATAP 相关位），不阻断原生 IPv6。
  - 「`Tcpip6` 服务 Stopped 是故障」→ 排除。该服务是内核驱动的呈现，`Start-Service` 必失败；判断依据只能是网卡绑定 + 是否有 GUA/默认路由。
  - 「上游热点不发放 IPv6」→ 排除。绑定一恢复立刻拿到 `240e:469:...` GUA，来源标记为 RouterAdvertisement。
- 问题归属：修改前已有（历史「一键优化」类工具所为，非本次引入）

## 最小修复

```powershell
# 1) 打开网卡 IPv6 绑定（需管理员）
Enable-NetAdapterBinding -Name 'WLAN' -ComponentID ms_tcpip6
# 2) 重启该网卡让协议栈重新做 RA/ DHCPv6
Restart-NetAdapter -Name 'WLAN'
# 3) 等 3–5 秒后复核
Get-NetIPAddress -AddressFamily IPv6 -InterfaceAlias WLAN
Get-NetRoute -AddressFamily IPv6 -DestinationPrefix '::/0'
```

不影响接口/数据/配置语义；`Restart-NetAdapter` 会短暂断网 2–3 秒。

**补充回滚动作（本次做过）**：排查中曾把 `Tcpip6` 服务启动类型改过，随后用提权 `sc.exe config Tcpip6 start= demand` 回滚为 Manual，避免每次开机在事件日志里留一条「服务启动失败」。这一步不是修复的一部分，只是清理排查痕迹。

## 验证记录

- [x] 格式化或静态检查：脚本 `[Parser]::ParseFile` 0 错误
- [x] 类型检查或编译：不适用（纯系统配置）
- [x] 单元、集成或端到端测试：`ping -6` 三个目标全通 + `curl -6` 拿 200
- [x] 构建：不适用
- [x] 启动或手动回归：`Restart-NetAdapter` 后重新获取 GUA/默认路由/DNS 全部齐备

## 可复用规则

1. **判 IPv6 死活用三件套**：`Get-NetIPAddress -AddressFamily IPv6`（有没有 GUA）+ `Get-NetRoute -AddressFamily IPv6 -DestinationPrefix '::/0'`（有没有默认路由）+ `curl -6` 实测。**不要看 `Tcpip6` 服务的 Status**，Stopped 是正常态。
2. **修 IPv6 只动网卡绑定**：`Enable-NetAdapterBinding -ComponentID ms_tcpip6` + `Restart-NetAdapter`。禁止用 `Start-Service Tcpip6` 绕（必失败，还会污染事件日志）。
3. **「有 AAAA 无通路」不等于 DNS 污染**：DNS 查 AAAA 与接口有无 IPv6 协议栈完全无关，别把方向带偏到 DNS 上。
4. **单个 IPv6 站点不通不能判本机故障**：必须先拿「运营商 DNS 服务器地址」或 `ipv6.baidu.com` 这类大站做基线；`ipv6.taobao.com` 在本机实测就是 000（站方问题）。
5. **`curl -6 http://[2400:3200::1]/` 返回 404 是正常的**——那是阿里 DNS 服务器地址，只跑 DNS 不跑 HTTP。

## 适用范围与不适用范围

- 适用：Windows 10/11 有线或无线网卡；上游（路由器/热点）确实发放 IPv6 的场景
- 不适用：上游 ISP/路由器根本不发 IPv6（此时绑定开了也只有 `fe80::`，需查上游）；公司网络中 IPv6 被策略禁用（应查组策略而非绑定）

## 剩余风险

- 未改动 `DisabledComponents=0x8`：某些依赖 Teredo/ISATAP 的旧应用可能仍不可用，但原生 IPv6 已通，属预期。
- 手机热点重新连接后 RA 前缀可能变化，属正常；若长时间拿不到 GUA，需排查热点侧 IPv6 开关。

## 关联

- 相关记录：[[踩坑-虚拟网卡空metric抢走默认路由致域名假超时]]、[[踩坑-杀软断网修复清零系统代理且StateListen过滤假报端口死]]
- 相关分类：`03-通用/03-调试与验证`
- 相关代码、命令或文档：`D:\AI-Tool-State\net-tools\net-check.ps1` 第 6 节「IPv6 通路」；本次体检脚本会一并检查绑定状态、GUA、默认路由、DNS 与 `curl -6`
