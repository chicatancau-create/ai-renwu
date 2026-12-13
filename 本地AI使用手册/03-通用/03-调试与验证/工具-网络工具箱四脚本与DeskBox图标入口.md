---
title: "工具-网络工具箱四脚本与DeskBox图标入口（net-tools）"
date: 2026-11-28
domain: common
category: 03-通用/03-调试与验证
status: verified
severity: low
stack: ["Windows 11", "PowerShell 5.1", "cmd", "DeskBox", "FlClash", "System.Drawing"]
tags: ["net-tools", "vpn-on", "vpn-off", "net-check", "net-fix", "DeskBox", "图标", "ICO", "GBK", "BOM"]
---

# 工具：网络工具箱四脚本 + DeskBox 图标入口

> `verified`：四个脚本全部实跑通过（含 VPN「关着→开」「开着→关」两个真实场景），四个 ICO 图标读取校验通过，DeskBox 快捷方式目标与图标均校验存在。

## 一句话结论

`D:\AI-Tool-State\net-tools\` 一套四个脚本 —— `vpn-on`（开VPN并修网络）/ `vpn-off`（关VPN并断干净）/ `net-check`（网络体检）/ `net-fix`（一键修复），各配一个 `.cmd` 启动器与一个自绘 `.ico`，在 `E:\DeskBox\VPN\` 下以 4 个快捷方式暴露给用户点击。核心纪律：**开代理必须先验端口活着才写 `ProxyEnable=1`；关代理必须先把开关置 0 再停进程**。

## 触发条件与影响

- 项目或功能：本机网络自救 / 代理开关的日常一键操作
- 环境与版本：Windows 11；PowerShell 5.1；FlClash（mixed-port 7890，TUN 关闭）；DeskBox（`D:\DeskBox\DeskBox.exe`，WinUI3）；OEM 代码页 936(GBK)
- 触发条件：用户想「一键开代理/一键关代理/体检/修复」，且希望从桌面的 DeskBox 盒子里点
- 影响范围：系统代理开关（HKCU）、FlClash 进程、动态端口、DNS、AR/网卡重连（仅 `-Deep`）

## 复现步骤

1. 前置条件：`D:\AI-Tool-State\net-tools\` 存在四个 `.ps1`、四个 `.cmd`、`icons\` 四个 `.ico`
2. 操作或命令：双击 `E:\DeskBox\VPN\开VPN并修网络.lnk`
3. 预期结果：弹控制台，逐项打印判断，最后给出结论并 `pause`
4. 实际结果：实测通过（见证据）

## 证据

四个脚本（均 UTF-8 with BOM，BOM 实测 `239 187 191`，`[Parser]::ParseFile` 语法 0 错误，全部实跑）：

| 文件 | 大小 | 实跑结论 |
|---|---|---|
| `vpn-on.ps1` | 6716B | VPN 关着时跑 → 拉起 FlClash → **2 秒端口即监听** → 才写开关 → 自证 google 204 / github 200 / 直连 baidu 200 |
| `vpn-off.ps1` | 7341B | 开关置 0 → 刷新 → 强杀 FlClash+内核 → 直连 baidu 200 / qq 501 → **读系统代理再验 baidu 200 / zhihu 302 / bilibili 200**（修复前这三条全 ECONNREFUSED） |
| `net-check.ps1` | 18934B | 11 节，仅剩 1 条注意项（Wi-Fi 硬断 24h 2 次） |
| `net-fix.ps1` | 16420B | 10 节通过，结论「代理链路可用，网络正常」 |

`net-check.ps1`（v3）实际覆盖的 11 节：①系统代理开关+端口真 TCP 判活+端口占用者 ②FlClash 主程序/内核/软件意图 ③代理链路+出口 IP ④直连对照 ⑤DNS 选路（逐服务器真 UDP 直探 + 手动/DHCP 区分 + 冷启动计时）⑥IPv6 通路 ⑦临时端口（读 `netsh` 范围、算占用率、读 4231 历史）⑧网卡与默认路由（含虚拟网卡备用默认路由告警）⑨防火墙与 WFP/NDIS 第三方驱动 ⑩24h 环境与网卡省电 ⑪proxy_guard 存活。

`icons\` 四个 ICO：各 302430B、**5 帧（256/64/48/32/16，32bpp DIB + AND mask）**，`New-Object System.Drawing.Icon` 读取通过；白色像素数（256 帧）：开VPN 12169 / 关VPN 11119 / 体检 6989 / 修复 4603。图形为纯矢量自绘（开=白圆+绿三角、关=白圆+红方块、体检=白对勾、修复=白闪电），底色 45° 渐变圆角方块。

DeskBox 侧（`E:\DeskBox\VPN\`，WScript.Shell 创建，均校验「目标存在=True、图标存在=True」）：

```
开VPN并修网络.lnk(874B) -> D:\AI-Tool-State\net-tools\vpn-on.cmd   + icons\开VPN.ico,0
关VPN并断干净.lnk(881B) -> vpn-off.cmd                             + icons\关VPN.ico,0
网络体检.lnk(883B)      -> net-check.cmd                           + icons\体检.ico,0
网络一键修复.lnk(873B)  -> net-fix.cmd                             + icons\修复.ico,0
```

## 根因分析

- 已确认的根因：解决「一关 VPN 就断网」需要两个方向的正确顺序，缺一不可 —— 开启时必须「先验端口、后写开关」（否则制造悬空代理），关闭时必须「先关开关、后停进程」（否则中间存在悬空窗口）。
- 排除过的假设：
  - 「让用户每次手动改系统代理」→ 太脆弱，绕不过 `proxy_guard` 60 秒才兜住的空窗。
  - 「直接杀进程就行」→ 会留下 `ProxyEnable=1` 指向死端口，正是断网根因。
- 问题归属：设计改进（非 bug）

## 最小修复

关键顺序（`vpn-on`）：

```
读 ProxyServer → 解析端口 → 真 TCP 判活
  ├─ 通  → 直接写 ProxyEnable=1（幂等）
  └─ 死  → Start-Process D:\FlClash\FlClash.exe → 轮询 ≤40 秒
           └─ 端口确认通了 → 才写 ProxyEnable=1
              └─ 没通 → 不写开关，报错退出（绝不制造悬空）
刷新：InternetSetOptionW(39) + (37) + SendMessageTimeoutW(WM_SETTINGCHANGE)
自证：curl 经代理 google/generate_204、github；curl --noproxy 直连 baidu
```

关键顺序（`vpn-off`）：

```
ProxyEnable=0（失败立即 exit 1，绝不往下走）
→ 清 AutoConfigURL（若有）
→ 刷新同上
→ 停 FlClash：先 CloseMainWindow 给 3 秒，再 Stop-Process -Force
→ 直连自证 baidu/qq
→ 复核 ProxyEnable=0
→ 再用「读系统代理」的 curl 验 baidu/zhihu/bilibili（这是真验收）
```

`.cmd` 启动器统一模板（**文件本身用 GBK(936) + CRLF 写**）：

```bat
@echo off
chcp 65001 >nul 2>&1
title 开VPN并修网络
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0vpn-on.ps1"
exit /b
```

## 验证记录

- [x] 格式化或静态检查：四个 `.ps1` `[Parser]::ParseFile` 0 错误；BOM = `239 187 191`
- [x] 类型检查或编译：不适用
- [x] 单元、集成或端到端测试：`vpn-on` 真实「关着→开」场景；`vpn-off` 真实「开着→关」场景 + `-DryRun`；`net-check` 全绿；`net-fix` 通过
- [x] 构建：不适用
- [x] 启动或手动回归：`cmd.exe /c net-check.cmd` 与 `net-fix.cmd` 输出完整正常；通过 `.lnk` 直接启动 `开VPN并修网络.lnk` 实测拉起 cmd(44996) 并写日志

## 可复用规则

1. **开代理：先验端口，再写开关**。顺序反了就是主动制造「一关就断网」的同款悬空状态。这条比任何脚本都重要。
2. **关代理：先关开关，再停进程**。第 1 步失败必须立即中止，不能"尽力而为"地继续杀进程。
3. **PowerShell 脚本与 cmd 一律用 ASCII 文件名**。本机 OEM 代码页 = 936(GBK)，cmd 里出现中文 `.ps1` 路径必然报 `'<乱码>' is not recognized` 或 `The argument '...' to the -File parameter does not exist`；`chcp 65001` 救不了（cmd 自身按 GBK 解析命令行）。中文只放在 `.lnk` 文件名和 `title` 里。
4. **`.ps1` 必须 UTF-8 with BOM**：用 `[System.IO.File]::WriteAllText($src,$txt,(New-Object System.Text.UTF8Encoding($true)))`；无 BOM 时 PowerShell 5.1 按 GBK 解码，含中文的脚本会解析失败且**提权场景下连日志都不写**（表现为 `exit 1` 无输出）。
5. **ICO 不能写 PNG 压缩帧**：Windows `System.Drawing.Icon` 读 PNG 帧会报 `Requested range extends past the end of the array`。必须写经典 DIB 帧：40 字节 `BITMAPINFOHEADER`（`biHeight = 尺寸 × 2`）+ 自下而上 XOR 像素 + AND mask（每行 `((s+31)/32)*4` 字节）。
6. **小图标别用字体画符号**：`Graphics.DrawString` 画 `▶ ■ ✔ ⚒` 在 16/32px 下白色像素只剩 10–34 个，等于糊掉。改用 `FillEllipse`/`FillPolygon`/`DrawLines` 矢量自绘。
7. **`New-Object` 带构造函数参数必须用 `-ArgumentList`**：`New-Object System.Drawing.Bitmap($w,$h)` 会炸 `[System.Object[]] does not contain a method named 'op_Multiply'`。
8. **`Add-Type -AssemblyName System.Drawing.Imaging` 不存在**（该命名空间在 `System.Drawing.dll` 内），只需 `Add-Type -AssemblyName System.Drawing`。
9. **DeskBox 不监听目录变化**：在 `E:\DeskBox\<分类>\` 新建文件后必须**重启 DeskBox**（或关掉再开）才显示。单实例，`Start-Process D:\DeskBox\DeskBox.exe` 只是唤醒已有进程。
10. **统计连接 TOP 要过滤 `OwningProcess -le 4`**：本机 `Get-NetTCPConnection` 会给出 `State=(空) OwningProcess=0` 伪行，不过滤会显示 `Idle = 300` 这种假数据。

## 适用范围与不适用范围

- 适用：本机 FlClash + 系统代理模式；任意需要「带图标的脚本入口」放进 DeskBox 的场景
- 不适用：TUN 模式（那时不需要系统代理开关）；换代理软件（端口/进程名要改）

## 剩余风险

- 脚本依赖 `D:\FlClash\FlClash.exe` 路径与 7890 端口；FlClash 升级若改端口，`vpn-on` 会从 `ProxyServer` 动态读（已兼容），但进程名变化需同步改。
- DeskBox 若被用户重装/换目录，快捷方式需重建（不做自动修复）。
- ICO 每帧手算 AND mask，若将来加 128px 帧需保证 `biHeight = 尺寸×2` 与 mask 行宽公式同步。

## 关联

- 相关记录：[[工具-网络一键修复v2与安全关闭VPN脚本]]（v2 前身，顺序纪律来源）、[[修复-FlClash关闭后悬空系统代理的常驻守卫与自动运行]]（proxy_guard 60 秒补偿）、[[踩坑-IPv6有AAAA无通路的真开关是网卡绑定而非Tcpip6服务]]、[[踩坑-临时端口耗尽4231真因是动态池16384加TIME_WAIT120秒]]
- 相关分类：`03-通用/03-调试与验证`
- 相关代码、命令或文档：`D:\AI-Tool-State\net-tools\`、`D:\AI-Tool-State\net-tools\icons\`、`D:\AI-Tool-State\net-tools\_logs\`、`E:\DeskBox\VPN\`

---

## 2026-11-28 增补：老脚本 fix-network.bat 的有用逻辑并入 + 退役

用户要求「把图片红圈里那个老脚本有用的内容拆出来放进 4 个新脚本，没用的删掉，老脚本退役干掉」。已执行。

**新建共享库** `D:\AI-Tool-State\net-tools\_lib.ps1`（18948B，UTF-8 with BOM，语法 0 错误），四个脚本统一用 `. (Join-Path $PSScriptRoot '_lib.ps1')` 点源引用，消除四处重复的函数定义。

从 `fix-network.bat`（48648B，v2.4，2026-11-26）拆出**保留**的逻辑：

| 老脚本里的东西 | 并入位置 | 价值 |
|---|---|---|
| `Test-UdpDns`（手工组 DNS 报文、认 ID 与 rcode==0） | `_lib.ps1` → `net-check` 第 5 节 / `net-fix` 第 3 节 | 比 `nslookup` 可靠：真发 UDP，不受系统解析器缓存影响 |
| `Get-RegNameServer`（读注册表 `NameServer` 区分手动/DHCP） | `_lib.ps1` → `net-fix` 第 3 节 | **铁律**：只有手动填的死 DNS 能清；DHCP 下发的清了等于丢给路由器，下轮 DHCP 又塞回来 |
| `Measure-Cold`（`flushdns` 后首查计时，阈值 1500ms） | `_lib.ps1` → `net-check` / `net-fix` | 抓「首连卡」的真实体感，比平均解析时间准 |
| `Get-FlClashDir` / `Get-FlClashPrefs` / `read_fl_info`（读软件自己的意图） | `_lib.ps1` → `Get-FlClashInfo` | 系统代理该开该关**听软件设置**，不猜；TUN 模式下别去「修」系统代理（修了反而制造环路） |
| `rules_step`（给订阅补 `DOMAIN-SUFFIX,qoder.sh,DIRECT` 等，清旧 `moyucccx.top`，写前 `.bak-时间戳`） | `_lib.ps1` → `Invoke-FlClashRules` → `net-fix` 第 7 节 | 让 Qoder 不依赖节点；顺带清掉旧脚本留下的强制直连 |
| `env_step`（`mtkwlex` 1033 Wi-Fi 扩展停止 / 10400 Remote NDIS 复位 / 多代理同开） | `_lib.ps1` → `Get-NetEnv24h` / `Get-OtherVpnTools` | 抓「网卡还在但什么都连不上」这类非代理故障 |
| `power_fix`（`LowPowerEnable` 关网卡省电） | `_lib.ps1` → `Disable-WifiPowerSaving` | 防空闲掉线 |
| `net session` 判管理员 | 改用 `fltmc`（`$LASTEXITCODE -eq 0`） | `net session` 在部分机器上不可靠 |
| `deep_reset`（`netsh winsock reset` / `netsh int ip reset`） | 并入 `net-fix -Deep` 的说明，**不自动执行** | 要重启才生效，代价大，保留提示但需人工确认 |

**丢弃**的：cmd 批处理外壳本身（`goto` / `set /p` 交互、`reg query` 解析、`ipconfig | findstr` 取 IP），这些在 PowerShell 里已有更稳的实现。

**退役清单**（移至 `【已打包】H:\_归档\AIrenwu-备份\历史任务归档\2026-11-03_后台进程盘点\03_工具脚本\_已退役_20261128\`，保留可回滚，不是直接删除（解压 H:\_归档\AIrenwu-备份\历史任务归档\2026-11_任务归档.zip 取回））：

| 文件 | 大小 | 退役理由 |
|---|---|---|
| `fix-network.bat` | 48648B | 就是 DeskBox 里红圈那个；有用逻辑已全部拆出 |
| `网络一键修复.ps1.已退役` | 7663B | 仍是 7897 端口 / Clash Verge 路径（2026-11-03 旧逻辑），早已失效；已被 `net-fix.ps1` 取代 |
| `安全关闭VPN.ps1.已退役` | 9194B | 已被 `vpn-off.ps1` 取代 |
| `网络一键修复.ps1.bak-20261128` | 3121B | 更早的备份，一并归档 |
| `网络一键修复.bat.已退役` | 178B | 指向上面那个已退役 ps1 的死链 |

**`vpn-off.ps1` 一处实跑暴露的 bug 已修**：`Test-Http` 在 `_lib.ps1` 里改成返回 `@{Code;Ms}` 哈希表，但 `vpn-off` 里还有三处 `$d1 = Test-Http ...` 直接拿去跟 `-in @('200','301','302')` 比较，实跑打出 `HTTP System.Collections.Hashtable` 并误报「直连也不通」。已改为 `(Test-Http ...).Code`，复跑得到 `直连 baidu 200 / qq 501`、结论正确。**教训：改公共函数返回类型时，必须全量 grep 所有调用点。**

**`net-check` 第 8 节新增虚拟网卡告警**：检出 `Radmin VPN` 的 ActiveStore 默认路由 `0.0.0.0/0 -> 26.0.0.1 metric 9256`（注册表 `PersistentRoutes` 里没有，是 Radmin 运行期注入的）。害处：物理网卡一断，全部流量落到 Radmin 的 26.0.0.1，而它没有外网出口 —— 表现正是「网卡还在但什么都连不上」。

**四脚本改版后尺寸**：`_lib.ps1` 20771B / `net-check.ps1` 18934B / `net-fix.ps1` 16420B / `vpn-on.ps1` 6716B / `vpn-off.ps1` 7362B，全部 UTF-8 with BOM、语法 0 错误、全部实跑通过。

## 2026-11-28 增补：Radmin VPN 改手动连接（用户要求）

**问题**：Radmin VPN 是第三方远程组网软件，被误当成「VPN」和 FlClash 混在一起。它以 `Automatic` 服务 + 开机自启常驻，并注入一条 metric 9256 的默认路由，成了「物理网卡一断就全断」的隐患。

**改动**（提权静默执行，`exit=0`，日志 `【已打包】H:\_归档\AIrenwu-备份\历史任务归档\2026-11-03_后台进程盘点\02_证据日志\radmin_manual_20261128.log`（解压 H:\_归档\AIrenwu-备份\历史任务归档\2026-11_任务归档.zip 取回））：

| 项 | 改前 | 改后 |
|---|---|---|
| `HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run\RadminVPN` | `"C:\Program Files (x86)\Radmin VPN\RvRvpnGui.exe" /minimized` | 已删除 |
| 服务 `RvControlSvc` | Running / Automatic | **Stopped / Manual**（`sc.exe config RvControlSvc start= demand`） |
| 默认路由 `0.0.0.0/0 -> 26.0.0.1` | 存在（metric 9256） | 已删除（`Remove-NetRoute`） |

注册表备份：`02_证据日志\backup_20261128\HKLM_Run_WOW6432_before_radmin.reg`。

**复核**：服务 `Stopped/Manual`、Run 值 `(已删除)`、**默认路由只剩 1 条**（`172.24.207.102 [WLAN] metric 0/30`）。

**怎么用**：Radmin 网卡本身仍是 `Up`、`26.197.174.157/8` 仍在。需要时手动开 `C:\Program Files (x86)\Radmin VPN\RvRvpnGui.exe`，服务会按需拉起，用完退出即可。**不要改回 Automatic** —— 改回去就等于恢复「开机常驻 + 抢默认路由」。

**未做（需用户决策）**：`Radmin VPN` 网卡的 `26.0.0.0/8` 等其余路由仍在，是对端组网所必需，未动；`DisabledComponents=0x8`（IPv6 部分禁用）也保持原样。

## 2026-11-28 增补：本条与前身条目的关系

本条（`工具-网络工具箱四脚本与DeskBox图标入口`）是 `工具-网络一键修复v2与安全关闭VPN脚本` 的**后继**：

- 前身条目里的 `网络一键修复.ps1` 与 `安全关闭VPN.ps1` 两个脚本文件，已于 2026-11-28 移入 `【已打包】H:\_归档\AIrenwu-备份\历史任务归档\2026-11-03_后台进程盘点\03_工具脚本\_已退役_20261128\`（改名为（解压 H:\_归档\AIrenwu-备份\历史任务归档\2026-11_任务归档.zip 取回） `.ps1.已退役`），**不再维护**。
- 前身条目的**方法论仍然有效**，且已全部吸收进 `_lib.ps1` 与四个新脚本：真 TCP 判活、先验端口再写开关、先关开关再停进程、`InternetSetOption(39/37)` + 广播刷新、curl 三路自证。
- 阅读顺序建议：要**用**工具看本条；要理解**为什么这么设计**（含 `Get-NetTCPConnection` 伪行、`$args`/`$pid` 自动变量坑）看前身条目。

## 2026-11-28 增补：自证逻辑修正 —— curl 不读系统代理

四个脚本原先的自证都靠 curl，其中「不带 `-x` 的 curl」被当成了「走系统代理」。**这个前提是错的**：`curl.exe` 完全不读 WinINET（IE 设置），只认 `HTTP_PROXY` / `HTTPS_PROXY` / `ALL_PROXY` 环境变量。本机这三个变量全为空，所以那些 curl 一直在直连，测出来的境外站 000 与代理无关。

**已做的修正**：

- `_lib.ps1` 新增 `Test-SystemProxy($url, $timeoutSec = 15)`，返回 `@{ Code; Ms; Via }`。实现用 `[System.Net.WebRequest]::Create()` **不赋值 Proxy**（走 `DefaultWebProxy` 即 IE 设置），`Via` 字段直接暴露本次请求实际走了哪个代理。
- `Test-Http` 的注释补明：它总是显式带 `-x` 或 `--noproxy '*'`，测的是「指定链路」，**不是**「系统代理是否生效」。
- 四个脚本各加一条系统代理自证：`net-check` 第 3 节、`net-fix` 第 10 节、`vpn-on` 第 7 节（TUN 模式跳过）、`vpn-off` 第 6 节。
- 结论判定全部改为以 `Test-SystemProxy` 的 `Code` 为主，curl 那几条降为佐证。

**死端口对照（决定性）**：把 `ProxyServer` 改指 `127.0.0.1:59999` 后，.NET 走系统代理访问 baidu = **000**，而 curl 不带 `-x` = **200**、`curl --noproxy '*'` = **200**。curl 在死端口下依然 200 —— 铁证它没读系统代理。改回 7890 一切恢复。

**结论：「关 VPN 就全机断网」的根因判断本身是对的**（系统代理开关悬空指向死端口），只是原先用来验证它的工具选错了。详见 [[踩坑-curl不读Windows系统代理致验代理全测错]]。

**自证接入后四脚本实跑结果**：

| 脚本 | 系统代理自证输出 |
|---|---|
| `net-check.ps1` | 系统代理真生效：WinINET 走 `http://127.0.0.1:7890/` -> HTTP 204（3085ms）|
| `vpn-on.ps1` | 走系统代理(WinINET, 同浏览器) 访问 google -> HTTP 204，经 `http://127.0.0.1:7890/`，927ms |
| `vpn-off.ps1` | 走系统代理(WinINET, 同浏览器) 访问 baidu -> HTTP 200，经 `https://www.baidu.com/`（应为直连，无代理）|
| `net-fix.ps1` | 走系统代理(WinINET, 同浏览器) google -> HTTP 204，经 `http://127.0.0.1:7890/`，851ms |

**改脚本时的固定动作**：用 `edit` 工具改完 `.ps1` 后**必须检查并补回 UTF-8 BOM** —— `edit` 会把 BOM 抹掉，文件首字节从 `239,187,191` 变成 `35,32,...`。补法：

```powershell
$t = [System.IO.File]::ReadAllText($f, [System.Text.Encoding]::UTF8)
[System.IO.File]::WriteAllText($f, $t, (New-Object System.Text.UTF8Encoding($true)))
```

本次五个文件每改一次就要补一次，共补 8 次。**另一个同源坑**：往 Markdown 里追加含反引号的 PowerShell 段落时，绝对不要用 `pwsh` 的 here-string（`@"..."@`）拼接 —— 反引号是转义符，`` `n `` 变真换行、`` `e `` 变 ESC 字符、`` `$ `` 变字面 `$`，整段代码会被写坏。一律用 `edit` 工具做字面替换。
