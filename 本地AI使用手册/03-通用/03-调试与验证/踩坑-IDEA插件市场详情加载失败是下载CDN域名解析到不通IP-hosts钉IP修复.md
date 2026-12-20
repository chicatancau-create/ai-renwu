---
title: "IDEA 插件市场「无法加载插件详情」：IDEA 单 IP 直连落到不通的 CDN IP，hosts 钉住可用 IP 修复"
date: 2026-12-15
domain: common
category: 调试与验证
status: verified
severity: medium
stack: [IntelliJ IDEA, JetBrains Marketplace, JBR, hosts, CloudFront]
tags: [插件市场, 超时, DNS, hosts, JetBrains]
---

# 问题：IDEA 插件市场点开插件弹「无法加载插件…的详情。请稍后再试」，安装失败

## 一句话结论

不是插件不兼容，是 **IDEA（JBR）连不上插件市场**：`idea.log` 里是 `SocketTimeoutException: Connect timed out`。网关 DNS 对 `plugins.jetbrains.com` 和 `downloads.marketplace.jetbrains.com` 轮换返回多组 CloudFront IP，其中 `downloads.marketplace.jetbrains.com` 解析到的 `121.32.254.175` 在本机不通（netstat 里 idea64 对它长期 `SYN_SENT`）；curl 会自己换 IP 所以看着能通，JBR 直连就卡死。修法：在 hosts 把两个域名钉到一个实测可用的 CloudFront IP（本次 `3.160.150.57`），重启 IDEA。

## 触发条件与影响

- 环境：IntelliJ IDEA 2026.3（`D:\JAVA\IntelliJ IDEA 2026.3`，build `IU-263.7307.200`），配置目录 `%APPDATA%\JetBrains\IntelliJIdea2026.3`。
- 现象：插件市场能列出搜索缓存，但点开插件详情一直转圈，点安装弹「无法加载插件…的详情」；`idea.log` 大量 `MarketplaceRequests - Cannot load data from https://plugins.jetbrains.com/...` + `Connect timed out`。
- 市场接口本身正常（curl 查 `pluginManager?action=download&id=com.github.idea-claude-code-gui&build=IU-263.7307.200` 返回 301 到兼容包 `idea-claude-code-gui-0.6.9.zip`）。

## 证据

- `idea.log`：`IdeProxySelector - unable to autodetect proxy settings; using NO_PROXY`（代理配置 `proxy.settings.xml` 只有 `USE_PROXY_PAC=true`，实际直连）。
- netstat：idea64 对 `121.32.254.175:443` 长时间 `SYN_SENT`，对 `13.35.190.100` / `3.160.150.57` 正常 `ESTABLISHED`。
- `nslookup downloads.marketplace.jetbrains.com` → CNAME `d3kdv2x2np28ys.cloudfront.net` → `121.32.254.175`（就是那个不通的 IP）；`plugins.jetbrains.com` 的 A 记录随查询在 `3.173.197.x` / `13.35.190.x` / `3.160.150.x` 间轮换。
- 用 IDEA 自带 JBR 跑最小 `HttpURLConnection` 直连 `plugins.jetbrains.com` 拿到响应（code=400 即已连通）；curl 带 `--resolve` 测 `3.160.150.57` 下载 0.6.9 包 29MB 正常。

## 最小修复

1. 备份 `C:\Windows\System32\drivers\etc\hosts`（本次存到 `03_备份\hosts_20261215_before_jetbrains.bak`）。
2. 管理员权限（`Start-Process pwsh -Verb RunAs` 弹 UAC）追加两行：
   ```
   3.160.150.57 plugins.jetbrains.com
   3.160.150.57 downloads.marketplace.jetbrains.com
   ```
   注意 `Add-Content -Encoding ASCII` 会把中文注释写成 `????`，注释用英文。
3. 重启 IDEA（本次优雅关闭被模态弹窗挡住，`taskkill /F` 后重启）。
4. 验证：`idea.log` 重启后无 `MarketplaceRequests - Cannot load data`；netstat 里 idea64 直连 `3.160.150.57:443` 为 ESTABLISHED；插件已加载（`Loaded custom plugins: ... CC GUI (Claude, Codex and More) (com.github.idea-claude-code-gui, 0.6.9)`）。

## 可复用规则

- 「插件市场加载失败」先看 `idea.log` 是不是 `Connect timed out`/SSL 握手被掐，别先怀疑插件版本。
- 判断「curl 能通但 IDEA 不通」时对比 netstat 里 idea64 的 `SYN_SENT` 目标 IP 与 `nslookup` 的 A 记录：Java 单地址直连不会像 curl 那样换 IP。
- **hosts 修复必须同时覆盖下载域名 `downloads.marketplace.jetbrains.com`**，只钉 `plugins.jetbrains.com` 能看详情但下载安装包仍会卡在 301 跳转后的下载域名。
- 用 env 代理启动 IDEA（`HTTPS_PROXY` 等）也能绕过（实测走 127.0.0.1:42762 成功），但端口随 CC-Haha 会话漂移，不适合当持久修复；hosts 钉 IP 是本次选的最小可回滚方案。
- 兜底：CDN 换 IP 失效时删 hosts 两行，或改系统 DNS（如 223.5.5.5）；插件包可 curl 下 zip 后解压到 `%APPDATA%\JetBrains\IntelliJIdea2026.3\plugins\` 重启生效。

## 关联

- 相关记录：[[踩坑-IDEA里CC-GUI插件保存的Node路径失效-IDE与插件各存一份须同改]]（同插件之前的 node 路径问题；本次重装 0.6.9 后 `claude.code.node.path` 与 `nodejs.xml` 均仍指向 `D:\nodejs-current\node.exe`）
- 相关分类：[[03-通用/03-调试与验证/README|调试与验证]]
