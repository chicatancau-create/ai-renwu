---
title: "CC-Haha 的 Stop 钩子在 Windows 走 bash 执行：PowerShell 的 & 写法报语法错，改 cmd.exe //c"
date: 2026-12-15
updated: 2026-12-18
domain: common
category: 调试与验证
status: verified
severity: medium
stack: [cc-haha, goal-mode, Stop钩子, bash, cmd.exe, MSYS]
tags: [cc-haha, goal-mode, Stop钩子, settings.json, bash, cmd.exe, MSYS路径转换, session绑定]
---

# 问题：每轮结束都报 `[& "D:\...\goal-hook.cmd"]: /usr/bin/bash: -c: line 1: syntax error near unexpected token '&'`

## 一句话结论

cc-haha 在 Windows 上用 `/usr/bin/bash -c` 执行钩子命令，而 goal-mode 装进 `E:\cc-haha\settings.json` 的 Stop 钩子是 PowerShell 写法 `& "D:\Skills\goal-mode\scripts\goal-hook.cmd"`，bash 不认 `&` 开头 → 每轮结束报语法错。改成 `cmd.exe //c "D:\Skills\goal-mode\scripts\goal-hook.cmd"` 即可（`/c` 会被 Git Bash/MSYS 路径转换吃成 `C:\`，必须 `//c`）。另外 goal 状态 `session_id` 为空时钩子会拦所有会话，要把 `state.json` 的 `session_id` 绑回启动目标模式的那个会话。**2026-12-18 根治**：`goal_ctl.py` 的 `_hook_command()` 改为返回 `cmd.exe //c "<wrapper>"`，`cmd_hook()` 在 `session_id` 为空时自动绑定第一次收到 Stop 的会话——之后每次 `start` 都不会再写回 PowerShell 写法。

## 触发条件与影响

- 项目或功能：cc-haha（`E:\cc-haha\settings.json` 的 `hooks.Stop`）+ goal-mode 技能（`D:\Skills\goal-mode\scripts\goal-hook.cmd` → `goal_ctl.py hook`）
- 环境与版本：Windows 11，cc-haha 用 Git Bash 的 `/usr/bin/bash -c` 执行钩子
- 触发条件：goal-mode 的 `start` 把 Stop 钩子写进 `settings.json` 后，在 bash 执行钩子的会话里结束回合
- 影响范围：钩子根本没跑起来（语法错），只是每轮报错；一旦修好命令，`state.json` 里 `status=running` 且 `session_id` 为空的目标会把所有会话都拦住

## 复现步骤

1. 前置条件：`settings.json` 的 `hooks.Stop[0].hooks[0].command` 为 `& "D:\Skills\goal-mode\scripts\goal-hook.cmd"`
2. 操作：任意会话结束回合（触发 Stop 钩子）
3. 预期结果：钩子执行 `goal_ctl.py hook`，按状态输出 block 或放行
4. 实际结果：`/usr/bin/bash: -c: line 1: syntax error near unexpected token '&'`

## 证据

- 报错原文：`[& "D:\Skills\goal-mode\scripts\goal-hook.cmd"]: /usr/bin/bash: -c: line 1: syntax error near unexpected token '&'`
- 配置原文（`E:\cc-haha\settings.json` 第 43 行）：`"command": "& \"D:\\Skills\\goal-mode\\scripts\\goal-hook.cmd\""`
- 改为 `cmd.exe //c "D:\Skills\goal-mode\scripts\goal-hook.cmd"` 后：`echo '{"session_id":"test-not-bound"}' | cmd.exe //c ...` 输出 `{"decision":"block",...}`（脚本跑起来了）
- 写成 `cmd.exe /c ...` 时实测：Git Bash 把 `/c` 转成 `C:\`，cmd.exe 进入交互提示（打印版本号与 `G:\AIrenwu>` 提示符），没有执行脚本
- `D:\AI-Tool-State\goal-mode\state.json`：`status=running`、`session_id=""`、`objective=...Strata Qwen4-35B-A3B 极速方案...`、`started_at=2026-12-15T14:08:12+08:00`
- 目标会话确认：`grep -c "GOAL_DECISION\|GOAL_DONE\|目标模式" E:\cc-haha\projects\g--airenwu\<sid>.jsonl` → 该会话 `005bfb92-…` 命中 7 处且含 Strata
- `goal_ctl.py hook()` 放行条件：`bound = state.get("session_id"); if bound and session_id and bound != session_id: return 0`——`bound` 为空时不放行

## 根因分析

- 已确认的根因：
  1. 钩子命令的语法按 PowerShell 写（旧手册记的「本机 git bash 不可用，钩子默认由 PowerShell 执行」在 cc-haha 上不成立），实际执行器是 bash。
  2. `goal_ctl.py hook()` 的会话绑定只在 `bound` 非空时生效；状态里的 `session_id` 为空 → 任何会话的 Stop 都会被 block。
  3. （2026-12-17 复发查实）复发根因在安装脚本本身：`goal_ctl.py` 的 `_hook_command()` 仍返回 `& "{wrapper}"`，每次 `start` 都把它写回 `settings.json`；且 `start` 取不到会话 id 环境变量时 `session_id` 写空。
- 排除过的假设：不是 `settings.json` 位置错（用户级 `E:\cc-haha\settings.json` 正确加载）；不是脚本本身报错（cmd.exe 下手动跑能正常输出 block JSON）。
- 问题归属：环境/工具差异（cc-haha 钩子执行器 vs goal-mode 安装脚本的写法假设）。

## 最小修复

1. 备份 `E:\cc-haha\settings.json` 后，把 `hooks.Stop[0].hooks[0].command` 改为：

```json
"command": "cmd.exe //c \"D:\\Skills\\goal-mode\\scripts\\goal-hook.cmd\""
```

2. 备份 `D:\AI-Tool-State\goal-mode\state.json` 后，把 `session_id` 设为启动该目标的会话 id（`005bfb92-5112-47a2-8e83-57f86e002615`）。

不改 `goal_ctl.py`、不改 `goal-hook.cmd`、不改 `settings.json` 其他键。（2026-12-15 当时只改配置，未改脚本。）

### 2026-12-18 根治（改 `goal_ctl.py`，防复发）

备份 `D:\Skills\goal-mode\scripts\goal_ctl.py` → `goal_ctl.py.bak.20261218` 后改两处：

1. `_hook_command()` 的返回改为 `return f'cmd.exe //c "{wrapper}"'`（并更新注释：cc-haha 经 bash 执行钩子）。
2. `cmd_hook()` 会话绑定前加：`if not bound and session_id:` 把该 `session_id` 写入 `state`、`_save_state(state)`、`_log("自动绑定会话 -> ...")`。

不改 `goal-hook.cmd`、不改 `settings.json` 其他键。

## 验证记录

- [x] 钩子在 bash 下可执行：`echo '{"session_id":"test-not-bound"}' | cmd.exe //c "D:\\Skills\\goal-mode\\scripts\\goal-hook.cmd"` → 输出 block JSON
- [x] 本会话不再被拦：用本会话 session_id 调同一命令 → 无输出、退出码 0
- [x] 状态绑定：回读 `state.json` → `session_id == 005bfb92-…`
- [ ] 目标会话（Strata）仍被拦：未实测，按 `hook()` 逻辑推断（bound 匹配 → 走 block 分支）
- [x] （2026-12-18）`_hook_command()` 返回 `cmd.exe //c "D:\Skills\goal-mode\scripts\goal-hook.cmd"`
- [x] （2026-12-18）调用 `install_hook()` 后读 `E:\cc-haha\settings.json`，Stop 命令等于新写法
- [x] （2026-12-18）新写法在 bash 下可执行：`echo '{"session_id":"x"}' | bash -c 'cmd.exe //c "D:\Skills\goal-mode\scripts\goal-hook.cmd"'` → 退出码 0
- [x] （2026-12-18）空绑定自动绑定（临时 state 隔离测试）：A 会话首次调用→自动绑定 A 并 block；B 会话→放行；A 再调→block（rounds 1→2）

## 可复用规则

1. **cc-haha（Windows）里的钩子命令由 bash 执行**，要写 bash 能跑的：`.cmd/.bat` 用 `cmd.exe //c "D:\path\xxx.cmd"`；不要写 PowerShell 的 `& "..."`。
2. **Git Bash/MSYS 下调用 cmd.exe 要写 `//c`**：写 `/c` 会被路径转换成 `C:\`，cmd 进交互模式。
3. **goal-mode 多会话环境**：`state.json` 的 `session_id` 为空等于全局拦截；用 `grep -c "GOAL_DECISION\|GOAL_DONE\|目标模式" E:\cc-haha\projects\g--airenwu\<sid>.jsonl` 找到目标会话并绑回去。

## 适用范围与不适用范围

- 适用：cc-haha（Windows）任意钩子事件（Stop/PreToolUse 等）的 command 写法；goal-mode 状态排查
- 不适用：在 PowerShell 宿主里跑钩子的客户端（那种环境 `& "..."` 才是对的）

## 剩余风险

- cc-haha 若改回 PowerShell 执行钩子，`cmd.exe //c` 写法在 PowerShell 里也能跑（cmd.exe 是外部程序），无需回改。
- 已查实 `goal_ctl.py start` 每次都会写回钩子；2026-12-18 已把 `_hook_command()` 改为 `cmd.exe //c` 根治。
- 自动绑定取「第一次收到 Stop 的会话」兜底：多会话并行时若先结束回合的是别的会话会被绑到那个会话；需要确定性时用 `--session-id` 或环境变量显式绑定。

## 关联

- 相关记录：[[工具-目标模式技能goal-mode-Stop钩子持续执行到完成]]（其「坑 2」已按本文修正）、任务报告 `01_任务归档/2026-12-15_修复goal-mode的Stop钩子在bash下报错/01_报告/2026-12-15_修复goal-mode的Stop钩子在bash下报错.md`；复发与根治报告 `01_任务归档/2026-12-17_修复goal-mode钩子复发/01_报告/2026-12-17_修复goal-mode钩子复发.md`
- 相关分类：`03-通用/03-调试与验证`
- 相关代码、命令或文档：`E:\cc-haha\settings.json`、`D:\AI-Tool-State\goal-mode\state.json`、`D:\Skills\goal-mode\scripts\goal_ctl.py`
