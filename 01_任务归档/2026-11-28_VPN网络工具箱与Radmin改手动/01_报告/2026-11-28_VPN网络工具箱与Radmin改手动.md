# VPN网络工具箱与Radmin改手动

- **日期**：2026-11-28
- **标签**：#网络 #VPN #FlClash #系统代理 #curl #WinINET #Radmin #DeskBox #PowerShell #回归验证
- **一句话总结**：把「一关 VPN 就全机断网」拆清楚并做成能点的工具 —— 真因是 FlClash 纯系统代理模式退出时不回写 `ProxyEnable=0`，开关悬空指死端口 7890 致所有尊重 WinINET 的程序 `ECONNREFUSED`；老脚本 `fix-network.bat` 的有用逻辑全部并入 `D:\AI-Tool-State\net-tools\` 四脚本（新增共享库 `_lib.ps1`），5 个老文件退役；Radmin VPN 改成手动连接。**过程中推翻了自己一个错误的验证方法**：`curl.exe` 完全不读 Windows 系统代理，此前十几轮「用 curl 验代理」全部无效，已改用 `Test-SystemProxy`（.NET `WebRequest` 不赋值 Proxy）重做，并澄清 `netsh winsock reset` 从来不是待办项。

## 核心方案与经验

### 一、关 VPN 就断网，断的不是网，是系统代理悬空

本机所谓「VPN」是 FlClash（Clash Meta 内核），`tun.enable: false`，纯**系统代理**模式：`HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings` 的 `ProxyEnable=1` + `ProxyServer=127.0.0.1:7890`。FlClash 退出时不保证把 `ProxyEnable` 写回 0，于是开关悬空指向一个已经没人监听的死端口，所有尊重 WinINET 的程序全部 `ECONNREFUSED`（报错原文「由于目标计算机积极拒绝，无法连接」）。

**决定性对照实验**：FlClash 全停但把 `ProxyEnable` 强制写回 1 → 读系统代理的 baidu / qq / bilibili 三条**全部**拒绝；同一时刻 `--noproxy '*'` 的 baidu **200**、qq **501**（501 是该站对 curl UA 的正常回应，不是故障）。开关改回 0 + `InternetSetOption(39/37)` 刷新后，baidu / qq / zhihu / bilibili **四站全 200**。

**由此定下两条铁律**：

1. **开代理必须先验端口活着，才允许写 `ProxyEnable=1`** —— 反过来做就是主动制造断网（老脚本 v1 正是无条件写 1）。
2. **关代理必须先把开关置 0，再停进程** —— 顺序颠倒必然留下一段无网窗口。

### 二、判端口死活只用真 TCP，不信 `Get-NetTCPConnection` 的 State

本机 `Get-NetTCPConnection` 会给出 `State=(空) OwningProcess=0` 的伪行，按 `State -eq 'Listen'` 过滤**必然假报端口已死**。正确做法是 `TcpClient.BeginConnect` + 1200ms 超时真连一次。取占用者同理：不能按 State 过滤，要跳过 `OwningProcess <= 4` 取第一个能 `Get-Process` 解析出真实进程的，否则显示 `Idle (PID 0)`。

### 三、系统代理该开该关，听软件自己的设置，不猜

`%APPDATA%\com.follow\clash\shared_preferences.json` 里的 `networkProps.systemProxy`、`vpnProps.enable`、`patchClashConfig.tun.enable` 才是软件的意图。三种矛盾状态都要报出来：TUN 开着但系统代理也开着（重复代理）、软件说不要系统代理但开关是 1、软件说要但开关是 0 且端口还活着。**TUN 模式下别去「修」系统代理**，修了反而制造环路。

### 四、DNS 只有「手动填死的」才能自动清

`HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\<guid>` 下的 `NameServer` 能区分手动 / DHCP。**DHCP 下发的 DNS 即使探不通也不能自动清** —— 清了等于丢给路由器，下一轮 DHCP 又把同一个塞回来，中间这段时间就是断网。只有手动填死的才清。判断是否真死要用手工组 DNS 报文真发 UDP 直探（`rcode==0` 且 ID 对得上），比 `nslookup` 可靠，不受系统解析器缓存影响。

### 五、物理网卡一断就全断的隐患：虚拟网卡的备用默认路由

Radmin VPN 运行期会自己注入一条 `0.0.0.0/0 -> 26.0.0.1 metric 9256` 的默认路由（注册表 `PersistentRoutes` 里**没有**，所以它不属于持久项，是进程注入的）。平时 metric 高不抢路，但物理网卡一断，全部流量就落到 Radmin 的 26.0.0.1，而它没有外网出口 —— 表现正是「网卡还在但什么都连不上」。`net-check` 第 8 节现在会对 `Radmin|VMware|vEthernet|TAP|Wintun` 这类备用默认路由告警。

### 六、IPv6 能解析 AAAA 却连不通，真开关是网卡是否绑定 `ms_tcpip6`

`Tcpip6` 服务 `Stopped/Manual` 是**正常态不是故障**（协议栈以内核驱动随网卡绑定加载，`Start-Service Tcpip6` 必失败）。绑定恢复 + `Restart-NetAdapter` 后立刻拿到上行热点发放的 `240e:469:289:3aeb::/64` GUA、默认路由、IPv6 DNS，`ping -6` 三目标全通、`curl -6 ipv6.baidu.com` = 200。`DisabledComponents=0x8` 并不禁用原生 IPv6。

### 七、Tcpip 事件 4231「所有短端口都在使用中」，不是连接泄漏

真因是动态端口池默认只有 **16384** 个 + `TIME_WAIT` 默认 **120 秒**。四条一起改：`netsh int ipv4/ipv6 set dynamicport tcp/udp start=10000 num=55536` + `TcpTimedWaitDelay=30`。**四条必须一起改** —— 只改 IPv4-TCP 时 IPv6 连接仍在旧池撞墙，本机 TIME_WAIT 绝大多数正是 IPv6。**不要设 `MaxUserPort`**（旧机制，与 dynamicport 冲突）。改后占用率从 3.1% 降到 0.97%。

### 八、PowerShell 与本机编码的三个硬坑

- **cmd 里的中文 `.ps1` 路径在 GBK 代码页下必失败**：本机 OEM 代码页 936，`chcp 65001` 救不了（实测报 `'�������' is not recognized` 与 `The argument '...\�������.ps1' to the -File parameter does not exist`）。**解法 = 脚本与 cmd 全部用 ASCII 文件名**，DeskBox 里显示的仍是中文快捷方式名，不受影响。cmd 文件本身要用 GBK(936) + CRLF 写。
- **`.ps1` 无 BOM 时 PS 5.1 按 GBK 解码**，提权场景**连日志都不写**，只 `exit 1`，极难排查。所有 `.ps1` 一律 UTF-8 with BOM。
- **`New-Object System.Drawing.Rectangle($a,$b,$c,$d)` 会炸**（`[System.Object[]] does not contain a method named 'op_Multiply'`），必须用 `-ArgumentList $a,$b,$c,$d` 或先把表达式算进 `[int]` 变量。

### 九、ICO 不能写 PNG 帧

用 PNG 压缩帧生成的 ICO，`System.Drawing.Icon.ToBitmap()` 报 `Requested range extends past the end of the array`（文件头结构看起来完全正常）。**必须写经典 DIB 帧**：40 字节 `BITMAPINFOHEADER`（`biHeight` 要填 `尺寸×2`）+ 自下而上写 XOR 像素 + AND mask（每行 `((s+31)/32)*4` 字节全 0）。另：`DrawString` 画 Segoe UI Symbol 字符（▶ ■ ✔ ⚒）在 16/32px 下几乎不可见（白色像素仅 10–34 个），要纯矢量自绘。

### 十、DeskBox 不监听目录变化

在 `E:\DeskBox\VPN\` 新建文件后 DeskBox 不会自动刷新（日志里只有 DisplayAreaWatcher 和 Recovery watcher，没有文件系统监听）。**必须重启 DeskBox 进程**。核实生效不看界面截图，看 `C:\Users\Admin\AppData\Local\DeskBox\data\widget-layout.json` 里 VPN widget 的 `items` 数组是否多了条目 —— 本次从 7 条变 11 条即为铁证。

## 踩坑记录

- **问题**：`vpn-off.ps1` 实跑打出 `6) 强制直连 baidu -> HTTP System.Collections.Hashtable`，并得出「结论：直连也不通」的错误判断。
- **原因**：`Test-Http` 在重构进 `_lib.ps1` 时返回类型从字符串改成了 `@{Code;Ms}` 哈希表，但调用点还有三处 `$d1 = Test-Http ...` 直接拿去跟 `-in @('200','301','302')` 比。**改公共函数返回类型必须全量 grep 所有调用点。**
- **解法**：三处全改为 `(Test-Http ...).Code`，复跑得 `直连 baidu 200 / qq 501`，结论正确。

- **问题**：用 `pwsh` 的 `-replace` / `$c + $add` 往 Markdown 里追加含反引号的 PowerShell 代码块，文件被写毁 —— 出现 `ix-network.bat`、`et-check`、`nslookup`→`slookup`、`$PSScriptRoot` 被展开、`$` 前缀字母被吞。
- **原因**：反引号在 PowerShell 双引号字符串里是转义符，`$` 是变量前缀。拼接代码块等于让它先被 PowerShell 解释一遍。
- **解法**：**改 Markdown / 脚本里含反引号的内容一律用 `edit` 工具做字面替换，绝不用 pwsh 字符串运算。** 本次已按标记行截断回退后重写。

- **问题**：`Move-Item` 报「文件名、目录名或卷标语法不正确」。
- **原因**：目标文件名含中文全角括号、冒号一类内容且过长。
- **解法**：改用短后缀 `.已退役`。

- **问题**：`Test-Connection -TargetName` 报 `ParameterBindingException`。
- **原因**：本机是 Windows PowerShell 5.1，没有 `-TargetName` 参数（那是 PS 7 的）。
- **解法**：改用 `-ComputerName` 或用 `_lib.ps1` 的 `Ping-Target`。

## 证据与产物

- 工具目录 `D:\AI-Tool-State\net-tools\`（**以下为 2026-11-28 16:07 实测最终字节数**）：
  - `_lib.ps1` 22794B — 共享库，25 个函数
  - `vpn-on.ps1` 7897B — 开 VPN 并修网络
  - `vpn-off.ps1` 7971B — 关 VPN 并断干净
  - `net-check.ps1` 19420B — 11 节网络体检
  - `net-fix.ps1` 17219B — 10 节一键修复
  - 全部 UTF-8 with BOM（`239,187,191`）、`[Parser]::ParseFile` 语法 0 错误、全部实跑通过
- 图标 `D:\AI-Tool-State\net-tools\icons\`：开VPN.ico / 关VPN.ico / 体检.ico / 修复.ico，各 302430B、5 帧（256/64/48/32/16）、32bpp DIB + AND mask
- 入口 `E:\DeskBox\VPN\`：4 个中文名 `.lnk`（开VPN并修网络 / 关VPN并断干净 / 网络体检 / 网络一键修复），目标与图标均存在=True
- 退役目录 `G:\AIrenwu\01_任务归档\2026-11-03_后台进程盘点\03_工具脚本\_已退役_20261128\`：`fix-network.bat`(48648B)、`网络一键修复.ps1.已退役`(7663B)、`安全关闭VPN.ps1.已退役`(9194B)、`网络一键修复.ps1.bak-20261128`(3121B)、`网络一键修复.bat.已退役`(178B)
- Radmin 改动日志 `G:\AIrenwu\01_任务归档\2026-11-03_后台进程盘点\02_证据日志\radmin_manual_20261128.log`，注册表备份 `02_证据日志\backup_20261128\HKLM_Run_WOW6432_before_radmin.reg`
- 手册记录（三份，均已 verified 并补进三处索引）：
  - `G:\AIrenwu\本地AI使用手册\03-通用\03-调试与验证\工具-网络工具箱四脚本与DeskBox图标入口.md`（239 行，含本次三个增补节）
  - `G:\AIrenwu\本地AI使用手册\03-通用\03-调试与验证\踩坑-curl不读Windows系统代理致验代理全测错.md`（147 行）
  - `G:\AIrenwu\本地AI使用手册\03-通用\03-调试与验证\踩坑-IPv6有AAAA无通路的真开关是网卡绑定而非Tcpip6服务.md`、`踩坑-临时端口耗尽4231真因是动态池16384加TIME_WAIT120秒.md`

## 验收结果

- `net-check.ps1 -NoPause` 实跑结论：**「全部通过，没有发现问题」**（11 节）
- `net-fix.ps1` 实跑结论：「代理链路可用，网络正常」
- `vpn-on.ps1` 真实拉起场景：已启动 FlClash → 等 2 秒端口监听 → 才写 `ProxyEnable=1` → 自证 google 204 / github 200 / 直连 baidu 200
- `vpn-off.ps1` 真实关闭场景：开关置 0 → 杀进程 → 直连自证 baidu 200 / qq 501 → 复核 ProxyEnable=0（**注：当时用的 curl 并不读系统代理，这个自证方式后来被证明无效，见下文「重大修正」**）
- Radmin：服务 `Stopped/Manual`、Run 值 `(已删除)`、**默认路由只剩 1 条**（WLAN）
- 当前状态：`ProxyEnable=1` / `ProxyServer=127.0.0.1:7890`，FlClash 运行中，`proxy_guard` 存活，读系统代理 google 204 / github 200 / baidu 200

## 未处理（需用户决策）

1. `E:\DeskBox\VPN\lantern.lnk` 是否删除（Lantern 自启已清，图标还在）
2. `DisabledComponents=0x8` 是否改回 0（当前 IPv6 已通过网卡绑定恢复，此项不影响）
3. Wi-Fi 硬断重连 24h 内 2 次（`WLAN-AutoConfig 10002+10001`），建议更新 MT7922 驱动
4. ~~`net-fix.ps1 -Deep` 里的 `netsh winsock reset` / `netsh int ip reset` 需重启才生效，保留为需人工确认~~ → **本条表述有误，已修正，见下方「netsh 澄清」节**：脚本任何模式都不执行这两条命令。

---

## 重启后复核（2026-11-28 11:39 / 14:19 两次重启）

用户重启后要求复核改动是否顶住，逐项实测全部通过：

| 项目 | 结果 |
|---|---|
| 系统代理 | `ProxyEnable=1`、`ProxyServer=127.0.0.1:7890`、`AutoConfigURL` 空 |
| 默认路由 | **只剩 1 条** WLAN `172.24.207.102`（Radmin 的 metric 9256 永久删除，重启没回来）|
| `RvControlSvc` | Stopped / Manual |
| Run 值 `RadminVPN` | (已删除) |
| `CloudflareWARP` | Stopped / Manual；Run 值 (已删除) |
| FlClash / FlClashCore | 均自启（HKCU Run `FlClash` 保留），7890 真 TCP 通 |
| `proxy_guard` | 存活，心跳每分钟一条 |
| Lantern | 进程 0、启动夹 lnk 无、Run 值无 |
| 动态端口 | ipv4/ipv6 均 `10000 起 55536 个`，`TcpTimedWaitDelay=30` |
| DeskBox 10 个 .lnk | 全部目标存在=True |
| 计划任务 | 无任何 Clash/Verge/Radmin/WARP/Lantern 相关（只剩系统自带 autochk Proxy）|

端到端实测：`vpn-off` 关干净后 baidu 200 / zhihu 302 / bilibili 200，FlClash 进程 0；`vpn-on` 拉起后 2 秒端口监听才写开关，自证全过。

---

## 重大修正：curl 不读 Windows 系统代理（本轮最重要的发现）

上面「验收结果」里写的「用读系统代理的 curl 验」，**这个方法本身是错的**。

**`curl.exe` 完全不读 WinINET 系统代理（IE 设置）**，只认 `HTTP_PROXY` / `HTTPS_PROXY` / `ALL_PROXY` 环境变量 —— 本机三者全空，所以那些 curl 一直在直连，测出来的境外站 000 与代理毫无关系。

三方对照（同一刻同一 URL）：

| 测法 | google/generate_204 |
|---|---|
| curl 不带 `-x` | **000** |
| curl 带 `-x http://127.0.0.1:7890` | **204** |
| .NET 走系统代理（不赋值 Proxy） | **204** |

`curl -v` 直接暴露它在直连：`Host www.google.com:443 was resolved. IPv6: 2001::1 IPv4: 31.13.92.37 → Trying [2001::1]:443... Connection timed out after 8013 milliseconds` —— 解析到污染 IP，直接连 443，全程没碰 7890。

**死端口对照（决定性）**：把 `ProxyServer` 改指 `127.0.0.1:59999`（无人监听）后，.NET 走系统代理 baidu = **000**（`Via=http://127.0.0.1:59999/`），而 curl 不带 `-x` = **200**、`curl --noproxy '*'` = **200**。curl 在死端口下依然 200，铁证它没读系统代理。

**结论：反查根因的判断本身是对的**（FlClash 退出不回写 `ProxyEnable=0`，开关悬空指死端口 → 尊重 WinINET 的程序全部连不上），只是原先用来验证它的工具选错了。

### 顺带踩到的第二个坑：`$req.Proxy = $null` 是「禁用代理」

```powershell
$r = [System.Net.WebRequest]::Create($u)
$r.Proxy = $null      # 错！这是「不要代理」，不是「用系统默认代理」
```

正确做法是**完全不赋值**，让它走 `DefaultWebProxy`（即 IE 设置）。

### 修复

`_lib.ps1` 新增 `Test-SystemProxy($url, $timeoutSec = 15)`，返回 `@{ Code; Ms; Via }`：

```powershell
$req = [System.Net.WebRequest]::Create($url)   # 不赋值 Proxy
$req.Timeout = $timeoutSec * 1000
$r.Via = [string]$req.Proxy.GetProxy($req.RequestUri)   # Via 暴露实际走了哪个代理
$resp = $req.GetResponse()
$r.Code = [string][int]$resp.StatusCode
```

`Via` 字段很关键：`Via=http://127.0.0.1:7890/` 说明系统代理生效；`Via=https://www.baidu.com/` 说明走了直连；`Via=http://127.0.0.1:59999/` 说明指向死端口。

四个脚本全部接入并实跑通过：

| 脚本 | 系统代理自证输出 |
|---|---|
| `net-check.ps1` | 系统代理真生效：WinINET 走 `http://127.0.0.1:7890/` -> HTTP 204（3085ms）|
| `vpn-on.ps1` | 访问 google -> HTTP 204，经 `http://127.0.0.1:7890/`，927ms |
| `vpn-off.ps1` | 访问 baidu -> HTTP 200，经 `https://www.baidu.com/`（直连，无代理）|
| `net-fix.ps1` | google -> HTTP 204，经 `http://127.0.0.1:7890/`，851ms |

### 另一处判据错误：Wi-Fi 扩展模块不能用 mtkwlex 1033

原判据 `mtkwlex 1033` 也不对。实测它的消息正文是 `Send Auth Req Seq3`，属 WPA 四次握手第三步的正常过程事件，级别「信息」，每次连上 Wi-Fi 都产生（近 7 天 82 条，无一例非信息级）。

**正确判据是 `WLAN-AutoConfig 10002`「WLAN 扩展模块已停止」**，还要区分真硬断与正常关机：

- 真硬断 = 10002 后 120 秒内跟随 10001「已成功启动」
- 正常关机 = 10002 附近 60 秒内有 `1074`(User32 关机) 或 `6006`(EventLog 停止)

`Get-NetEnv24h` 现返回 `WlanExt`（只数真硬断）、`WlanExtAll`（含关机）、`WlanLast` 三个值。本机近 24h 实测：3 条 10002，其中 11:38:30 那条紧跟 11:38:10 关机，**真硬断只有 2 次**（09:04:40→09:04:47 用 7.3s、11-27 19:02:54→19:03:00 用 6.1s）。

### 又一个坑：`edit` 工具会抹掉 .ps1 的 UTF-8 BOM

每次用 `edit` 改完 `.ps1`，文件首字节从 `239,187,191` 变成 `35,32,...`，必须补回：

```powershell
$t = [System.IO.File]::ReadAllText($f, [System.Text.Encoding]::UTF8)
[System.IO.File]::WriteAllText($f, $t, (New-Object System.Text.UTF8Encoding($true)))
```

同源坑：往 Markdown 追加含反引号的 PowerShell 段落时，**绝不能用 `pwsh` 的 here-string 拼接** —— `` `n `` 变真换行、`` `e `` 变 ESC 字符、`` `$ `` 变字面 `$`，整段代码被写坏（本轮踩了两次，手册一度被写成 446 行重复内容 + ESC 污染，已回退重写）。一律用 `edit` 做字面替换。

### 最终尺寸

`_lib.ps1` 22794B / `net-check.ps1` 19420B / `net-fix.ps1` 17219B / `vpn-on.ps1` 7897B / `vpn-off.ps1` 7971B，全部 BOM=`239,187,191`、语法 0 错误、全部实跑通过。

---

## netsh 澄清：脚本从不执行 winsock reset / int ip reset（2026-11-28 16:07）

用户在报告里看到「`netsh winsock reset` 需重启才生效，保留为需人工确认」，误解为「还有一个待办问题必须重启才能解决」，反映「我今天重启两三回了，怎么还有这个问题」。

**这是表述造成的误会，机器并无故障。** 事实核查：

- 全库 grep 四个脚本 + `_lib.ps1`，唯一出现 `netsh` 的地方是 `netsh int ipv4 show dynamicport tcp`（**只读**，取动态端口范围用于算占用率）。**没有任何一处调用 `netsh winsock reset` 或 `netsh int ip reset`。**
- `-Deep` 模式实际只做三件事，全部立刻生效、不需要重启：`Clear-DnsClientCache`、`arp -d *`、`Restart-NetAdapter -Name 'WLAN'`（约 8 秒重新关联）。
- 那两条 reset 命令的正确性质是**手工应急手段**：只在协议栈被第三方软件（安全软件、VPN 残留）写坏、且常规手段全无效时才用一次，代价是必须重启。它不是修复计划里的待办项，平常不该出现在待办清单里。

**当场实测（2026-11-28 16:06，不经脚本、直接发包）**：

| 目标 | 结果 | 实际走的代理 |
|---|---|---|
| `https://www.google.com/generate_204` | **204** | `http://127.0.0.1:7890/` |
| `https://www.baidu.com` | **200** | `http://127.0.0.1:7890/` |
| `https://github.com` | **200** | `http://127.0.0.1:7890/` |

同时 `ProxyEnable=1`、`ProxyServer=127.0.0.1:7890`、7890 端口 TCP 通、默认路由只剩 WLAN `172.24.207.102` 一条、`WinSock2\Parameters\Protocol_Catalog9\Catalog_Entries` 14 个条目（正常值，未被写坏）。

**已改的代码**：`net-fix.ps1` 头部注释原文写「`-Deep` 额外做：刷新 DNS 缓存、重置 ARP、重连一次 Wi-Fi、**协议栈重置提示**」——「协议栈重置提示」这句让人以为存在一个真实的协议栈重置动作。已改成：

```
#  -Deep   额外做：刷新 DNS 缓存、清 ARP 缓存、重连一次 Wi-Fi（都立刻生效，不需要重启电脑）。
#  注意：本脚本【任何模式都不会】执行 netsh winsock reset / netsh int ip reset ——
#        那是协议栈被第三方软件写坏时的最后手段，必须重启才生效，属手工应急，永不自动化。
```

**教训（可复用）**：报告里的「未处理项」只应写**真的需要用户动作的事**。把「一个永远不自动执行的应急手段」混进未处理清单，会让人以为机器有病。应急手段应当单独写成「应急手册备查」，不进待办。

**用户想要「不重启就好」时的正确入口**：DeskBox 的 **网络一键修复**（`net-fix.cmd`），全程立刻生效、跑完自打三路自证，不需要重启电脑。

