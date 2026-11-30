---
title: "FlClash 关闭/开机后系统代理悬空致断网：常驻守卫 v2（自动清理＋条件恢复）"
date: 2026-11-26
updated: 2026-11-26
domain: common
category: 03-调试与验证
status: verified
severity: high
stack: [Windows, FlClash, WinINET, Python]
tags: [代理, 系统代理, FlClash, 断网, 守卫, 自启动, PAC, 看门狗]
---

# 问题：关掉梯子管理器（FlClash）后全机断网

> v2 已真实端到端实测通过（2026-11-26 20:20）：强杀 FlClash → 守卫约 19s 自动关悬空开关 → 国内直连立即恢复 → 重启 FlClash 约 8s 后开关自动回 1、出境恢复。v1 的「真实关闭留待自然验证」已闭环。

## 一句话结论

断网根因不是链路/DNS，而是 FlClash 退出后 `ProxyEnable=1` 残留、指向已死的 `127.0.0.1:7890`，所有尊重系统代理的程序全挂；直连本身是通的。修复＝常驻守卫自动关悬空开关并广播＋管理器恢复后条件补开＋FlClash `autoRun=true`。

## 触发条件与影响

- 项目或功能：全机凡尊重 WinINET 系统代理的程序（浏览器、多数 GUI 工具）。
- 环境与版本：Windows，FlClash v0.9.5（2026-11-26 由 v0.9.3 升级；`D:\FlClash\FlClash.exe`），系统代理模式（`vpnProps.systemProxy=true`，TUN 关），mixed-port 7890。
- 触发条件：①托盘退出/强杀/关机休眠时清理路径没走（v0.9.2 起 `_applied` 机制只在「本次运行记录过启用」时退出才停用，异常退出不保证清理）；②开机 `autoLaunch=true` 自启 GUI 但 `autoRun=false` 核心「未运行」，上次残留的 `ProxyEnable=1` 指向死端口。
- 影响范围：用户主诉「管理器一关基本搞不了网」；国内直连程序其实可用，但浏览器等全挂。

## 复现步骤

1. 前置条件：FlClash 运行、系统代理开（`ProxyEnable=1`、`ProxyServer=127.0.0.1:7890`）。
2. 操作：退出/强杀 FlClash（或关机后开机，核心未自动运行）。
3. 预期：国内网络照常。
4. 实际：注册表开关仍 1、端口真 TCP 连不上 → 走系统代理的请求全部失败（历史实测约 2s 失败，见关联记忆 2026-11-11 Clash Verge 同款）。

## 证据

- 2026-11-26 19:16 只读快照：`ProxyEnable=1`、`ProxyServer=127.0.0.1:7890`、WinHTTP 直连、无 proxy 环境变量、WLAN DHCP DNS=10.149.175.9 无写死。
- 连通性实测（FlClash 健康）：7890 真 TCP 连=True；直连 baidu 200；走 7890 baidu 200 / google generate_204 204 / github 200 ⇒ 直连与代理两条路都通，排除链路/DNS/网卡。
- FlClash 设置（修前）：`autoRun=false`、`autoLaunch=true`、`minimizeOnExit=true`（点 X 缩托盘不是退出）。
- 外部：FlClash v0.9.2 退出保留/还原机制说明 https://clashofficial.org/zh-CN/clash-blog/flclash-v0-9-2-windows-system-proxy-exit-preservation.html ；社区同款开机悬空讨论 https://locdd.com/t/topic/44025/13 ；官方排查「关闭 FlClash 后浏览器仍无法联网＝系统代理没恢复」 https://flclashapp.com/zh/guides/system-proxy/ 。
- v2 端到端（2026-11-26）：20:20:30 强杀 → 20:20:34 守卫记「端口死 1/2（FlClash 不在）」→ 20:20:49 动作 `ProxyEnable 1->0` 并广播 → 直连 baidu 200 0.22s → 20:20:56 重启后端口活且开关回 1（FlClash 启动自行写回）→ 走代理 google204 204 0.64s。
- v2 离线自测 12/12 通过（独立测试键 `HKCU\Software\ProxyGuardSelfTest`＋本地真监听套接字＋本地 HTTP PAC 服务，不碰真实设置、不广播）。

## 根因分析

- 已确认的根因：悬空系统代理（开关 1 + 回环死端口）。
- 排除过的假设：链路/DNS 故障（直连实测全通）、WinHTTP 代理（直连）、环境变量代理（无）、TUN 残留（无 TUN 网卡）、WARP（warp-svc 在跑但无 WARP 网卡无 127.0.2.x DNS）。
- 问题归属：修改前已有（FlClash 退出清理不保证 + 本机 autoRun=false 放大）。

## 最小修复（v2，2026-11-26 对抗式审查后重写）

1. 常驻守卫 `D:\AI-Tool-State\proxy-guard\proxy_guard.py`（10s 一轮）：
   - 清理（I1）：`ProxyEnable=1` 且 ProxyServer 全为回环且端口真 TCP 全死 → FlClash 不在连续 2 轮（约20s）/在但核心停或进程查询未知连续 6 轮（约60s）→ 写 0（保留 ProxyServer 原值）＋`InternetSetOptionW(0,39/37)`＋`WM_SETTINGCHANGE` 广播；写后读回校验，不一致重试一次。
   - 恢复（I2/H2）：只补开「守卫自己关的」——`state.json` 记 pending（时间/原配置）；10 分钟内＋用户未改 ProxyServer/PAC＋端口连续真活 3 轮＋每小时≤3 次 → 写回 1 并广播。用户手动关的、改过配置的一律不碰。FlClash 启动会自行写回 1（0.9.5 两次启动均观察到），守卫恢复主要兜「核心恢复但 GUI 不重写开关」。
   - PAC（H3）：回环 `AutoConfigURL` 纳管——TCP＋HTTP GET 须 200 且正文含 `FindProxyForURL` 才算活；连续死达阈值 → 删 AutoConfigURL（先存 state.json）＋广播；恢复条件同上则补回。非回环 PAC 不碰。
   - 功能探测（H4）：每 6 轮经代理 GET `http://www.gstatic.com/generate_204`（3s 超时），连续 6 次失败且端口活 → 仅 WARN 日志，不动开关。
   - 解析加固：严格 IPv4 回环正则（防 `127.evil.com`）、localhost 大小写、端口 0<port<65536、多值代理全死才动作、回环主机双栈试连（防 IPv6-only 监听误判死）。
   - 开机/休眠宽限：`GetTickCount64` uptime<120s 或轮间隔突变（休眠恢复）→ 一律长阈值并清零计数。
   - 心跳：每 6 轮写 `state.json`（mtime 即存活证据）；日志 1MB 轮转；单实例 mutex `Local\FlClashProxyGuard_v1`。
2. 看门狗（M6，零新增常驻进程）：`D:\Skills\skill-router\wire_guard.py` 的 `tick()` 内新增 `proxy_guard_watchdog()`——心跳文件 >180s 未更新 → 经启动 vbs 重拉（mutex 防双跑），冷却 300s。已知边界：进程活着但卡死时互斥仍被占用，重拉无效（守卫主循环全异常捕获，极难卡死）。
3. 自启：启动文件夹 `proxy-guard-autostart.vbs`，python 候选链（捆绑 runtime pythonw → `D:\PyCharm\Python\pythonw.exe` → `C:\Windows\pyw.exe -3`），不再单点依赖 DSH 运行时路径；本机 schtasks /create 一律被拒，沿用启动文件夹模式。
4. FlClash `shared_preferences.json` 的 `autoRun=true`（0.9.5 迁移 upgradeVersion 4→5 后幸存）。该文件由 Flutter 内存缓存回写，改它必须在停机窗口；若被覆盖在 UI 勾一次「自动运行」即可。

## 验证记录

- [x] 静态检查：`py_compile` 通过。
- [x] 单元/集成：`--test` 12/12（解析九用例、PAC 四用例、悬空清理、开关已关零动作、恢复补开、用户改配置不补开、频率限制、PAC 判活/判死、悬空 PAC 清理、PAC 补回、非回环不碰）；测试键/测试状态用后即删。
- [x] 启动回归：经 vbs 拉起 pythonw（v2 PID 27596，20:20:01），日志记录启动与健康态；真实设置未被误动。
- [x] 真实关闭端到端：20:20:30 强杀 → 19s 自动清理 → 直连恢复 → 重启 8s 回 1 → 出境恢复（见证据节）。
- [x] 看门狗：wire_guard 新代码启动即触发一次「heartbeat stale -> relaunched」（首启心跳未建，属预期），重复拉起被 mutex 挡掉。
- [x] 配置复核：`autoRun=true`、`autoLaunch=true` 在 0.9.5 迁移后幸存。

## 可复用规则

- 判代理端口死活必须真 TCP 连接；`netstat`/`-State Listen` 会假报死。
- 改 `ProxyEnable`/`AutoConfigURL` 后必须 `InternetSetOption(39/37)`＋`WM_SETTINGCHANGE` 广播，否则已开程序不重读；写后读回校验。
- 代理守卫不主动开「用户没开过」的代理；但守卫自己关的开关应在管理器恢复后条件补开（限时/配置未变/连续活/限频），否则用户重启梯子后还要手动开开关（2026-11-12 已实测过该坑）。
- 系统代理型梯子：开机自启 GUI 必须配「自动运行核心」，否则残留开关＋死端口＝开机即断网。
- 常驻守护进程要有心跳文件＋复用现有 watch 循环做看门狗，比再加一个常驻进程省。

## 适用范围与不适用范围

- 适用：Windows 手动系统代理＋回环端口的代理软件（FlClash、Clash Verge 等）；回环 PAC。
- 不适用：TUN 模式、企业非回环代理、非回环 PAC、WPAD/AutoDetect（二进制 `DefaultConnectionSettings` 不处理，仅记边界）。

## 剩余风险

- `autoRun` 文件改法可能被 FlClash 设置回写覆盖（覆盖后 UI 勾一次即可，守卫仍兜底）。
- 守卫进程活着但卡死时看门狗重拉无效（互斥占用）；主循环全异常捕获，概率极低。
- 关梯子后出境站点仍不可达属物理规律，守卫只保国内直连。
- 防火墙三 profile 全关属用户决策项，本次未改（见关联记录的开放代理风险）。

## 关联

- 相关记录：[[踩坑-FlClash强杀后停未运行不自动起核心且系统代理悬空致全机断网]]、[[规则-代理软件关闭前必须先关系统代理]]、[[踩坑-代理软件重启后不自动恢复系统代理开关唤醒须补开]]、[[踩坑-FlClash升级0.9.5删helper服务与allow-lan覆写键未生效]]
- 相关分类：03-通用/03-调试与验证
- 相关代码、命令或文档：任务夹 `G:\AIrenwu\01_任务归档\2026-11-26_梯子关闭断网检测\`（报告/证据/备份/脚本）；`E:\DeskBox\VPN\fix-network.bat`（手动修复 v2.4，仅改两句 echo 外观残留，逻辑未动）