# 目标模式技能 goal-mode：Stop 钩子持续执行到完成

`verified`（2026-12-11，2026-12-18 更新）

## 问题

用户要睡觉/出门，给智能体一个目标，结果它"干一半就停"，一晚上白开。

根因有两条：
1. 客户端 `settings.json` 的 `defaultMode` 是 `plan`，做完计划就停下等批准。
2. 模型说完一段就 `end_turn`，没有任何机制把它推回去继续。

## 关键发现：客户端底层本来就有 Stop 钩子机制

`Claude Code Haha` 的 sidecar（`claude-sidecar-x86_64-pc-windows-msvc.exe`）里内置了：
- 全部钩子事件：`PreToolUse / PostToolUse / SessionStart / Stop / SubagentStop / PreCompact ...`
- `Stop` 钩子返回 `{"decision":"block","reason":...}` 时，会把 reason 作为
  `Stop hook feedback:` 合成用户消息塞回模型，模型于是继续干活。
- `stop_hook_active` 字段在第一次阻断后会变成 `true`（`stopHookActive:!0` 用于 `stop_hook_blocking` 重入）。
  **所以不要用 `stop_hook_active` 判断"是否该放行"——那会让循环只重试一次就失效。**
- 内置了 `/goal` 命令（"Set a completion goal"），本质就是 prompt 型 Stop 钩子评估目标是否完成。

## 实现：goal-mode 技能

位置：`D:\Skills\goal-mode\`，通过 Junction 联接到 `D:\Skills-active\goal-mode`，
于是出现在加号菜单「技能」列表里。

- `SKILL.md`：说明书。触发词含「目标模式 / 我睡觉了你别停 / 按最优解自动跳过 / 跑完给我总结报告」。
- `scripts/goal_ctl.py`：控制器（start / decision / status / complete / clear / hook）。
- `scripts/goal-hook.cmd`：钩子包装器（GBK+CRLF）。

### 工作流程

1. agent 执行 `goal_ctl.py start --objective "..." --auto-skip --max-hours 12 --max-rounds 120`。
   脚本写状态到 `D:\AI-Tool-State\goal-mode\state.json`，并把 Stop 钩子写进用户级 `settings.json`。
2. 之后 agent 每次想结束回合，钩子 `goal_ctl.py hook` 被调用：
   - 状态不是 `running` → 放行；
   - 最后一条消息含 `[[GOAL_DONE]]` → 生成总结报告、标记完成、放行；
   - 否则 → 输出 `{"decision":"block",...}` 把模型推回去继续，并附上已记录的决策。
3. agent 在回复正文里写 `[[GOAL_DECISION]] issue=... | solution=... | reason=...`，
   钩子自动解析入库（去重），最终写进报告。
4. 达到 `max_rounds` / `max_hours` → 钩子自动生成"部分完成"报告并放行。

### 为什么用「回复里写标记」而不是让 agent 执行脚本

实测发现 agent 的沙箱只允许工作区（如 `G:\AIrenwu`），
执行 `D:\Skills\...\goal_ctl.py` 会被权限系统拦成 "This command requires approval"。
睡觉时无人审批 → 卡死。所以改成 agent 只在回复里写标记，**所有文件操作都由钩子自己做**。

## 踩过的坑（全部实测）

1. **钩子必须写进 `settings.json`，不是 `settings.local.json`**
   `settings.local.json` 是「项目级」路径（`<cwd>/.claude/`），用户级是 `<CLAUDE_CONFIG_DIR>/settings.json`。
   写错位置钩子根本不加载（`--debug hooks` 显示 `Found 0 total hooks`）。

2. **钩子命令的写法取决于客户端的执行器（2026-12-15 修正）**
   旧记录「本机 git bash 不可用，钩子默认由 PowerShell 执行，必须 `& "D:\path\hook.cmd"`」在 cc-haha 上不成立：cc-haha 经 `/usr/bin/bash -c` 执行钩子，`&` 开头直接报 `syntax error near unexpected token '&'`。
   跨两种宿主都能跑的写法是 `cmd.exe //c "D:\path\hook.cmd"`（Git Bash/MSYS 下 `/c` 会被路径转换吃成 `C:\`，必须 `//c`）。详见 [[踩坑-CC-Haha钩子在Windows由bash执行-PowerShell写法报错改cmd.exe双斜杠c]]。（2026-12-18：`goal_ctl.py` 的 `_hook_command()` 已改为返回 `cmd.exe //c "<wrapper>"`，`start` 不再写回 PowerShell 写法。）

2b. **`state.json` 的 `session_id` 为空会拦所有会话（2026-12-15 补）**
   `hook()` 只在 `bound` 非空时比对；多会话环境里 `start` 若没写进 session_id，任何会话的 Stop 都会被 block。修法：把 `state.json` 的 `session_id` 设为启动目标的那个会话 id（2026-12-18 起 `cmd_hook()` 在 `session_id` 为空时自动绑定第一次收到 Stop 的会话，仍建议 `start` 时用 `--session-id` 显式指定）。

3. **钩子输出会被按系统代码页解码，中文变乱码**
   用 `ensure_ascii=True` 输出纯 ASCII 的 JSON 转义，模型才读得懂；
   `.cmd` 里设 `PYTHONIOENCODING=utf-8`，Python 里 `sys.stdout.reconfigure(encoding="utf-8")`。

4. **`stop_hook_active` 不能用来放行**
   见上文，第一次阻断后它恒为 true，用它判断会让循环只跑一次。

5. **`.cmd` 包装器要 GBK 无 BOM + CRLF**
   工作区规范如此，且 cmd.exe 对 UTF-8 BOM 不友好。

## 验证结果

- 拦截循环：未完成时连续 block，rounds 递增（1→2→3…），模型被推回继续。
- 完成放行：最后消息含 `[[GOAL_DONE]]` → 状态 `done`，报告生成，0 轮浪费。
- 决策捕获：`[[GOAL_DECISION]]` 行被正确解析入库并写进报告。
- 上限兜底：超过 max_rounds 自动生成"部分完成"报告并放行。

## 相关

- 同时把 `E:\cc-haha\settings.json` 的 `defaultMode` 从 `plan` 改为 `acceptEdits`（用户同意）。
- 手动关闭：`goal_ctl.py clear`，会移除 Stop 钩子。
