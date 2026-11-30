---
title: "卸载 MSI 版 Node 24 后 npm/npx 全部失效：D:\node-global 包装器死链 + npm 全局前缀丢失"
date: 2026-11-27
domain: common
category: 工程规范与安全
status: verified
severity: high
stack: [Node.js, npm, fnm, MSI, PowerShell, Windows]
tags: [卸载残留, 死链, npm前缀, 包装器, PATH, 计划任务, 提权卸载]
---

# 问题：卸载 Node 24 后 `npm -v` 报找不到 npm-cli.js、`npm ls -g` 全局包全空

> `needs-review` 表示尚未完成验证；只有复现、定位、修复和验证都完成后，才改为 `verified`。

## 一句话结论

MSI 卸载 Node 会把**整个安装目录连同自定义前缀一起删**，但两个「影子副本」不会跟着走：①手工改过的 `D:\node-global\{npm,npx,corepack}` 包装器里硬编码的 `D:\Node.js\...`；②原 `D:\Node.js\node_modules\npm\npmrc` 里的 `prefix=${APPDATA}\npm`。前者导致 npm/npx 启动即崩，后者导致 `npm ls -g` 认为全局包目录变成了新的 node 目录（5 个全局 CLI 全部"失踪"）。**一处卸载动作要同时改这 6 个包装器 + 1 个用户级 `.npmrc` + 1 个计划任务，否则卸载当天就坏。**

## 触发条件与影响

- 项目或功能：任何用非默认前缀（本例 `D:\node-global`）装过 npm，且曾手工改过该目录下 `.cmd`/`.ps1` 包装器的机器。
- 环境与版本：Windows 11 + MSI 版 Node **v24.15.0**（装在 `D:\Node.js\`）→ 改用 fnm 管理 `16.20.2` / `26.13.1`。
- 触发条件：`MsiExec.exe /X{943F6D8C-08E2-4F54-8E3D-623E82DC6BF0}` 卸载完成后，在新的 26 环境里跑 `npm -v` 或 `npm ls -g`。
- 影响范围：npm、npx、corepack 三个命令全部不可用；`npm ls -g --depth=0` 返回空（不是报错，是静默"没有全局包"），`codex`/`claude`/`nrm`/`tokentracker`/`pi` 五个全局 CLI 的 shim 也就跑不起来。

## 复现步骤

1. 前置条件：MSI 版 Node 装在 `D:\Node.js`；`D:\node-global\npm.cmd` 是手工改过的包装器（内含 `SET "_nodedir=D:\Node.js"` 与 `SET "_cli=D:\Node.js\node_modules\npm\bin\npm-cli.js"`）。
2. 操作或命令：提权跑 `MsiExec.exe /X{...} /qn /norestart`，然后用新 Node 跑 `D:\node-global\npm.cmd -v`、`npm ls -g --depth=0`。
3. 预期结果：npm 正常报版本，全局包列表照旧。
4. 实际结果：包装器走进 `IF EXIST "%_nodedir%\node.exe"` 的 else 分支（`_prog=node` 回退成功）但 `_cli` 仍指向已删除的 `D:\Node.js\node_modules\npm\bin\npm-cli.js` → `Cannot find module`；`npm ls -g` 列出 0 个包。

## 证据

- 卸载前 `D:\node-global` 六个包装器（`npm`、`npm.cmd`、`npx`、`npx.cmd`、`corepack`、`corepack.cmd`）正文均含 `D:\Node.js`。
- 卸载后 `D:\Node.js\node.exe` 不存在、`HKLM:\SOFTWARE\Node.js` 键已删、卸载列表无条目（MSI exit code = 0，日志 `D:\AI-Tool-State\node-fnm-setup\msi-uninstall.log`）。
- 卸载后 `npm config get prefix` = `D:\nodejs-current`（本该是 `C:\Users\Admin\AppData\Roaming\npm`）；`npm ls -g --depth=0` 空的。
- 修复后：`D:\node-global\npm.cmd -v` = `11.20.0`、`npx.cmd --version` = `11.20.0`；`npm config get prefix` = `C:\Users\Admin\AppData\Roaming\npm`；`npm ls -g --depth=0` 恢复 5 个包：`@anthropic-ai/claude-code@2.1.332`、`@earendil-works/pi-coding-agent@1.6.1`、`@openai/codex@0.172.0`、`nrm@2.1.0`、`tokentracker-cli@0.87.3`。
- 唯一残留：`D:\Node.js\4fd7b06.rbf`（91694408 字节，原 node.exe 改名）被仍在运行的旧 Node 进程锁住，`Remove-Item -Force` 报 `Access to the path ... is denied.`，已在 `PendingFileRenameOperations` 里，重启自动清。

## 根因分析

- 已确认的根因：
  1. **包装器硬编码绝对路径**。`D:\node-global` 下的 `.cmd` 不是 npm 标准模板，而是手写的「优先用指定 node.exe、找不到再回退 PATH」版本。`_cli` 那一行是绝对路径 → 目录一删就死，回退逻辑只救了 `_prog` 没救 `_cli`。
  2. **npm 的 prefix 存在安装目录里**。`npm config get prefix` 的默认来源之一是 `<node安装目录>/node_modules/npm/npmrc`，MSI 把它一起删了 → prefix 回落到 npm 内置默认（新 node 目录），全局包全部"看不见"（文件还在 `%APPDATA%\npm`，只是 npm 不再去那里找）。
- 排除过的假设：①不是 PATH 丢了——`D:\node-global` 一直在 User PATH 里；②不是全局包真被删了——`C:\Users\Admin\AppData\Roaming\npm\node_modules` 内容完好；③不是原生模块 ABI 不兼容——全机全局包递归扫 `.node` 命中数为 0。
- 问题归属：本次修改引入（卸载动作的已知副作用）。

## 最小修复

1. **六个包装器改指向稳定入口**：把 `D:\node-global\{npm,npm.cmd,npx,npx.cmd,corepack,corepack.cmd}` 里的 `D:\Node.js` 全部替换为 `D:\nodejs-current`。备份留在 `D:\AI-Tool-State\node-fnm-setup\node-global-backup\`。
   - **`D:\nodejs-current` 是个 junction → `D:\fnm\aliases\default`**，所以以后 `fnm default` 换版本时这些包装器不用再改。
   - 踩坑：改写时**注释必须全英文**。用 `Set-Content -Encoding ascii` 写中文注释会全部变成 `?`，并把 cmd 包装器首行注释破坏掉。`.cmd` 用 ASCII + 英文注释。
2. **补 `C:\Users\Admin\.npmrc`**：内容 `prefix=C:\Users\Admin\AppData\Roaming\npm`（用户级，不随安装目录消失）。
3. **修引用 Node 的计划任务**：`CodeWeave Unified Local` 的 `Execute` 从 `D:\Node.js\node.exe` → `D:\nodejs-current\node.exe`（`Arguments`/`WorkingDirectory` 不动）。**`Set-ScheduledTask` 非提权即可改，不用 RunAs。**
4. **PATH 收尾**：User PATH 前置 `D:\nodejs-current;D:\fnm`，并确认 `C:\Users\Admin\AppData\Roaming\npm` 仍在（去重时很容易误删它，删了五个全局 CLI 就全没了）。Machine PATH 里 MSI 会自动移除 `D:\Node.js\`，不需要手删。

## 验证记录

- [x] 格式化或静态检查：六个包装器改写后逐个 `if exist` 复查（备份与原文件差异已确认只动了路径）。
- [x] 类型检查或编译：不涉及。
- [x] 单元、集成或端到端测试：`D:\node-global\npm.cmd -v`、`npx.cmd --version`、`D:\nodejs-current\npm.cmd -v` 三条均返回 `11.20.0`。
- [x] 构建：`npm ls -g --depth=0` 恢复 5 个包；`Get-Command node,npm,npx,codex,claude,nrm,tokentracker` 全部可解析到预期路径。
- [x] 启动或手动回归：计划任务属性复核 `Execute=D:\nodejs-current\node.exe`；全机扫描确认无其它计划任务引用 node。

## 可复用规则

- **卸载任何「被别的脚本硬编码引用」的运行时之前，先全盘 grep 它的安装路径**：`D:\node-global`、计划任务 Actions、服务 ImagePath、`.cmd`/`.ps1`/`.vbs` 启动脚本都在射程内。只看 PATH 是不够的。
- **给包装器写字面路径时，指向一个「不会被卸载的 junction」而不是真实安装目录**（本例 `D:\nodejs-current` → `D:\fnm\aliases\default`）。这样以后换版本只需 `fnm default`，配置零改动。
- **npm 的 `prefix` 别依赖安装目录里的 npmrc**，卸载会带走它；直接写用户级 `~/.npmrc`。
- 判断「全局包是不是真没了」只看文件系统：`%APPDATA%\npm\node_modules` 在不在。空列表通常只是 prefix 变了。
- MSI 卸载留下的 `<hash>.rbf`（被占用进程改名的原 exe）删不掉是正常的：确认它在 `PendingFileRenameOperations` 里就别硬删，重启自清。

## 适用范围与不适用范围

- 适用：Windows 上从 MSI 版 Node 迁移到 fnm/nvm 等版本管理器；改过 npm 全局前缀的机器；任何「卸载后包装器死链」的同构场景（Python、pnpm、Git 也常见）。
- 不适用：用官方 zip 版或商店版 Node（卸载不移目录，不会触发本节问题）；只用 npm 默认前缀 `%APPDATA%\npm` 且没手改过 `%APPDATA%\npm` 下包装器的机器（那些 shim 是标准模板，`_prog=node` 走 PATH，不受影响）。

## 剩余风险

- `D:\nodejs-current` 是 junction，若 `D:\fnm\aliases\default` 被 `fnm` 重建（例如 `fnm uninstall` 掉 default 那版），junction 会短暂指向不存在目标，此时所有包装器一起报 `Cannot find module`。修法只有 `fnm default <有效版本>`。
- 卸载当天仍在内存里跑的旧 `D:\Node.js\node.exe` 进程（本次 3 个：PID 17328 监听 4173、PID 18644 监听 18787 是 DSH 自己的上下文插件、PID 43132 监听 3000）**不会因为卸载而退出**，它们会一直锁着 rbf 文件直到重启。这也意味着「卸载成功」不等于「旧版本不再运行」，验收时必须单独查进程。
- 本次未覆盖：非默认前缀下用 `corepack` 装的 pnpm/yarn（`D:\node-global` 里只有 npm 系包装器，没有实测 corepack 换 Node 后的行为）。

## 关联

- 相关记录：`01-前端/08-构建与工程化/踩坑-Node17以上跑vue-cli4报ERR_OSSL_EVP_UNSUPPORTED-用fnm双版本并在项目内固化16.md`（同一轮改造的另一半）、`规则-卸载删除软件必须连快捷方式与全部残留一起清干净.md`（本次漏清的正是它要求的「计划任务 Actions」与「脚本硬编码路径」两类）、[[踩坑-IDEA里CC-GUI插件保存的Node路径失效-IDE与插件各存一份须同改]]（同一次卸载的第三类遗留：JetBrains 配置里两份 `D:\Node.js` 死链，2026-11-28 发现并修复）。
- 相关分类：`03-通用/04-工程规范与安全`、`01-前端/08-构建与工程化`。
- 相关代码、命令或文档：`D:\node-global\{npm,npm.cmd,npx,npx.cmd,corepack,corepack.cmd}`、`C:\Users\Admin\.npmrc`、计划任务 `CodeWeave Unified Local`；备份 `D:\AI-Tool-State\node-fnm-setup\backup_20261127_200047.txt`、`D:\AI-Tool-State\node-fnm-setup\node-global-backup\`。
