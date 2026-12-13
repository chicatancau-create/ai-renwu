---
title: "工具-网络一键修复v2与安全关闭VPN：FlClash时代的两个可执行脚本"
date: 2026-11-28
domain: common
category: 03-通用/03-调试与验证
status: verified
severity: medium
stack: ["Windows 11", "PowerShell 5.1", "FlClash", "curl.exe", "WinINET"]
tags: ["网络一键修复", "安全关闭VPN", "系统代理", "端口判活", "脚本", "FlClash", "工具资产"]
---

# 工具：网络一键修复 v2 + 安全关闭 VPN（FlClash/7890 时代重写）

> `verified`：两个脚本均已实跑通过，覆盖「正常运行」「端口死」「关闭」「反向恢复」四种路径。

## 一句话结论

旧的「网络一键修复」写死了 Clash Verge 时代的 `7897` 端口、`clash_verge_service` 服务和 `D:\Clash Verge\clash-verge.exe`，本机已换成 FlClash/`7890`，旧脚本**必然全链路失效**。已重写为 v2（动态读端口、真 TCP 判活、拉起 FlClash、补写开关并刷新、curl 双路自证），并新增 `安全关闭VPN.ps1` 从顺序上根治「一关 VPN 就断网」。

## 触发条件与影响

- 项目或功能：本机日常网络自救 / 关闭代理软件时的安全顺序
- 环境与版本：Windows 11；FlClash（Clash Meta 内核）`D:\FlClash\FlClash.exe`；mixed-port `7890`；TUN 关闭、纯系统代理模式；PowerShell 5.1
- 触发条件：浏览器/Electron 系程序全部打不开网页；或用户想关掉 FlClash 又不想断网
- 影响范围：整机凡走 WinINET 系统代理的程序；不影响 `--noproxy` 直连的工具

## 复现步骤

1. 前置条件：`ProxyEnable=1`、`ProxyServer=127.0.0.1:7890`、FlClash 已退出
2. 操作或命令：运行旧版 `网络一键修复.ps1`（2026-11-03 版）
3. 预期结果：检测到端口死并修复
4. 实际结果：它查的是 `7897`，永远查不到 → 直接走到「拉起 Clash Verge 服务」分支 → 服务与 exe 都早已不存在 → 只把 `ProxyEnable` 写成 1 → **把本来只是"关掉代理"的状态进一步变成"全机断网"**

## 证据

旧版 v1（`网络一键修复.ps1.bak-20261128`，3121 字节）关键行即为过时判据：

```powershell
$port = Get-NetTCPConnection -LocalPort 7897 -ErrorAction SilentlyContinue | Select-Object -First 1
& sc.exe query clash_verge_service
$exe = 'D:\Clash Verge\clash-verge.exe'
```

本机实测该端口/服务/路径三者均已不存在（`Test-Path 'D:\Clash Verge\clash-verge.exe'` = False；`Get-NetTCPConnection -LocalPort 7897` 空；`clash_verge_service` 无）。

v2 实跑输出（2026-11-28 08:24，节选）：

```
1) 系统代理开关 ProxyEnable = 1
2) 系统代理地址 ProxyServer   = 127.0.0.1:7890
3) PAC AutoConfigURL          = (无)
4) FlClash 主程序 = 在运行 (PID 9524) ；内核 FlClashCore = 在运行 (PID 46144)
5) 端口 127.0.0.1:7890 真实 TCP 连通 = 通（占用者 FlClashCore (PID 46144)）
7) 开关与地址本来就正确，未改动
8) 经代理 http://127.0.0.1:7890 访问 google/generate_204 -> HTTP 204
9) 经代理 http://127.0.0.1:7890 访问 github               -> HTTP 200
10) 强制直连访问 baidu                            -> HTTP 200
结论：代理链路已恢复。
```

`安全关闭VPN.ps1` 实跑输出（2026-11-28 08:25）：

```
步骤 1：ProxyEnable 已置 0
步骤 2：没有 PAC，跳过
已刷新 WinINET 配置（InternetSetOption + 广播）
步骤 3：已强制结束 FlClash (PID 9524)
步骤 3：已强制结束 FlClashCore (PID 46144)
步骤 3：FlClash 相关进程已全部退出
步骤 4：强制直连 baidu -> HTTP 200
步骤 4：强制直连 qq    -> HTTP 501      # 该站对 curl UA 的正常响应，链路是通的
最终：ProxyEnable = 0 ；PAC = (无)
结论：已安全关闭，国内直连正常。
```

关闭后立刻用「读系统代理」的方式验证（这才是浏览器的真实行为）：`baidu / qq / zhihu / bilibili` 四个站全部 `HTTP 200`，此时 FlClash 进程数 = 0。

反向 `-Restore` 实跑：`ProxyEnable = 1（已刷新）` → 经代理 `google/generate_204 -> HTTP 204` → 结论「系统代理已恢复可用」。

对照实验（主动复现故障）：FlClash 全停但把 `ProxyEnable` 写回 1 → 读系统代理的请求三条全部 `由于目标计算机积极拒绝，无法连接。`，而同刻 `--noproxy '*'` 的 baidu 返回 200。**这证明故障点在开关悬空，不在链路。**

## 根因分析

- 已确认的根因：脚本硬编码了已卸载产品的端口/服务/路径（Clash Verge → FlClash 迁移后未同步）；且**把「写回 ProxyEnable=1」当成无条件修复动作**，在端口未确认存活时执行会主动制造断网。
- 排除过的假设：网络本身故障、DNS 污染、防火墙拦截、Radmin VPN 抢默认路由（`Find-NetRoute` 实测 8.8.8.8/1.1.1.1/223.5.5.5 出口均为 WLAN/172.24.207.18；三个防火墙配置文件全开、启用中的出站 Block 规则数 = 0）。
- 问题归属：环境或依赖变更后遗留的过期脚本

## 最小修复

交付两个脚本（均在 `【已打包】H:\_归档\AIrenwu-备份\历史任务归档\2026-11-03_后台进程盘点\03_工具脚本\`（解压 H:\_归档\AIrenwu-备份\历史任务归档\2026-11_任务归档.zip 取回））：

**1) `网络一键修复.ps1` v2**（旧版留存为 `网络一键修复.ps1.bak-20261128`）
- 端口**动态**从 `ProxyServer` 解析（兼容 `host:port` 与 `http=host:port;https=host:port`），解析失败才回落 7890
- 判活改真实 TCP 连接（`TcpClient.BeginConnect` + 1.2 秒超时）
- 端口死 → 先看 FlClash 在不在，不在才 `Start-Process`，然后轮询 40 秒等内核
- **只有端口确认通了才允许写 `ProxyEnable=1`**（这是与 v1 最关键的分歧），顺带补写空的 `ProxyServer`
- 刷新用 `InternetSetOptionW(39)` + `(37)` + `WM_SETTINGCHANGE` 广播
- 收尾 curl 三路自证并给出四种结论分支（代理已恢复 / 代理不通但直连正常 / 都不通 / 状态异常）

**2) `安全关闭VPN.ps1`**（新建）
- 正向：`ProxyEnable=0` → 清 PAC → 刷新 → 再停进程（先 `CloseMainWindow` 给 3 秒，不行才 `Stop-Process -Force`）→ 直连自证 → 复核最终状态。**若第 1 步开关没关成功就立即中止，绝不在开关仍为 1 时去停进程**
- `-DryRun`：只打印将要做的事，零改动
- `-Restore`：反向开代理，但**先确认内核端口活着**，端口不通直接 `exit 2` 拒绝执行（避免又一次制造断网）

两份脚本都写成 **UTF-8 with BOM**，日志分别落 `02_证据日志\网络一键修复.txt` 与 `02_证据日志\安全关闭VPN.txt`。

## 验证记录

- [x] 格式化或静态检查：两个脚本 `[Parser]::ParseFile` 语法 0 错误；BOM 前 3 字节实测 `239 187 191`
- [x] 类型检查或编译：不适用
- [x] 单元、集成或端到端测试：`proxy_guard.py --test` 12/12 通过（既有守卫未被打破）
- [x] 构建：不适用
- [x] 启动或手动回归：v2 一键修复实跑 11 行全绿；`安全关闭VPN.ps1` 的 `-DryRun`、正向、`-Restore` 三模式全部实跑；关闭后四站全 200；故意悬空时三条全 ECONNREFUSED 且 `--noproxy` 对照 200

## 可复用规则

1. **判端口死活只用真实 TCP 连接，绝不用 `Get-NetTCPConnection | Where State -eq 'Listen'`**。本机实测该端口同时存在 `State=(空) OwningProcess=0` 的伪行与真行（`127.0.0.1 7890 (空) 0` + `127.0.0.1 7890 (空) 46144`），按 `State` 过滤必然假报端口死。这是既有铁律 `踩坑-杀软断网修复清零系统代理且StateListen过滤假报端口死` 的独立复现。
2. **取端口占用者同样不能按 State 过滤**：遍历该端口全部连接、跳过 `OwningProcess <= 4`、取第一个能 `Get-Process` 解析出真实进程的。否则结果会是 `Idle (PID 0)`。
3. **任何"一键修复"脚本，在端口未确认存活前都不许把 `ProxyEnable` 写成 1**。宁可什么都不做，也不要制造断网。
4. **修 API 迁移类脚本，先 `Test-Path` 它写死的每个路径、`Get-Service` 它写死的每个服务名**。三者全失效就要整体重写，而不是改个端口号继续用。
5. **`$args` 和 `$pid` 是 PowerShell 自动变量，不能当普通变量名**。本次两个坑都踩到了：`$args` 被赋值后 `& curl.exe @args` 行为异常（改用 `$curlArgs`）；`$pid` 若用于接收 `OwningProcess` 会覆盖自动变量（改用 `$pid0`）。
6. **改完代理配置必须主动刷新**：`InternetSetOptionW([IntPtr]::Zero, 39, ...)`（SETTINGS_CHANGED）+ `(37)`（REFRESH）+ `WM_SETTINGCHANGE` 广播，三连才稳。只写注册表的话，已在运行的程序仍读旧值。
7. **验证"代理是否真在生效"用 A/B，不要读注册表二进制**：同一 URL「读系统代理」vs「`--noproxy '*'`」，两者结果不同才说明代理真的在起作用。`DefaultConnectionSettings` 里的 `flags=0x3` 是陈旧字段，实测与真实状态不符。
8. **危险脚本必须有 `-DryRun` 和"失败即中止"的前置校验**，并且反向操作要自带安全检查（`-Restore` 先验端口）。

## 适用范围与不适用范围

- 适用：Windows 10/11 + PowerShell 5.1/7；TUN 关闭、靠系统代理（WinINET）接管的代理客户端；curl.exe 可用（Win10 1803 起自带）
- 不适用：开启 TUN/虚拟网卡模式的代理（路由层接管，退出后要查路由表与虚拟网卡，不是 `ProxyEnable`）；只认 `HTTP_PROXY` 环境变量的程序；本机若又换了代理软件/端口，需重新改常量

## 剩余风险

- 临时端口耗尽：`System` 日志 `Tcpip` Id=4231 于 2026-11-25 15:56、11-26 19:19、11-27 09:56 共报 3 次。动态端口范围 49152–65535（16384 个）；实测此刻 575 条 TCP 连接、临时端口在用 505 条（TimeWait 145 / Established 106 / FinWait1 38），FlClashCore 独占 106、Qoder 30、chrome 28。尚未耗尽，但属复发隐患，疑有客户端连接泄漏
- IPv6「有 AAAA 无通路」：WLAN 未绑定 `ms_tcpip6`，`DisabledComponents=8`，但 DNS 仍回 AAAA，`ping -6` 报 `transmit failed. General failure`，可能带来少量首连延迟
- 僵尸计划任务「Clash Verge (Admin)」仍 Ready，指向不存在的 `D:\Clash Verge\clash-verge.exe`
- Lantern 双重自启（启动文件夹 `lantern.lnk` + `HKCU\...\Run` 的 `Lantern`），与 FlClash 同时运行会互相抢系统代理
- Cloudflare WARP 服务常驻（Running/Automatic），`warp-cli status` 为 Disconnected / Manual Disconnection

## 关联

- 相关记录：[[修复-FlClash关闭后悬空系统代理的常驻守卫与自动运行]]（守卫本体）、[[规则-代理软件关闭前必须先关系统代理]]（顺序铁律）、[[踩坑-FlClash强杀后停未运行不自动起核心且系统代理悬空致全机断网]]、[[踩坑-杀软断网修复清零系统代理且StateListen过滤假报端口死]]（端口判活铁律）
- 相关分类：`03-通用\03-调试与验证`
- 相关代码、命令或文档：
  - `【已打包】H:\_归档\AIrenwu-备份\历史任务归档\2026-11-03_后台进程盘点\03_工具脚本\网络一键修复.ps1`（v2（解压 H:\_归档\AIrenwu-备份\历史任务归档\2026-11_任务归档.zip 取回））
  - `【已打包】H:\_归档\AIrenwu-备份\历史任务归档\2026-11-03_后台进程盘点\03_工具脚本\网络一键修复.ps1.bak-20261128`（v1（解压 H:\_归档\AIrenwu-备份\历史任务归档\2026-11_任务归档.zip 取回） 回滚点）
  - `【已打包】H:\_归档\AIrenwu-备份\历史任务归档\2026-11-03_后台进程盘点\03_工具脚本\安全关闭VPN.ps1`（新建（解压 H:\_归档\AIrenwu-备份\历史任务归档\2026-11_任务归档.zip 取回））
  - `D:\AI-Tool-State\proxy-guard\proxy_guard.py`（常驻守卫，PID 见 guard.log 心跳）
