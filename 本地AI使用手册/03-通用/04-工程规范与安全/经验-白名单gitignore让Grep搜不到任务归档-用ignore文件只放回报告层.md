---
title: "白名单 .gitignore 让 Grep 搜不到任务归档——用 .ignore 只放回报告层"
date: 2026-12-01
domain: common
category: "工程规范与安全"
status: verified
severity: medium
stack: [ripgrep, git, Windows]
tags: [gitignore, ignore, ripgrep, Grep, 检索, 工作区]
---

# 经验：白名单 .gitignore 让 Grep 搜不到任务归档，用 .ignore 只放回报告层

## 一句话结论

ripgrep（各 Agent 的 Grep 工具底层）默认遵守 `.gitignore`；仓库用白名单 `/*` 屏蔽了 `01_任务归档/` 内容，结果 122 个任务的报告对 Grep 全部隐身。根目录加 `.ignore`（优先级高于 `.gitignore`，只影响搜索、不影响入库），放开 `01_任务归档/*/01_报告/` 与任务根层 `*.md` 即可。

## 触发条件与影响

- 项目或功能：`G:\AIrenwu` 多智能体共用工作区
- 环境与版本：ripgrep 15.1.0；`.gitignore` 为白名单模式（`/*` + `!/xxx/`）
- 触发条件：白名单把某个目录整体排除出 git，同时又希望 Agent 能搜它的内容
- 影响范围：Agent 找「以前怎么做的」时 Grep 零命中，只能手翻或 `find`

## 复现步骤

1. `rg --files 01_任务归档 | wc -l` → `1`（只有放行的 README.md）。
2. `rg -l WindowCenter` 搜不到 `2026-10-10_桌面核心脚本\01_报告\` 里明确写了它的报告。

## 证据

- 加 `.ignore` 前：`rg --files` 全仓 483 个，`01_任务归档` 1 个。
- 加 `.ignore` 后：全仓 646 个，`01_任务归档` 164 个且**全部位于 `01_报告/` 或任务根层**；`02_证据日志` 命中 0；其它目录计数不变（482 → 482）。
- `rg -l WindowCenter` 0.08 秒命中 5 份报告。

## 根因分析

- 已确认的根因：ripgrep 按 `.gitignore` 过滤；白名单写法 `/01_任务归档/*` 把每个任务夹整体忽略。
- 排除过的假设：不是 Grep 工具故障、也不是中文路径问题（`rg --files 本地AI使用手册` 正常列出 320 个）。
- 问题归属：仓库设计（白名单）与搜索工具默认行为叠加。

## 最小修复

根目录新增 `.ignore`：

```gitignore
!/01_任务归档/*/
/01_任务归档/*/*
!/01_任务归档/*/01_报告/
!/01_任务归档/*/*.md
node_modules/
*.mp4
*.exe
*.dll
*.zip
```

同一文件内后写的规则优先；`.ignore` 整体优先于 `.gitignore`。不改 `.gitignore`，入库范围不变。

## 验证记录

- [x] 前后 `rg --files` 计数对比（见证据）
- [x] 抽查 `02_证据日志`、`04_产物`、备份层均未进入检索
- [x] `git status` 不受影响（`.ignore` 本身入库，需在白名单加 `!/.ignore`）

## 可复用规则

仓库用白名单 `.gitignore` 时，先问「被排除的目录 Agent 要不要搜」；要搜就用 `.ignore` 精确放回**文本报告层**，别放回证据日志、产物、备份、依赖目录（慢搜 + 二进制噪音 + 可能跟随 Junction）。报告写进 `01_报告/`，别人才搜得到。

## 适用范围与不适用范围

- 适用：ripgrep、fd、ag（都读 `.ignore`），以及基于 ripgrep 的 Agent Grep 工具。
- 不适用：只认 `.gitignore` 或自带忽略规则的搜索工具；`git grep`（只搜已跟踪文件）。

## 剩余风险

`rg --no-ignore` 或工具自带「忽略 .ignore」选项时会回到全量搜索；`03_备份` 里有指向活体依赖的 Junction，任何放开 `03_备份` 的改动前先确认搜索工具不跟随链接。

## 关联

- 相关记录：[[规则-工作区大纲与归类铁律]]（目录大纲的早期版本；现行权威规范为工作区根 `.agents/rules/workspace.md`）
- 相关代码、命令或文档：`G:\AIrenwu\.ignore`、`01_任务归档\2026-12-01_工作区整体优化\01_报告\2026-12-01_工作区整体优化.md`
