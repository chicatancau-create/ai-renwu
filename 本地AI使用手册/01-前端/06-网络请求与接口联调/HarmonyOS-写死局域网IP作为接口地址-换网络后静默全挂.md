---
title: "HarmonyOS 接口地址写死局域网 IP——换网络后请求静默全挂"
date: 2026-11-27
domain: frontend
category: 06-网络请求与接口联调
status: verified
severity: high
stack: [HarmonyOS, ArkTS, NetworkKit, Express, PowerShell]
tags: [局域网IP, SERVER_URL, 静默失败, 构建绿但跑不通, 换网络]
---

# 问题：HarmonyOS 接口地址写死局域网 IP——换网络后请求静默全挂

## 一句话结论

App 里用 `const SERVER_URL = 'http://<电脑局域网IP>:3000'` 写死接口地址，一旦电脑换了网络或 DHCP 重新分配，IP 就变了，App 侧表现是**列表空白 / 图片空白、无报错**，而 hvigor 构建依旧 `BUILD SUCCESSFUL`——编译绿灯和能跑通是两件事，必须单独验证接口可达。

## 触发条件与影响

- 项目或功能：Harmony/ShoppingMallApp、Harmony/heimayeyue（同一后端 `shopmall-api-v2-master`，端口 3000）
- 环境与版本：DevEco Studio 26.0.0；后端 Express5，监听 `0.0.0.0:3000`
- 触发条件：写死局域网 IP 后，宿主机网络环境变化（换 Wi-Fi/插网线/路由器重启）导致 IP 变化
- 影响范围：所有网络请求和网络图片全挂，UI 只剩标题、轮播、宫格等本地数据；无异常提示（`err` 为空时不会走 `console.error`）

## 证据

2026-11-26 → 2026-11-27 跨夜实测（同一份代码、同一个后端进程 PID 43132 未重启）：

```
# 前一夜可用，App 内写死 10.149.175.18
Invoke-WebRequest http://127.0.0.1:3000/api/products/featured?limit=2   -> 200
Invoke-WebRequest http://10.149.175.18:3000/api/products/featured?limit=2 -> DOWN（无响应）

# 当前网卡实测
Get-NetIPAddress -AddressFamily IPv4
  192.168.113.52  以太网 5  Dhcp     <- 电脑当前唯一物理网卡地址，原 WLAN 10.149.175.18 已不存在

Invoke-WebRequest http://192.168.113.52:3000/api/products/featured?limit=2 -> 200（len 935）
# 服务只监听本机回环时局域网地址会 DOWN；本例 0.0.0.0 监听，改 IP 后立即恢复
```

构建侧同时为绿：`hvigor BUILD SUCCESSFUL in 6 s 870 ms`，说明编译器完全看不出这个问题。

## 根因分析

- 已确认的根因：`SERVER_URL` 是编译期常量，写死某个「当时那台电脑在那个网络下」的局域网 IP；IP 由 DHCP 分配，换网络即失效。
- 排除过的假设：后端进程挂了（`127.0.0.1` 一直 200，PID 未变）；防火墙拦截（node 已有 Inbound Allow 规则，Private+Public）；代码/权限错误（`ohos.permission.INTERNET` 已声明，编译无错）。
- 问题归属：配置写死 + 运行环境变化。

## 最小修复

只改一行常量，别动请求逻辑：

```typescript
// 换网络后把这里的 IP 改成电脑当前的局域网 IP
const SERVER_URL: string = 'http://192.168.113.52:3000';
```

改完必须重新构建（常量参与编译）：

```powershell
$env:DEVECO_SDK_HOME='D:\DevEco Studio\sdk'
& 'D:\DevEco Studio\tools\node\node.exe' 'D:\DevEco Studio\tools\hvigor\bin\hvigorw.js' assembleHap --mode module -p product=default -p buildMode=debug --no-daemon
```

## 验证记录

- [x] 旧 IP 复现 DOWN、新 IP 200：同一后端进程，仅网络变化
- [x] 改常量后 `BUILD SUCCESSFUL`
- [x] 模拟 App 全链路：`/api/products/featured?limit=8` 返回 code=200 / 8 条数据；拼 `SERVER_URL + images.split(',')[0]` 后 8 张图全部 200 image/jpeg
- [ ] 模拟器/真机画面验证：未跑（本机无签名证书 `~\.ohos` 不存在，unsigned hap 装不上）

## 可复用规则

1. 排查「网络数据不显示但没报错」，先 `Invoke-WebRequest`（或 curl）测**代码里写死的那串 URL**，再测 `127.0.0.1`；两者不一致就是 IP 变了。
2. 判断当前 IP 用 `Get-NetIPAddress -AddressFamily IPv4`，别信旧文档里的地址；本机 IP 属易变项。
3. 局域网 IP 只适合「同一网络下临时联调」。长期方案：写进一个单独的配置常量文件、或用 `@ohos.net.connection` 动态取网关/配置域名，避免散落在页面里。
4. `BUILD SUCCESSFUL` 只证明能编译，不证明能联网；网络类改动必须补一条真实 HTTP 请求验证。

## 适用范围与不适用范围

- 适用：HarmonyOS / 任何前端 App 用局域网 IP 联调本机后端
- 不适用：已用域名或云端地址的项目；后端只监听 `127.0.0.1` 时改 IP 也无效（需监听 `0.0.0.0`）

## 剩余风险

- DHCP 保留地址、路由器重启、切换有线/无线都会再次改变 IP，本修复不是永久解
- 未上机验证，模拟器/真机的实际渲染效果仍未确认

## 关联

- 相关记录：[[01-前端/06-网络请求与接口联调/HarmonyOS-网络图片不显示-缺INTERNET权限静默失败]]（同款「静默失败」，那条是权限、这条是地址）
- 相关分类：03-通用/03-调试与验证
- 相关代码：`Harmony/ShoppingMallApp/entry/src/main/ets/pages/home/Index.ets`（`SERVER_URL` 常量）、`Harmony/shopmall-api-v2-master/app.js`（端口 3000）
