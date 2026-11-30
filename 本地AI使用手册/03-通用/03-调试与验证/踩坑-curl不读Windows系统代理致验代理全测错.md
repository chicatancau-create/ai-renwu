---
title: "curl 不读 Windows 系统代理，用它验『关 VPN 是否断网』会全部测错"
date: 2026-11-28
domain: common
category: 03-通用/03-调试与验证
status: verified
severity: high
stack: ["Windows 11", "curl.exe", "WinINET", ".NET WebRequest", "PowerShell 5.1", "FlClash"]
tags: ["代理", "系统代理", "curl", "WinINET", "网络诊断", "验证方法", "假阳性"]
---

# 问题：curl 不读 Windows 系统代理，用它验「关 VPN 是否断网」会全部测错

## 一句话结论

**`curl.exe` 完全不读 Windows 系统代理（WinINET / IE 设置），只认 `HTTP_PROXY` / `HTTPS_PROXY` / `ALL_PROXY` 环境变量。** 用「不带 `-x` 的 curl」去验「系统代理是否生效」，测出来的永远是直连结果 —— 境外站 000、国内站 200，看起来像「代理没生效」，实际上 curl 根本没走代理。验系统代理只能用 WinINET 系（IE/Chrome/Edge/Electron/QQ/微信）或 .NET `WebRequest.DefaultWebProxy`。

## 触发条件与影响

- 触发：任何「改系统代理 → 用 curl 验证 → 判断网络是否恢复」的排查流程。
- 影响：**验证结论完全反了**。本机会表现为「明明代理正常却报系统代理不通」，或反过来「明明代理悬空却报一切正常」。
- 本机实际踩到：2026-11-28 排查「关 FlClash 就全机断网」，用 curl 自证了十几轮，全部无效，直到发现工具选错。

## 复现步骤

1. 开 FlClash，让系统代理指向 `127.0.0.1:7890`（`ProxyEnable=1`）。
2. 确认环境变量为空：`$env:HTTP_PROXY; $env:HTTPS_PROXY; $env:ALL_PROXY` 全空。
3. 跑三种测法。

## 证据

同一刻、同一台机器、同一个 URL，三者结果不一致：

| 测法 | 命令 / 代码 | google/generate_204 |
|---|---|---|
| curl 不带 `-x` | `curl.exe -s -o NUL -w '%{http_code}' https://www.google.com/generate_204` | **000**（超时） |
| curl 带 `-x` | 同上 + `-x http://127.0.0.1:7890` | **204** |
| .NET 走系统代理 | `[System.Net.WebRequest]::Create($u).GetResponse()`（**不赋值 Proxy**） | **204** |

`curl -v` 直接暴露了它在直连：

```
* Host www.google.com:443 was resolved.
* IPv6: 2001::1
* IPv4: 31.13.92.37
*   Trying [2001::1]:443...
*   Trying 31.13.92.37:443...
* Connection timed out after 8013 milliseconds
```

解析到的是污染 IP `31.13.92.37`，然后直接连 443 —— 全程没碰 7890。

**死端口对照（决定性，2026-11-28 14:49 实测）**：把 `ProxyServer` 改指向 `127.0.0.1:59999`（无人监听）：

| 测法 | baidu 结果 |
|---|---|
| .NET 走系统代理 | **000**（`Via=http://127.0.0.1:59999/`）|
| curl 不带 `-x` | **200** |
| curl `--noproxy '*'` | **200** |

curl 在系统代理指向死端口时依然 200，铁证它没读系统代理。而 .NET 立刻 000 —— 这正是「关 VPN 后浏览器/QQ/微信全断」的真实机制。

## 根因分析

- `curl.exe` 是 libcurl，Windows 版**不含 WinINET 后端**，只有环境变量代理和 `-x` 命令行代理两条路子。
- Windows 的「系统代理」是 WinINET 的注册表设置（`HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings` 的 `ProxyEnable` / `ProxyServer`），只有 WinINET 系进程会读。
- 所以「用 curl 验系统代理」这个想法从根上就不成立，跟 URL、超时、DNS 都无关。

### 附带踩到的第二个坑：`$req.Proxy = $null` 是「禁用代理」

```powershell
$r = [System.Net.WebRequest]::Create($u)
$r.Proxy = $null      # ← 错！这等于「不要代理」，不是「用系统默认代理」
$r.GetResponse()      # 结果：直连境外站超时 → 误判「系统代理不通」
```

正确写法是**完全不赋值**，让它走 `[System.Net.WebRequest]::DefaultWebProxy`（即 IE 设置）：

```powershell
$r = [System.Net.WebRequest]::Create($u)
# 不写 $r.Proxy，什么都不做
$r.Timeout = 20000
$resp = $r.GetResponse()
```

要显式指定代理才写 `$r.Proxy = New-Object System.Net.WebProxy('http://127.0.0.1:7890')`；要显式禁用才写 `$r.Proxy = [System.Net.GlobalProxySelection]::GetEmptyWebProxy()`。

## 最小修复

在共享库 `D:\AI-Tool-State\net-tools\_lib.ps1` 新增 `Test-SystemProxy`，返回 `@{ Code; Ms; Via }`：

```powershell
function Test-SystemProxy([string]$url, [int]$timeoutSec = 15) {
    $r = @{ Code = '000'; Ms = 0; Via = '' }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $req = [System.Net.WebRequest]::Create($url)
        $req.Timeout = $timeoutSec * 1000
        try { $r.Via = [string]$req.Proxy.GetProxy($req.RequestUri) } catch { $r.Via = '?' }
        $resp = $req.GetResponse()
        $r.Code = [string][int]$resp.StatusCode
        $resp.Close()
    } catch {
        $ex = $_.Exception
        while ($ex.InnerException) { $ex = $ex.InnerException }
        $r.Code = '000'
    }
    $sw.Stop()
    $r.Ms = [int]$sw.ElapsedMilliseconds
    return $r
}
```

`Via` 字段很关键：它直接告诉你这次请求**实际走了哪个代理**。`Via=http://127.0.0.1:7890/` 说明系统代理生效；`Via=https://www.baidu.com/` 说明走了直连（目标自身即代理终点）；`Via=http://127.0.0.1:59999/` 说明开关指向死端口。

四个脚本已全部接入：`net-check` 第 3 节、`vpn-on` 第 7 节、`vpn-off` 第 6 节、`net-fix` 第 10 节。

## 验证记录

- [x] 三方对照（curl 无 -x / curl 有 -x / .NET 系统代理）= 000 / 204 / 204（2026-11-28 14:47）。
- [x] 死端口对照 = 000 / 200 / 200（2026-11-28 14:49），与前一版结论相反，坐实 curl 不读系统代理。
- [x] `Test-SystemProxy` 实测：google 204 `Via=http://127.0.0.1:7890/` 897ms；baidu 200 `Via=http://127.0.0.1:7890/` 178ms。
- [x] 四个脚本接入后全部实跑通过：`net-check` 输出「系统代理真生效：WinINET 走 http://127.0.0.1:7890/ -> HTTP 204（3085ms）」；`vpn-on` 结论「VPN 已开启，系统代理真生效」；`vpn-off` 结论「已安全关闭…程序读系统代理走直连正常」；`net-fix` 结论「系统代理真生效」。

## 可复用规则

1. **验 Windows 系统代理，永远不用 curl。** 用 .NET `WebRequest`（不赋值 Proxy）或 `Invoke-WebRequest`（PS 5.1 默认读 IE 设置）。
2. **curl 只在两种场合用**：显式 `-x` 指定代理测「这个代理链路通不通」；`--noproxy '*'` 测「直连通不通」。**永远不要用「不带参数的 curl」去推断系统代理状态。**
3. **`$req.Proxy = $null` 是禁用代理**，不是用系统代理。要系统代理就别碰 `Proxy` 属性。
4. **验证结论必须是「两路对照」**：一路显式指定（证明链路），一路走系统默认（证明程序体感），两者不一致恰恰是最有价值的信号 —— 说明配置层和实际生效层脱节。
5. 判断「某程序连不上网」时，先问「它读不读系统代理」：读的（浏览器/Electron/QQ/微信/.NET）看 `ProxyEnable`；不读的（curl/多数 CLI/Go 程序）看环境变量。

## 适用范围与不适用范围

- 适用：Windows 上一切「系统代理」相关的排查与脚本自证。
- 不适用：Git Bash / WSL 里的 curl（可能继承了别的代理环境）、配置了 `HTTP_PROXY` 环境变量的场景、走 TUN 虚拟网卡的模式（TUN 在网络层接管，与系统代理开关无关）。

## 剩余风险

- TUN 模式下 `Test-SystemProxy` 的结果不代表链路状态，脚本里已对 TUN 做跳过分支。
- 若某程序自带代理配置（如 git 的 `http.proxy`），系统代理改了也不影响它，需单独查。

## 关联

- 相关分类：`03-通用/03-调试与验证`
- 相关记录：[[修复-FlClash关闭后悬空系统代理的常驻守卫与自动运行]]、[[工具-网络工具箱四脚本与DeskBox图标入口]]、[[工具-网络一键修复v2与安全关闭VPN脚本]]
- 相关代码：`D:\AI-Tool-State\net-tools\_lib.ps1` 的 `Test-SystemProxy` 与 `Test-Http`
