---
title: "踩坑-cc-haha手机外出连接失败查固定域名Token与通用设置代理"
date: 2026-12-20
domain: common
category: "03-通用/03-调试与验证"
status: needs-review
severity: medium
stack: [cc-haha, Electron, Cloudflare Tunnel]
tags: [cc-haha, 手机连接, Cloudflare, Tunnel, 固定域名, 代理]
---

# 踩坑：cc-haha 手机外出连接「连接失败」与「代理连接失败」

> `needs-review`：配置步骤来自应用界面与 `app.asar` 文案核对；代理报错的根因来自进程/端口只读核查与推断，尚未在用户改完代理后实测连接成功。

## 一句话结论

cc-haha「设置 → 手机连接 → 外出连接」两种方式：**快速连接**不需要账号和域名（地址每次重连会变）；**固定域名**需要自己拥有并托管到 Cloudflare 的域名 + 隧道 Token + Published application 路由（Service URL 填界面显示的 `http://127.0.0.1:<本机端口>`，http 开头、不加路径）。固定域名页报「请检查本机端口…核对 Tunnel Token 和 Cloudflare Service URL」= Token 为空或 Service URL 不对；快速连接报「代理连接失败。请检查“设置 → 通用”中的网络代理」= 通用设置里保存的网络代理指向了一个没运行的本地代理。

## 触发条件与影响

- 项目或功能：cc-haha 手机外出连接（Cloudflare 外出连接）
- 环境与版本：cc-haha 桌面版 v0.9.6（Electron，`D:\Claude Code Haha`）
- 触发条件：在「手机连接 → 外出连接」开启连接
- 影响范围：手机在外网访问本机；不影响局域网同一 Wi-Fi 直连（P2P）

## 复现步骤

1. 前置条件：桌面端已安装并登录；手机装 cc-haha App；如需代理，本地代理软件在运行
2. 操作或命令：
   - 固定域名：选「固定域名」但 Tunnel Token 留空 → 点开启连接
   - 快速连接：选「快速连接」点开启连接，而「设置 → 通用」保存的网络代理不可达
3. 预期结果：出现二维码（5 分钟内有效、一次性）
4. 实际结果：分别报「连接失败 / 请检查本机端口；固定域名模式还需核对 Tunnel Token 和 Cloudflare Service URL」和「代理连接失败。请检查“设置 → 通用”中的网络代理，然后重试。」

## 证据

- `app.asar` 文案：`publicAccess.namedStepAccount / namedStepCreate / namedStepToken / namedStepRoute`、`publicAccess.proxyHint`（「Cloudflare 连接使用“设置 → 通用”中保存的网络代理。修改后重新开启连接」）、`publicAccess.proxyError`、`publicAccess.routeMissingError`、`publicAccess.tokenRejectedError`
- 本机状态文件 `E:\cc-haha\cc-haha\public-access\public-access-private.json`：`mode: "quick"`、`tunnelToken: ""`、`localPort: <本机端口，已脱敏>`、`autoStart: true`、`p2pEnabled: true`、`keepAwake: true`
- 已配对设备 `E:\cc-haha\cc-haha\public-access-devices.json`：1 台 `cc-haha App · android`
- 报「代理连接失败」时：无代理客户端进程（clash / verge / v2ray / sing-box / mihomo），7890、7897、1080、10808、10809、33210、7891 端口均无监听

## 根因分析

- 已确认的根因：固定域名模式 Token 为空（也没在 Cloudflare 建隧道）；代理报错是通用设置保存的网络代理不可达（推断：指向未运行的本地代理）
- 排除过的假设：不是本机端口被改；不是设备未配对（已有 1 台 android 已配对）
- 问题归属：环境或配置

## 最小修复

- 快速连接：① 先启动代理软件再点「开启连接」；或 ② 「设置 → 通用」把网络代理改为不使用/跟随系统，保存后回手机连接页**重新**点「开启连接」。
- 固定域名：按界面四步——Cloudflare 添加域名 → Networking → Tunnels → Create a tunnel（Cloudflared）复制安装命令或 `eyJ` 开头的 Token（不用在终端运行，cc-haha 自带 cloudflared）→ 粘到 Tunnel Token 点开启连接 → Cloudflare 隧道页 Continue 添加 Published application，Service URL 填 `http://127.0.0.1:<本机端口>` → 出二维码手机扫码 + 桌面允许配对。

## 验证记录

- [x] 应用文案与界面四步核对（只读 `app.asar`）
- [x] 本机配置与代理进程/端口只读核查
- [ ] 改代理后实际连接成功（未执行）
- [ ] 扫码配对（未执行）

## 可复用规则

- cc-haha 外出连接报「代理连接失败」先查「设置 → 通用」的网络代理是否可达（本地代理软件是否在跑、端口是否监听）；改代理后必须重新开启连接。
- 固定域名不可用先确认有托管在 Cloudflare 的域名；没域名只能快速连接。
- 「Cloudflare 拒绝了这个 Tunnel Token」= 复制了别的隧道或 Token 已轮换，回隧道页重新复制命令；「这条隧道的路由还没有转到 …」= 没加 Published application 或 Service URL 填错/加路径。
- 页面上的「直连已就绪」（P2P）是局域网直连，与 Cloudflare 外出连接是两回事。

## 适用范围与不适用范围

- 适用：cc-haha 桌面版 v0.9.x 的「手机连接 → 外出连接」
- 不适用：同一 Wi-Fi 的局域网直连；其他远程访问工具

## 剩余风险

- 未实测改代理后连接是否成功；代理报错根因为推断
- 界面文案/步骤由应用版本决定，升级后可能变化

## 关联

- 相关分类：[[03-通用/03-调试与验证/README|调试与验证]]
- 归档：`01_任务归档\2026-12-20_cc-haha手机连接外出配置讲解\01_报告\2026-12-20_cc-haha手机连接外出配置讲解.md`
