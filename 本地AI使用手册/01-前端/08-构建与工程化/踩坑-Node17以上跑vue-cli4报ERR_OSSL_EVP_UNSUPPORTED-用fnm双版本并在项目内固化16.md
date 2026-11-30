---
title: "Node 17+ 跑 vue-cli 4 / webpack 4 报 ERR_OSSL_EVP_UNSUPPORTED；用 fnm 装双版本并在项目内固化 16"
date: 2026-11-27
domain: frontend
category: 构建与工程化
status: verified
severity: high
stack: [Node.js, fnm, npm, vue-cli, webpack, VSCode, Windows]
tags: [Node版本, fnm, OpenSSL3, MD4, vue-cli4, VSCode, .node-version, terminal.integrated.env.windows]
---

# 问题：`npm run dev` 报 `error:0308010C digital envelope routines::unsupported`

> `needs-review` 表示尚未完成验证；只有复现、定位、修复和验证都完成后，才改为 `verified`。

## 一句话结论

报错根因是 **Node 17 起 OpenSSL 3 把 MD4 归入 legacy provider，webpack 4 / vue-cli 4 的 hash 仍调 MD4**，不是项目代码问题；不要加 `NODE_OPTIONS=--openssl-legacy-provider` 硬扛（webpack4 + 新版 Node 还会撞别的兼容问题），正解是**给这个项目单独固定 Node 16**。本机已改成 fnm 双版本（`16.20.2` + `26.13.1`，default=26，因为 DSH 自己的 `billion-context` 要求 `engines>=20`），并在项目里用 `.node-version` + `.vscode/settings.json` 把 16 固化。

## 触发条件与影响

- 项目或功能：`J:\禁赛\初始框架-双碳管理系统` 下的三个 Vue 2 子工程（`双碳管理系统` name=ljxl、`双碳数据可视化平台` name=web、`双碳招投标网子系统` name=zp），均 `@vue/cli-service` 4.x。
- 环境与版本：原机器 Node **v24.15.0**（npm 11.12.1，MSI 装在 `D:\Node.js\`）；改成 fnm 1.39.0 管理 `v16.20.2`（npm 8.19.4）与 `v26.13.1`（npm 11.20.0）双版本。
- 触发条件：用 Node ≥17 执行 `npm run dev`（= `vue-cli-service serve`）。
- 影响范围：dev server 完全起不来，只有一个 OpenSSL 报错；`npm run build` 同样失败。降级到 16 后 `Compiled successfully`。

## 复现步骤

1. 前置条件：Node ≥17 在 PATH 上；项目依赖已装（`sass@3.32.0` 纯 JS，非 node-sass，不涉及 node-gyp 重编译）。
2. 操作或命令：`node -e "require('crypto').createHash('md4')"`；然后 `npm run dev`。
3. 预期结果：hash 创建成功，dev server 启动。
4. 实际结果：`Error: error:0308010C:digital envelope routines::unsupported`，`code: 'ERR_OSSL_EVP_UNSUPPORTED'`，`npm run dev` 直接退出。

## 证据

同一台机器、同一条命令，只换 node.exe：

```
# Node 26.13.1
D:\nodejs-current\node.exe -e "console.log(require('crypto').createHash('md4').update('a').digest('hex'))"
→ Error: error:0308010C:digital envelope routines::unsupported
  code: 'ERR_OSSL_EVP_UNSUPPORTED'
  Node.js v26.13.1

# Node 16.20.2
D:\fnm\node-versions\v16.20.2\installation\node.exe -e "console.log(require('crypto').createHash('md4').update('a').digest('hex'))"
→ 51b834b7c1ef0b59ea50888fcb39ace2
```

Node 16 下真跑一次 dev（`env:port=8099`、`env:BROWSER=none`，cwd = `J:\禁赛\初始框架-双碳管理系统\初始框架-双碳管理系统\双碳管理系统`）：

```
DONE  Compiled successfully in 35222ms
App running at:
- Local:   http://localhost:8099/
```
端口连通性 `Test-NetConnection` = True。日志 `D:\AI-Tool-State\node-fnm-setup\dev-test-node16.log`。

## 根因分析

- 已确认的根因：Node 17 起内置 OpenSSL 3.0，MD4 属 legacy provider 默认不加载；webpack 4 的 `NormalModule`/`createHash` 仍用 md4 → 抛 `ERR_OSSL_EVP_UNSUPPORTED`。降回 Node 16（OpenSSL 1.1.1）即恢复。
- 排除过的假设：①不是 node-sass 编译失败（项目用纯 JS 的 `sass@3.32.0`，`node_modules` 里 `.node` 原生模块数为 **0**）；②不是依赖没装（`node_modules` 897 个子目录、`@vue/cli-service` 在）；③不是内存/端口/权限问题（换 node 版本即好，其他变量不变）。
- 问题归属：环境或依赖（机器级 Node 版本与项目工具链不匹配）。

## 最小修复

三层一起做，缺一层就会出现「我这边好了、VSCode 里还是报错」：

1. **版本管理换成 fnm**（替代 MSI 版 Node）：
   - `FNM_DIR=D:\fnm`、`FNM_NODE_DIST_MIRROR=https://npmmirror.com/mirrors/node`（用户级环境变量）。
   - `fnm install 16.20.2` / `fnm install 26.13.1`，`fnm default 26.13.1`。
   - `D:\nodejs-current` 做成 → `D:\fnm\aliases\default` 的 junction，作为 PATH 上的稳定入口（`fnm default` 换版本时自动跟随，不用改任何配置里的路径）。
2. **项目内固化 16**：在项目根与三个子工程各写一份 `.node-version`，内容 `16.20.2`（fnm 的 `--use-on-cd` 认它）。
3. **VSCode 集成终端强注入**：每个目录的 `.vscode/settings.json` 写
   ```json
   "terminal.integrated.env.windows": {
     "PATH": "D:\\fnm\\node-versions\\v16.20.2\\installation;${env:PATH}"
   },
   "eslint.runtime": "D:\\fnm\\node-versions\\v16.20.2\\installation\\node.exe",
   "npm.packageManager": "npm"
   ```
   并给 PS 7 与 PS 5.1 两份 profile 都装 fnm 钩子：
   ```powershell
   if (Get-Command fnm -ErrorAction SilentlyContinue) {
     fnm env --fnm-dir "D:\fnm" --use-on-cd --shell powershell | Out-String | Invoke-Expression
     if (Get-Command Set-FnmOnLoad -ErrorAction SilentlyContinue) { Set-FnmOnLoad }
   }
   ```

不影响接口与数据；只改本机工具链与 VSCode 工作区配置。

**为什么不能只靠 `--use-on-cd`**：fnm 的自动切换只在 `cd` 时触发，而 VSCode 是**直接以项目目录为 cwd 启动终端**，不会执行 `cd`，于是终端停在 default（26）→ 用户还是会看到同一个报错。必须额外调 `Set-FnmOnLoad`（它无条件检测 `.nvmrc`/`.node-version`/`package.json` 并 `fnm use --silent-if-unchanged`）。

**为什么 fnm 命令要显式带 `--fnm-dir`**：某些终端进程（尤其从 GUI 继承环境块的）读不到用户级 `FNM_DIR`，fnm 会回落到默认目录而报 `error: Requested version v16.20.2 is not currently installed`；显式传参才稳。

## 验证记录

- [x] 格式化或静态检查：不涉及（仅配置与手册文本）。
- [x] 类型检查或编译：`npm run dev` 在 Node 16 下 `DONE Compiled successfully in 35222ms`。
- [x] 单元、集成或端到端测试：模拟 VSCode 集成终端真起新进程（cwd=项目根、PATH 前置 16 目录）——pwsh 7 与 PowerShell 5.1 两条都返回 `v16.20.2` / `8.19.4`，stderr 有 `Using Node v16.20.2`；日志 `D:\AI-Tool-State\node-fnm-setup\e2e-ps7.log`、`e2e-ps5.log`。
- [x] 构建：dev server 起在 8099，`Test-NetConnection -Port 8099` = True；测完 kill（PID 20688/48684）并确认端口释放。
- [x] 启动或手动回归：MD4 正反例各测一次（见「证据」）；`fnm list --fnm-dir D:\fnm` = `v16.20.2` / `v26.13.1 default` / `system`。

## 可复用规则

- 见到 `ERR_OSSL_EVP_UNSUPPORTED` / `error:0308010C` 先查工具链版本，**不要**改业务代码；`vue-cli 4`、`webpack 4`、`create-react-app 4` 一律按「需要 Node ≤16」处理。
- 判断「到底哪版 Node 能跑」用一行负例：`node -e "require('crypto').createHash('md4')"`，成功=能用旧 webpack，抛 0308010C=必须降级。
- 只写 `.node-version` 不够：VSCode 集成终端不 `cd`，必须配 `terminal.integrated.env.windows` 前置 PATH，并让 profile 主动调 `Set-FnmOnLoad`。
- 机器级默认版本要照顾**本机其它常驻工具**：本次 default 不能降到 16，因为 DSH 的 `billion-context` 声明 `engines>=20` 且内置 `sharp` 原生模块（`sharp-win32-x64-0.35.5.node`）。项目级固定版本、机器级保持新版，才是可长期维护的形态。

## 适用范围与不适用范围

- 适用：Windows + fnm（或 nvm-windows 同理）+ Vue 2 / webpack 4 系老项目的多版本共存；VSCode 集成终端。
- 不适用：Webpack 5 / Vite 新项目（它们不调 MD4，无需降级）；需要 Node ≥18 原生模块（`sharp`、`better-sqlite3` 等）的项目不能整体降到 16——那类要单独升 webpack，不要动 Node。

## 剩余风险

- 若将来重装或升级 vue-cli 到 5 / webpack 5，这套 16 的固化就成了负担，需要同步清掉 `.node-version` 与 `.vscode` 里的 PATH 前缀。
- `.vscode/settings.json` 里写的是**绝对路径** `D:\fnm\node-versions\v16.20.2\installation`，若以后 `fnm uninstall 16.20.2` 或改 `FNM_DIR`，这些配置会静默失效（终端里 node 变回 default 版）。升级 16 小版本时要同步改这三处路径。
- PS 5.1 的 profile 必须是 **UTF-8 带 BOM**、PS 7 的是 UTF-8 无 BOM，写错会中文乱码（另见 `03-通用/04-工程规范与安全/踩坑-PowerShell5.1读无BOM的UTF8脚本中文变乱码.md`）。

## 关联

- 相关记录：`03-通用/04-工程规范与安全/踩坑-卸载MSI版Node24后npm包装器死链与全局前缀丢失.md`（同一轮改造里卸载 24 的连带故障）、`踩坑-npm-install不跑electron-postinstall且改主进程须重启-Electron.md`（同样属「退出码 0 不代表真装好」类）。
- 相关分类：`01-前端/08-构建与工程化`、`03-通用/04-工程规范与安全`。
- 相关代码、命令或文档：项目 `package.json`（`@vue/cli-service@4.4.6`、`sass@3.32.0`）、`vue.config.js`；`fnm env --use-on-cd --shell powershell`；本项目验证日志在 `D:\AI-Tool-State\node-fnm-setup\`。
