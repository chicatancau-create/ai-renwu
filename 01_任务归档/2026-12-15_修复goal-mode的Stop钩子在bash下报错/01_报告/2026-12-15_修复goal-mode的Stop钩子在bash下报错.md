# 修复 goal-mode 的 Stop 钩子在 bash 下报错

- 开工日期：2026-12-15
- 标签：goal-mode、Stop 钩子、settings.json、bash、MSYS 路径转换、session 绑定
- 验证状态：钩子命令经 bash 实测可执行【已验证】；本会话（8d205f1c）放行【已验证】；Strata 目标会话仍被正常拦截【未实测，逻辑推断】
- 一句话总结：cc-haha 用 bash 执行 Stop 钩子，而 `E:\cc-haha\settings.json` 里 goal-mode 装的是 PowerShell 写法 `& "D:\..."` 导致每轮结束报语法错误；顺带发现 goal 状态 `session_id` 为空会把所有会话都拦，改为 `cmd.exe //c "D:\..."` 并把状态绑回它自己的会话。

## 目标与结论

用户每轮结束都收到 Stop hook 报错：`[& "D:\Skills\goal-mode\scripts\goal-hook.cmd"]: /usr/bin/bash: -c: line 1: syntax error near unexpected token '&'`。

两个根因【已验证】：

1. `E:\cc-haha\settings.json` 的 `hooks.Stop[0].hooks[0].command` 是 PowerShell 语法 `& "D:\Skills\goal-mode\scripts\goal-hook.cmd"`，但 cc-haha 在 Windows 上经 `/usr/bin/bash -c` 执行钩子，bash 不认 `&` 开头。
2. `D:\AI-Tool-State\goal-mode\state.json` 里有一个 14:08 启动、`status=running` 的目标（Strata5070 极速方案），但 `session_id` 为空；钩子逻辑是「bound 为空就不比对、直接拦」，所以一旦钩子能跑，会把所有会话的 Stop 都拦住。

## 核心方案与决策

1. 钩子命令改为 bash 可执行写法：`cmd.exe //c "D:\Skills\goal-mode\scripts\goal-hook.cmd"`。
   - 注意不能写 `/c`：Git Bash/MSYS 会把 `/c` 转成 `C:\`，cmd.exe 变成交互模式。用 `//c` 实测正常。
   - 改前备份：`E:\cc-haha\settings.json.bak.goalhook-20261215`。
2. 把 `state.json` 的 `session_id` 绑回真正启动该目标的会话 `005bfb92-5112-47a2-8e83-57f86e002615`（经 `E:\cc-haha\projects\g--airenwu\005bfb92-….jsonl` 内含 Strata 目标与 GOAL 标记确认）。
   - 改前备份：`D:\AI-Tool-State\goal-mode\state.json.bak.20261215`。

## 验证记录

| 检查项 | 方法 | 结果 |
|---|---|---|
| 钩子在 bash 下可执行 | `echo '{"session_id":"test-not-bound"}' \| cmd.exe //c "D:\\Skills\\goal-mode\\scripts\\goal-hook.cmd"` | 输出 block JSON（说明脚本跑起来了）【已验证】 |
| 本会话不再被拦 | 以本会话 session_id `8d205f1c-…` 调钩子 | 无输出，退出码 0（session 不匹配→放行）【已验证】 |
| 状态绑定 | 读 `state.json` | `session_id = 005bfb92-5112-47a2-8e83-57f86e002615`【已验证】 |

## 踩坑记录

1. **MSYS 的 `/c` 会被路径转换**：`cmd.exe /c ...` 在 Git Bash 里变成 `cmd.exe C:/...`，cmd 打开交互提示；要写 `cmd.exe //c`。
2. **goal-mode 的 `session_id` 为空等于全局拦**：`goal_ctl.py` 的 `hook()` 里 `if bound and session_id and bound != session_id: return 0`，bound 为空就放行不了；在多会话环境必须把状态绑回启动目标的那个会话。

## 可复用内容

- cc-haha（Windows，bash 执行钩子）里写 Stop/PreToolUse 等钩子命令：`cmd.exe //c "D:\path\to\xxx.cmd"`，不要写 PowerShell 的 `& "..."`。
- 查哪个会话是目标会话：`grep -c "GOAL_DECISION\|GOAL_DONE\|目标模式" E:\cc-haha\projects\g--airenwu\<sid>.jsonl`。

## 关联路径

- 配置：`E:\cc-haha\settings.json`（备份 `settings.json.bak.goalhook-20261215`）
- 状态：`D:\AI-Tool-State\goal-mode\state.json`（备份 `state.json.bak.20261215`）
- 钩子脚本：`D:\Skills\goal-mode\scripts\goal-hook.cmd` → `goal_ctl.py hook`
- 相关记录：`01_任务归档/2026-12-14_Codex持续模式与Fast/01_报告/2026-12-14_Codex持续模式与Fast.md` 第九节（同一会话的持续模式退场）
