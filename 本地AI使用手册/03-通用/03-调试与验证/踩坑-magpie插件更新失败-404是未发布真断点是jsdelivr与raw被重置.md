---
title: "magpie 插件更新失败：npmmirror 404 是「未发布」，真断点是 cdn.jsdelivr.net 与 raw.githubusercontent.com 被重置"
date: 2026-12-12
domain: common
category: 调试与验证
status: verified
severity: medium
stack: [magpie, bun, jsdelivr, npm, github]
tags: [magpie, 插件更新, ECONNRESET, 镜像, CDN, 国内网络]
---

# 问题：magpie 点「全部更新」三个社区插件装不上

> 状态 `verified` 的范围仅限「根因定位 + 可用下载节点实测」；**修复动作本身未执行**，见「剩余风险」。

## 一句话结论

不是包不存在，也不是镜像站挂了：magpie 的下载链是「npmmirror → cdn.jsdelivr.net → raw.githubusercontent.com」，前者的 404 是这些包**没发布到 npm**（正常回落），真正的断点是本机网络把后两跳 CDN 连接重置了；换到可达的 jsdelivr 节点（`fastly`/`gcore`/`testingcf`/`jsd.onmicrosoft.cn`）或 `gh-proxy.com` 就能取到同一份 tgz。

## 触发条件与影响

- 项目或功能：magpie（`D:\magpie\magpie.exe`）插件页「全部更新」/ `magpie plugin update`
- 环境与版本：Windows 11，magpie 内置 bun 安装器；设置 `chinaMirror=true`（npm 源 = `registry.npmmirror.com`）
- 触发条件：更新三个只发布在社区仓库 `dist` 分支、未发布到 npm 的插件
  - `@magpie-community/opencode-raccoon-auth` 0.1.27 → 0.1.29
  - `@magpie-community/opencode-doubao-work-auth` 0.1.25 → 0.1.26
  - `@magpie-community/opencode-autoclaw-auth` 0.2.40 → 0.2.41
- 影响范围：这三个插件无法更新；已发布到 npm 的插件（workbuddy / qoder / trae）不受影响，能正常更新

## 复现步骤

1. 前置条件：`magpie plugin registry` 显示 `https://registry.npmmirror.com (the 国内镜像 switch on the Plugins page)`
2. 操作或命令：插件页点「全部更新」，或 `magpie plugin update`
3. 预期结果：三个插件升到目标版本
4. 实际结果：`bun add` 失败，报错链见下

## 证据

失败链（实测顺序）：

```
magpie plugin update
  → bun add @magpie-community/opencode-raccoon-auth@0.1.29
      → ① registry.npmmirror.com/@magpie-community%2f...  → 404（21 字节 JSON）
      → ② cdn.jsdelivr.net/gh/magpie-community/plugins@dist/tgz/...  → 连接被强制关闭
           (wsarecv: An existing connection was forcibly closed by the remote host)
      → ③ raw.githubusercontent.com/magpie-community/plugins/dist/tgz/...  → 同样被关
  → 失败
```

连通性对照（同一时段实测）：

| 检查 | 结果 | 判定 |
|---|---|---|
| `registry.npmmirror.com/<包>` | 404、21B | 正常「未发布」，非网络故障 |
| `registry.npmjs.org/<三个包>` | 404；workbuddy/qoder/trae 为 200 | 三包 npm 官方也没有 |
| `cdn.jsdelivr.net` 直连（curl / Node fetch / `--resolve` 到 Fastly IP） | exit 35 / `CRYPT_E_REVOCATION_OFFLINE` / `ECONNRESET`，0.1–0.6 秒即断 | 复现故障；换 IP 无效 |
| `raw.githubusercontent.com` 直连 | `ECONNRESET` / exit 35 | 同样被断 |
| `github.com`、`registry.npmjs.org`、`baidu.com` 直连 | 200 | 不是全机断网 |
| `fastly.jsdelivr.net` / `gcore.jsdelivr.net` / `testingcf.jsdelivr.net` / `jsd.onmicrosoft.cn` | 均 200、52810B | 可用 |
| `gh-proxy.com/https://raw.githubusercontent.com/...` | 200、52810B、1.08s | 可用 |
| `ghfast.top` / `ghproxy.net` / `gh.llkk.cc` / `ghproxy.cc` | 超时或 000 | 已排除 |
| GitHub API `git/trees/<dist分支sha>?recursive=1` | 三包目标版本 tgz 均在 | 文件真实存在 |
| 下载的 tgz 解包读 `package.json` | 版本 0.1.29，结构正常 | 包有效 |

magpie 日志旁证：

- `plugin: host starts with no proxy` —— 插件宿主**不走系统代理**；日志里 `read tcp <内网IP>:<端口>->104.16.179.112:443`、`->185.199.108.133:443` 是直连 CDN 后被重置。
- 系统代理 `ProxyEnable=0`，`ProxyServer` 残留 `127.0.0.1:7890`（该端口未监听）；`127.0.0.1:57145` 是 Claude Code Haha 自身端口，**不是**可给 magpie 用的通用代理。
- 日志另有 `waits until no request has gone through the plugins for 1h0m0s`：那是「更新要重启插件宿主、故等空闲」的排队逻辑，与下载失败无关，别混淆。

## 根因分析

- 已确认的根因：①三个包未发布到 npm，npmmirror 404 是业务性未命中，magpie 设计上会回落到社区仓库 `dist` 分支 tgz；②回落的两个 CDN 域名在本机网络被对端强制关闭（TLS/连接层断），与包无关。
- 排除过的假设：镜像站宕机（否，21 字节 404 是正常响应）；关国内镜像就好（否，npm 官方同样 404）；改 hosts 指 Fastly IP（否，`--resolve` 实测仍断，须换**域名**）；`127.0.0.1:57145` 当代理（否，那是 cc-haha 自身端口）。
- 问题归属：环境或依赖（本机到特定 CDN 线路不通）

## 最小修复

三条候选，**均未实际执行**：

1. **手工取包再装**（副作用最小、最确定）：用可达节点下载 tgz，再本地安装。
   ```bash
   curl -4 -s -o pkg.tgz -w "%{http_code} %{size_download}B\n" \
     "https://fastly.jsdelivr.net/gh/magpie-community/plugins@dist/tgz/<文件名>.tgz"
   magpie plugin add ./pkg.tgz
   ```
   代价：插件 spec 会从 `@latest` 变成文件路径，需确认是否接受。
2. **改 GitHub 镜像**：把 `MAGPIE_GITHUB_MIRROR` 指向实测可达的镜像（`gh-proxy.com` 已验证 200），重启 magpie 后重试。
3. **关国内镜像**（`chinaMirror=false`）：改用 `registry.npmjs.org`，但对这三个包无效（npm 官方也 404），只解决 workbuddy/qoder/trae 一类已发布包。

## 验证记录

- [x] 网络连通性：npmmirror / npm 官方 / jsdelivr 各节点 / gh-proxy 均实测（见证据表）
- [x] 文件真实性：GitHub API 列 dist 分支树 + 下载 tgz 解包核对版本
- [ ] 实际修复安装：未执行
- [ ] `MAGPIE_GITHUB_MIRROR` 改值后是否真走镜像：未验证

## 可复用规则

- 遇到 `registry.npmmirror.com ... 404` 别急着当镜像站挂了：先同时查 `registry.npmjs.org`，**两者都 404 才算「未发布」**，属业务性未命中。
- 判 CDN 线路好坏：`curl` 在 Windows 上会因 schannel 吊销检查报 `CRYPT_E_REVOCATION_OFFLINE`，常与真实连通性混在一起；**必须用 Node `fetch` 交叉验证**（本次 Node 给出更干净的 `ECONNRESET`）。
- 某 CDN 域名被重置时，**换域名**（`fastly`/`gcore`/`testingcf`/`jsd.onmicrosoft.cn`）而不是换同域名 IP；`--resolve` 换 IP 实测无效。
- magpie 相关可配置项：`MAGPIE_GITHUB_MIRROR`（默认 `https://gh-proxy.com`）、`MAGPIE_NPM_REGISTRY`、`MAGPIE_MIRRORS`；设置项 `chinaMirror`、`npmRegistry`。已装插件与源用 `magpie plugin list` / `magpie plugin registry` 查。

## 适用范围与不适用范围

- 适用：magpie 更新社区仓库插件时报 jsdelivr / raw 连接被重置；其他工具同样走「jsdelivr → raw」回落链被墙的场景可借鉴。
- 不适用：已发布到 npm 的包（关国内镜像即可）；与本机网络无关的上游服务故障。

## 剩余风险

- 手工安装 tgz 后插件能否正常加载、登录态是否保留：未验证。
- `MAGPIE_GITHUB_MIRROR` 改值后 magpie 的 tgz 下载是否真的走该镜像：需重启后复测。
- 上述 CDN 可达性是**某一时刻**的实测结果，线路随时可能变化，执行前应重新探测。

## 关联

- 相关记录：归档报告 `01_任务归档/2026-12-12_magpie插件更新失败排查/01_报告/2026-12-12_magpie插件更新失败排查.md`
- 相关分类：`03-通用/03-调试与验证`
- 相关代码、命令或文档：magpie 程序 `D:\magpie\magpie.exe`；插件工程 `C:\Users\<已脱敏>\.config\magpie\plugins\package.json`、`bun.lock`；更新状态 `plugin-updates.json`；日志 `%LOCALAPPDATA%\magpie\logs\app.log`
