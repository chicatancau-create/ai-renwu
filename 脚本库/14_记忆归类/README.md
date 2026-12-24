# 14_记忆归类

工作区知识图谱（graphify）与 cc-haha 记忆库的维护脚本。入口见 `AGENTS.md`「记忆归类入口」，流程见 `本地AI使用手册\90-模板\记忆归类提示词.md`。

| 脚本 | 作用 | 用法 |
|---|---|---|
| `update-graph.ps1` | 图谱增量更新：`-Scope code`（本地 AST，0 token）/ `docs`（走本机 magpie 网关语义抽取）/ `all` / `archive -Task 名`（归档收尾，只增量本次报告；归档图仅收 `01_报告/*.md`；默认快速模型、不重聚类，无变化跳过）/ `memory`（memory 目录单独建图并合并为 `merged-graph.json`）。合并后自动刷新 `GRAPH_REPORT.md` / 标签 / 分析侧车 | `pwsh -NoProfile -File 脚本库\14_记忆归类\update-graph.ps1 -Scope all` |
| `refresh-graph-report.py` | 由现有图生成 `GRAPH_REPORT.md`、`.graphify_labels.json`、`.graphify_analysis.json`，不重聚类、不改 graph.json | `python refresh-graph-report.py <graph.json> <root> <report.md> <labels.json> [cost.json ...]` |
| `check-graph.ps1` | 只读体检：产物是否存在、节点/边/社区数、大小、是否过期 | `pwsh -NoProfile -File 脚本库\14_记忆归类\check-graph.ps1` |
| `tidy-memory.ps1` | 记忆库整理：`-Backup` 备份到 `03_备份\cc-haha-memory_<YYYYMMDD>\`；检查过长、内容重复、`MEMORY.md` 索引不一致；不自动删除 | `pwsh -NoProfile -File 脚本库\14_记忆归类\tidy-memory.ps1 -Backup` |

约定：
- 图谱产物在 `graphify-out/`（根目录，可重建、不入库），排除规则在根 `.graphifyignore`。
- 文档语义抽取走本机 magpie 网关（`ANTHROPIC_BASE_URL`），`ANTHROPIC_API_KEY` 取 `ANTHROPIC_AUTH_TOKEN`；`GRAPHIFY_CLAUDE_PROMPT_CACHE=0`、`GRAPHIFY_QUERY_LOG_DISABLE=1`。
- 不改源文件、不删源文件、不改归档/手册内容、不做 git 提交推送；删除记忆条目先列清单问用户。
