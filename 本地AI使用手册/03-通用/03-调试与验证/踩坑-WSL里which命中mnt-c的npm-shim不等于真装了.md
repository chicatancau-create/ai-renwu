---
title: "WSL 里 which 命中 /mnt/c 的 npm shim 不等于真装了（codex 报 exec: node: not found）"
date: 2026-12-15
domain: common
category: 调试与验证
status: verified
severity: medium
stack: [WSL, Ubuntu, codex, npm, which, wsl --unregister]
tags: [WSL, Ubuntu, which, mnt/c, npm shim, node not found, wsl unregister, 卸载残留]
---

# 问题：WSL 里 `which codex` 有输出，magpie 也列着「Codex · WSL Ubuntu」，但 WSL 里根本跑不起来

## 一句话结论

`which codex` 命中的是 `/mnt/c/.../npm/codex`（Windows 侧 npm 的 sh 包装，经 /mnt/c 挂载进来），WSL 里没装 node，一执行就报 `exec: node: not found`；判定 WSL 内 Agent 是否可用必须实跑版本号。该发行版清理后可用 `wsl.exe --unregister <发行版>` 卸载（vhdx 随之删除），其 `BasePath` 空目录（如 `D:\WSL`）还需另行 `rmdir`。

## 触发条件与影响

- 项目或功能：WSL Ubuntu 发行版；magpie「未设置」区里的 `Codex · WSL Ubuntu` / `Claude Code · WSL Ubuntu` 条目
- 环境与版本：Windows 11，WSL2，Ubuntu 26.04（`D:\WSL\Ubuntu\ext4.vhdx` 2.1 GB）；Windows 侧 npm 全局 `@openai/codex@0.177.4`
- 触发条件：在 WSL 里执行 `which claude codex` 或 `codex --version`
- 影响范围：误以为 WSL 已装 codex/claude，实际不可用；magpie 仍列出该条目

## 复现步骤

1. 前置条件：Windows 侧 npm 全局装过 `@openai/codex`；WSL 发行版内无 node
2. 操作或命令：`wsl.exe -d Ubuntu -- bash -lc 'which claude codex; codex --version'`
3. 预期结果（若真装了）：Linux 路径下的可执行 + 正常版本号
4. 实际结果：`which` 只输出 `/mnt/c/Users/<用户>/AppData/Roaming/npm/codex`；执行报 `/mnt/c/.../npm/codex: 15: exec: node: not found`；`which claude` 无输出

## 证据

- `which claude codex` 输出只有 `/mnt/c/.../npm/codex`（无 claude）
- `which node` 无输出；`codex --version` 报 `exec: node: not found`
- WSL 家目录清理前有 `~/.claude`（56K，skills）、`~/.codex`（24K）、`~/.agents`（56K）、`~/.seedmux`（27M，bin 26M），清理后只剩默认 shell 文件
- Windows 侧 `npm ls -g --depth=0` 显示 `@openai/codex@0.177.4`（即 magpie 已接入的 Codex 行）
- `wsl.exe --unregister Ubuntu` 输出「操作成功完成」，随后 `wsl.exe --list --verbose` 输出「适用于 Linux 的 Windows 子系统没有已安装的分发」；`D:\WSL` 目录变空，`rmdir` 后不存在；`Get-AppxPackage *Ubuntu*` 无输出

## 根因分析

- 已确认的根因：WSL 默认把 Windows 盘挂在 `/mnt/c`，PATH 里可能含 Windows 侧 npm 目录；`which` 能找到 Windows 的 sh 包装脚本，但该脚本 `exec node` 时 Linux 侧没有 node，于是失败
- 排除过的假设：不是 codex 装坏——WSL 内没有 Linux 原生 codex；不是网络问题
- 问题归属：环境（WSL 与 Windows PATH 互操作）

## 最小修复

1. 判定与清理 WSL 内残留目录：

```bash
wsl.exe -d <发行版> -- bash -lc 'ls -a ~'
wsl.exe -d <发行版> -- rm -rf /home/<用户>/.claude /home/<用户>/.codex /home/<用户>/.agents /home/<用户>/.seedmux
wsl.exe --terminate <发行版>
```

2. 整个发行版不再需要时卸载：

```bash
wsl.exe --unregister <发行版>
```

发行版 `BasePath` 可从注册表 `HKCU\Software\Microsoft\Windows\CurrentVersion\Lxss\<GUID>\BasePath` 查到；`--unregister` 后其下 vhdx 已删，若只剩空目录再 `rmdir`。

## 验证记录

- [x] WSL 内 `which`/`--version` 实测：命中 `/mnt/c` shim 且 `exec: node: not found`
- [x] 清理后 WSL 家目录只剩 `.bash_logout` `.bashrc` `.cache` `.landscape` `.motd_shown` `.profile`
- [x] `wsl --unregister` 后 `wsl -l -v` 无已安装分发
- [x] `D:\WSL`、`D:\WSL\Ubuntu` 目录已不存在
- [x] `Get-AppxPackage *Ubuntu*` 无输出

## 可复用规则

1. **WSL 里 `which <cmd>` 有输出不代表装了**：先看路径是不是 `/mnt/c/...`（Windows shim），再实跑 `<cmd> --version` 看是否报 `node: not found` 之类缺依赖错误。
2. **WSL 内残留配置目录**：`~/.claude`、`~/.codex`、`~/.agents`、`~/.seedmux` 等删前先 `ls -a ~` 核对，只删确认属于要清对象的目录，保留 `.bashrc`/`.profile` 等默认文件。
3. **`wsl --unregister` 只删发行版注册与 vhdx**：`BasePath` 下的空父目录（如 `D:\WSL`）不会自动删，需要手动 `rmdir`；`wsl --terminate` 可把发行版停回原来的 Stopped 状态。
4. **不要 `wsl --unregister` 正在用的发行版**：先确认里面没有还要保留的数据（不可恢复）。

## 适用范围与不适用范围

- 适用：判断 WSL 内某 Agent/CLI 是否真的安装；清理 WSL 内残留配置目录；卸载不再需要的 WSL 发行版
- 不适用：Windows 侧 Agent 安装判断（那是 PATH/npm 全局/安装目录的问题）；需要保留的 WSL 开发环境

## 剩余风险

- `wsl --unregister` 不可恢复；本次删除的发行版内已无有用数据（只剩默认 shell 文件），但一般场景必须先确认
- 若将来重新 `wsl --install`，magpie 可能会再次检测到相关条目

## 关联

- 相关记录：归档报告 `01_任务归档/2026-12-15_清理magpie残留Agent与WSL/01_报告/2026-12-15_清理magpie残留Agent与WSL.md`；[[经验-magpie隐藏未设置Agent用agentsHidden设置]]
- 相关分类：`03-通用/03-调试与验证`
- 相关代码、命令或文档：`wsl.exe --unregister`、`wsl.exe -l -v`、注册表 `HKCU\Software\Microsoft\Windows\CurrentVersion\Lxss`
