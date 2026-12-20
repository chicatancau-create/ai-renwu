# 清理magpie残留Agent与WSL

- 开工日期：2026-12-15
- 标签：magpie、Agent残留清理、WSL Ubuntu、CodeBuddy、Claude Code、agentsHidden、软件卸载
- 验证状态：残留目录、配置、隐藏名单、WSL 卸载均已命令行复核【已验证】；magpie 界面隐藏效果已截图确认【已验证】；取消隐藏后的恢复路径未实测【未验证】
- 一句话总结：按 magpie「未设置」区红圈 5 个 Agent 逐个查证本机安装情况，先清 `%USERPROFILE%\.codebuddy` 与 WSL 内 claude/codex/.agents/.seedmux 残留配置，再把 5 个条目写入 magpie `agentsHidden` 隐藏；随后按用户确认卸载 WSL Ubuntu 发行版（2.1 GB）并删 `%USERPROFILE%\.jetbrains\acp.json` 与名单里 3 个已不存在 ID。

## 目标与结论

用户发 magpie「使用 / Agent」页截图，红圈「未设置」区 5 项：Claude Code、Air (JetBrains IDEs)、CodeBuddy、Codex · WSL Ubuntu、Claude Code · WSL Ubuntu，问「这些 Agent 我都有吗」。随后依次要求：把这些残留清掉 → 把 magpie 里的条目也删掉 → 再确认 Claude Code 有没有 → 把剩下没用的也清掉。

结论【已验证】：

| Agent | 查证结果 | 处理 |
|---|---|---|
| Claude Code | 有：桌面版 Claude Code Haha（`D:\Claude Code Haha\Claude Code Haha.exe`），bash 里 `claude` 是包装函数，调用其内置 `claude-sidecar-x86_64-pc-windows-msvc.exe`，版本 `999.0.0-local`；数据在 `%USERPROFILE%\.claude` | 保留（在用）；magpie 条目隐藏 |
| Air (JetBrains IDEs) | 宿主 IDE（IntelliJ IDEA 2026.3、PyCharm 2026.3）在本机；Air 插件本体已于 2026-12-08 卸载；magpie 留有 `%USERPROFILE%\.jetbrains\acp.json`（26 字节，`{"agent_servers": {}}`） | 保留 IDE；删 acp.json；magpie 条目隐藏 |
| CodeBuddy | 无程序（PATH、npm 全局均无），仅 `%USERPROFILE%\.codebuddy` 配置残留 131K（含 `.mcp.json`、`settings.json`、diagnostics、logs） | 删除残留；magpie 条目隐藏 |
| Codex · WSL Ubuntu | WSL Ubuntu 发行版在（`D:\WSL\Ubuntu\ext4.vhdx` 2.1 GB），但 WSL 内无 node，`which codex` 命中的是 `/mnt/c/.../npm/codex` 的 Windows shim，执行报 `exec: node: not found`；可用 codex 在 Windows 侧（npm 全局 `@openai/codex@0.177.4`，即已接入的 Codex 行） | 清 WSL 内 `~/.codex` 残留；最终卸载 WSL 发行版 |
| Claude Code · WSL Ubuntu | WSL 内无 claude 可执行，只有 `~/.claude`（skills）等配置残留 | 清 WSL 内 `~/.claude` 等；最终卸载 WSL 发行版 |

最终状态：5 个条目已从 magpie Agent 页消失。其中 CodeBuddy、Codex·WSL、Claude Code·WSL 三个在清掉配置目录后 magpie 重新检测不再识别；Claude Code 与 Air 仍被检测到，按 magpie 官方「隐藏」机制折叠为「已隐藏的 Agent (2 个)」。

## 核心方案与决策

1. 查证：逐个查 PATH、npm 全局、安装目录、配置目录、WSL 发行版及内部，不凭 magpie 列表直接判断。
2. 清理分两次用 AskUserQuestion 确认范围：
   - 第一次选「只清残留配置（推荐）」：不删 WSL 发行版、不动 JetBrains IDE、不动 Windows 侧 Claude Code/Codex。
   - 第二次选「全清，含 WSL Ubuntu（推荐）」：卸载 WSL 发行版 + 删 `~/.jetbrains/acp.json` + 清理 agentsHidden 中已不存在的 3 个 ID。
3. magpie 条目删除用其自带隐藏机制（不改程序）：magpie 源码为 `github.com/yetone/magpie`（由 exe 内嵌模块路径 `github.com/yetone/magpie/internal/gui` 定位），设置字段 `AgentsHidden []string`（`internal/settings/settings.go`，json 名 `agentsHidden`）；GUI 管理对话框的「隐藏所选」即写该字段（`POST /api/agents/arrange`）。设置文件 `%USERPROFILE%\.config\magpie\settings.json`，`settings.Load()` 按文件变化重读（filememo），直接改文件即生效。
4. agent id 取自源码：`claude`、`air-ide`、`codebuddy`、`codex@wsl:Ubuntu`、`claude@wsl:Ubuntu`（WSL 后缀格式 `<id>@wsl:<发行版>`，见 `internal/agent/wsl.go`）。
5. 具体操作：
   - `rm -rf ~/.codebuddy`
   - `wsl.exe -d Ubuntu -- rm -rf /home/<用户>/.claude /home/<用户>/.codex /home/<用户>/.agents /home/<用户>/.seedmux`（约 27M）
   - 备份 `settings.json` → `settings.json.bak.agents-hidden`，写入 `"agentsHidden": ["claude","air-ide","codebuddy","codex@wsl:Ubuntu","claude@wsl:Ubuntu"]`
   - `wsl.exe --unregister Ubuntu` → 成功；`rmdir D:\WSL`；删 `%USERPROFILE%\.jetbrains\acp.json` 与空目录 `~/.jetbrains`
   - `agentsHidden` 收敛为 `["air-ide","claude"]`
6. UI 刷新：改 settings.json 后 magpie 当前页未立即更新，切换侧边栏到别的页面再回 Agent 页后生效，截图确认 5 项消失。

## 验证记录

| 检查项 | 方法 | 结果 |
|---|---|---|
| Windows `.codebuddy` 删除 | `ls -d ~/.codebuddy` | No such file【已验证】 |
| WSL 内 4 个残留目录删除 | `wsl -d Ubuntu -- ls -a /home/<用户>` | 只剩 `.bash_logout` `.bashrc` `.cache` `.landscape` `.motd_shown` `.profile`【已验证】 |
| WSL 状态还原 | `wsl --terminate Ubuntu` + `wsl -l -v` | Stopped【已验证】 |
| WSL 发行版卸载 | `wsl --unregister Ubuntu`；`wsl --list --verbose` | 「操作成功完成」；「没有已安装的分发」【已验证】 |
| 目录残留 | `ls -d D:/WSL D:/WSL/Ubuntu ~/.jetbrains` | 均 No such file【已验证】 |
| Ubuntu 商店包 | `Get-AppxPackage *Ubuntu*` | 无输出【已验证】 |
| magpie 隐藏名单 | 读 `settings.json` | `agentsHidden == ["air-ide","claude"]`【已验证】 |
| magpie 界面 | agent-desktop 截图 | 原「未设置」5 项消失，出现折叠「已隐藏的 Agent (2 个)」【已验证】 |
| 备份文件 | `ls` `settings.json.bak.agents-hidden` | 存在【已验证】 |

## 踩坑记录

1. **WSL 里 `which codex` 有输出 ≠ 真装了**：命中的是 `/mnt/c` 的 npm shim，WSL 没装 node，执行报 `exec: node: not found`。判定 WSL 内 agent 可用性必须实跑，不能只看 `which`。
2. **magpie「未设置」列表来自检测本机安装痕迹**：删掉配置目录后重新检测，CodeBuddy、Codex·WSL、Claude Code·WSL 三项自己从列表消失，无需隐藏。
3. **magpie 隐藏 Agent 的官方机制是 `settings.json` 的 `agentsHidden`**：值为 agent id 数组；隐藏不改 Agent 的连接与设置，资源库也不再列出它；效果是折叠为「已隐藏的 Agent (N 个)」，不是彻底删除条目。
4. **改 settings.json 后 UI 不自动立刻刷新**：需切换 magpie 页面（触发 state 重取）才显示新状态。
5. **`claude` 命令是 bash 函数而非独立 CLI**：函数用 `CLAUDE_APP_ROOT` 调 `D:\Claude Code Haha\resources\app.asar.unpacked\src-tauri\binaries\claude-sidecar-x86_64-pc-windows-msvc.exe cli --app-root "$CLAUDE_APP_ROOT"`；`where claude` 找不到文件不代表没装。
6. **`wsl --unregister <发行版>` 删掉发行版与 vhdx 后，`D:\WSL` 空目录仍需另行 rmdir**；BasePath 可查注册表 `HKCU\Software\Microsoft\Windows\CurrentVersion\Lxss`。

## 可复用内容

magpie 隐藏 agent 的 settings 写法（写入前先备份 settings.json，写入后切换 magpie 页面刷新）：

```json
{
  "agentsHidden": ["air-ide", "claude"]
}
```

判定 WSL 内 agent 是否可用（同时看是否命中 `/mnt/c` shim 与是否缺 node，不可原样执行，需替换发行版/命令）：

```bash
wsl.exe -d <发行版> -- bash -lc 'which <命令>; <命令> --version'
```

清理 WSL 内残留目录并停回原状态：

```bash
wsl.exe -d <发行版> -- rm -rf /home/<用户>/.claude /home/<用户>/.codex
wsl.exe --terminate <发行版>
```

卸载 WSL 发行版：`wsl.exe --unregister <发行版>`，再 `rmdir` 其 BasePath 空目录。

## 交付物与关联路径

- 本次无独立交付物，结论全部落在本报告。
- 相关历史任务：
  - `01_任务归档\2026-12-07_AI编程工具清理与关系辨析\01_报告\2026-12-07_AI编程工具清理与关系辨析.md`（Claude Code CLI / cc-haha / Codex / magpie 关系辨析，独立 Claude Code CLI 已卸载）
  - `01_任务归档\2026-12-08_IDE卸载Air插件与回收站修复\01_报告\2026-12-08_IDE卸载Air插件与回收站修复.md`（Air 插件本体已卸载）
  - `01_任务归档\2026-12-12_magpie插件更新失败排查\01_报告\2026-12-12_magpie插件更新失败排查.md`
- 配置备份（用户目录，不入库）：`%USERPROFILE%\.config\magpie\settings.json.bak.agents-hidden`

## 风险与下一步

- **不可恢复**：WSL Ubuntu 发行版及其内数据（2.1 GB）已随 `wsl --unregister` 删除；`~/.codebuddy`、WSL 内 4 个目录、`~/.jetbrains/acp.json` 均为直接删除，未进回收站。
- **恢复 magpie 条目显示**：编辑 `%USERPROFILE%\.config\magpie\settings.json`，从 `agentsHidden` 去掉对应 id（或删整个字段）并刷新 magpie 页面。
- **WSL 现无已安装发行版**：以后要用需重新 `wsl --install <发行版>`。
- **是否建议回写手册**：建议——「magpie 隐藏 Agent 用 settings.json 的 agentsHidden」「WSL 里 which 命中 /mnt/c shim 不等于真装了」「wsl --unregister 后清空 BasePath 空目录」三条有复用价值，可写 `本地AI使用手册\03-通用\`；本轮受归档限制不写，留待用户授权。
