---
title: "IDEA 里 CC GUI 插件报「Saved Node.js path is not available」：node 路径在 IDE 与插件两处各存一份，改一处仍报错"
date: 2026-11-28
domain: common
category: 调试与验证
status: verified
severity: medium
stack: [IntelliJ IDEA, idea-claude-code-gui, Node.js, fnm, JetBrains 配置, PowerShell]
tags: [插件配置, node路径, 死链, GUI自动化, 日志取证, JetBrains]
---

# 问题：IDEA 右侧 CC GUI 面板红字「Saved Node.js path is not available: D:\Node.js\node.exe」，输入框里也是这个旧路径

> `needs-review` 表示尚未完成验证；只有复现、定位、修复和验证都完成后，才改为 `verified`。

## 一句话结论

CC GUI 插件认的 node 路径有**两份独立记录**，分别落在 JetBrains 配置目录的两个不同文件里：IDE 自己的 `options/nodejs.xml`（`NodeJsLocalInterpreterManager`）和插件写进 `options/other.xml` 的 `"claude.code.node.path"`。旧的 `D:\Node.js` 随 Node 24 的 MSI 一起被删后，这两处都成了死链，而**只改一处、或在插件界面上只点一次「保存」，都不能让红字消掉**；正确做法是两份都改成现役 `D:\nodejs-current\node.exe`，重启插件后从日志确认它真的读到了新路径。

## 触发条件与影响

- 项目或功能：IntelliJ IDEA 的 `idea-claude-code-gui`（CC GUI）插件，右侧 Claude Code 面板。
- 环境与版本：Windows 11 + IntelliJ IDEA 2026.3；插件 `idea-claude-code-gui` 0.6.7（`lib/idea-claude-code-gui-0.6.7.jar`）；node 已从 MSI 版 v24.15.0 迁到 fnm 管理的 **v26.13.1**（`D:\nodejs-current\node.exe`，Junction → `D:\fnm\aliases\default`）。
- 触发条件：先前的 Node 24 装在 `D:\Node.js`，卸载后该目录只剩一个 `4fd7b06.rbf` 残骸；此后打开 IDEA，CC GUI 面板报路径不可用。
- 影响范围：面板完全不可用（只剩一条红色报错，聊天输入框被这个错误挡在前面）；不影响 IDEA 本体、不影响 `claude.cmd`（它跑的是原生 `claude.exe` 2.1.332，与 node 路径无关）。

## 复现步骤

1. 前置条件：`D:\Node.js\node.exe` 已不存在；JetBrains 配置里仍记着该路径。
2. 操作或命令：打开 IDEA，展开右侧 CC GUI 面板。
3. 预期结果：正常聊天输入框。
4. 实际结果：红字 `Saved Node.js path is not available: D:\Node.js\node.exe`，输入框预填同一个失效路径。

## 证据

- 两份死链记录（`C:\Users\Admin\AppData\Roaming\JetBrains\IntelliJIdea2026.3\` 下）：
  - `options\nodejs.xml`：`<local-interpreter path="D:/Node.js/node.exe"><version-cache version="24.15.0" last-modified="1776187710000" /></local-interpreter>`
  - `options\other.xml`：PropertyService CDATA 里 `"claude.code.node.path": "D:\\Node.js\\node.exe"`
  - PyCharm 有同样一份 `PyCharm2026.3\options\nodejs.xml`（同机共用 node 配置，一并不改会残留）。
- 全盘 grep 确认残留只有这三份 xml，项目级 `.idea` 里没有。
- 插件的桥接层自检（用它自己的入口跑，证明新 node 与插件兼容）：`D:\nodejs-current\node.exe ai-bridge/channel-manager.js system getSdkStatus` → exit 0，`{"success":true,"data":{"claude":{"installed":true,"runtimeKind":"sdk",...}}}`。
- 修复后 IDEA 日志（`C:\Users\Admin\AppData\Local\JetBrains\IntelliJIdea2026.3\log\idea.log`）三条正面证据：
  - `WebviewInitializer - Saved manual Node.js path: D:\nodejs-current\node.exe`
  - `ClaudeSDKBridge - Environment check passed for claude`
  - `DependencyHandler - [DependencyHandler] Using configured Node.js path: D:\nodejs-current\node.exe (v26.13.1)`
- 面板截图：修复前红字，修复后是正常输入框。
- **只改 XML 不够的直接证据**（同一天 `idea.log` 的时间线）：`09:06:49 ChatWindowDelegate - Using manually configured Node.js path: D:\Node.js\node.exe` → `09:06:51 WebviewInitializer - Node.js path verification failed: D:\Node.js\node.exe` → IDEA 于 `09:08:21` 重启后 `09:08:25` 仍读旧路径 → 在面板输入框改成新路径并点「保存」后，`09:16:06 WebviewInitializer - Saved manual Node.js path: D:\nodejs-current\node.exe`、`09:16:06 Environment check passed for claude`、`09:16:06 Using configured Node.js path: ...` 三条同时出现。

## 根因分析

- 已确认的根因：**同一件事（用哪个 node）被存了两遍**。IDE 的 `NodeJsLocalInterpreterManager` 管一份，插件自己往 `other.xml` 的 PropertyService 里写 `claude.code.node.path` 又管一份；面板显示与校验读的是插件那份（所以红字文案是 `Saved Node.js path`），而日志里 `DependencyHandler` 走的是 IDE 那份。旧目录被卸载删掉后两份都失效。
- 排除过的假设：
  - 「node 版本太新、插件不兼容」——否，v26.13.1 跑 `channel-manager.js` 全绿。
  - 「需要把 node 装回 `D:\Node.js`」——否，只改记录即可。
  - 「日志里 `AcpRuntimeManager - Installing Node.js v24.22.1 ... Cannot download ... Remote host terminated the handshake` 是本次元凶」——否，那是 JetBrains Air 的 ACP 自己下载 node 被墙，与 CC GUI 无关。
  - 「`claude.cmd` 依赖这个 node 路径」——否，它指向 `node_modules\@anthropic-ai\claude-code\bin\claude.exe` 原生二进制。
- 问题归属：环境或依赖（卸载 Node 24 时留下的配置死链）。

## 最小修复

1. 先备份：`options\other.xml`、IDEA 的 `options\nodejs.xml`、PyCharm 的 `options\nodejs.xml` 各复制一份到归档目录（本轮在 `G:\AIrenwu\01_任务归档\_backup_idea_nodejs_20261128\`）。
2. 两份 `nodejs.xml` 改写为 `path="D:/nodejs-current/node.exe"`、`version="26.13.1"`、`last-modified="1795780826510"`（取值＝`node.exe` 的 mtime 毫秒）；`other.xml` 里把 `"claude.code.node.path"` 改成 `"D:\\nodejs-current\\node.exe"`。**写文件用 UTF-8 无 BOM**。
3. 在插件界面上把输入框内容改成新路径并点「保存」（这一步会让插件自己回写 `other.xml`，比只改文件更稳）。
4. 重启/重载插件（或重开面板），从 `idea.log` 认三条正面证据。

不改接口、不改数据，只改 IDE 与插件各自的配置项。

## 验证记录

- [ ] 格式化或静态检查：不适用
- [ ] 类型检查或编译：不适用
- [ ] 单元、集成或端到端测试：用插件自带 `ai-bridge/channel-manager.js system getSdkStatus` 代替，exit 0 且 claude SDK 已安装
- [ ] 构建：不适用
- [x] 启动或手动回归：面板红字消失（截图）；`idea.log` 出现 `Saved manual Node.js path: D:\nodejs-current\node.exe`、`Environment check passed for claude`、`Using configured Node.js path ... (v26.13.1)`；三份 xml 复核为新路径且未被 IDE 回写

## 可复用规则

- 判断「IDE 里某个插件说自己找不到运行时（node/python/git/解释器）」时，**先在这台机器的 JetBrains 配置目录里把所有提到该路径的文件列出来**，别只改看得见的那一处：`options\other.xml` 存插件私有键，`options\nodejs.xml` 存 IDE 解释器，两者要同改。
- 改之前先 `grep -r` 一遍插件名/配置键名，确认没有第三处（本轮还发现同机 PyCharm 有同名配置）。
- **插件界面上的「保存」会回写它自己的那份配置**，是让两处一致的可靠动作；只改 XML 时 IDE 运行中可能回写覆盖，改完必须回读。
- 「修好了吗」只认日志里的正面证据行（读到新路径 / 环境检查通过），**不认截图里红字消失**——红字可能只是被下一次校验覆盖。
- JetBrains 配置根可能被重定向（本例 `C:\Users\Admin\AppData\Roaming\JetBrains` 与 `D:\DevCache\AppData-Roaming\JetBrains` 是同一份），别把 junction 当成两份不同的配置去改。

## 适用范围与不适用范围

- 适用：JetBrains 系 IDE（IDEA/PyCharm/WebStorm 等）里任何「插件记住了某个外部可执行文件路径」的场景，配置在 `options\*.xml` 下。
- 不适用：插件把路径存在自己的数据库/二进制文件里时（那就只能走插件界面改）；也不适用于 JetBrains 自带 ACP 运行时自己下载 node 的失败（那属于网络/被墙问题）。

## 剩余风险

- `D:\Node.js\4fd7b06.rbf`（91,694,408 字节，`4D 5A` 头，原 node.exe 改名残留）仍在，已登记在 `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\PendingFileRenameOperations`，下次重启才会清；不重启时会一直占着 91MB。目录本身已无其他内容。
- 若以后再用 fnm 切 node 版本，`D:\nodejs-current` 是 aliases 的 Junction，路径不变；但如果切到没有该 Junction 的装机方式，上述两份配置会重新变死链。
- 日志里 JetBrains Air 自下载 node（`nodejs.org` 握手被掐）的问题未处理，也未验证是否会反复重试。

## 关联

- 相关记录：[[踩坑-卸载MSI版Node24后npm包装器死链与全局前缀丢失]]（同一次卸载的另外两处遗留：`D:\node-global` 包装器与 `.npmrc` 前缀）
- 相关分类：[[03-通用/03-调试与验证/README|调试与验证]]
- 相关代码、命令或文档：插件 `idea-claude-code-gui` 0.6.7，`com.github.claudecodegui.handler.NodePathHandler`；`ai-bridge/channel-manager.js system getSdkStatus`
