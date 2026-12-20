---
title: "本地模型会话记录归口：SessionEnd 钩子按 message.model 判定，自动分编程类/文学类"
date: 2026-12-16
domain: common
category: 调试与验证
status: verified
severity: medium
stack: [Claude Code, CC-Haha, CC GUI, SessionEnd钩子, node, jsonl]
tags: [本地模型, qwen4-local, 会话记录, SessionEnd, hooks, settings.json, 归口, 本地AI工作区]
---

# 问题：怎么让「本地模型」产生的会话记录只落到 `G:\本地AI工作区` 并自动分类

## 一句话结论

Claude Code 系会话记录默认在 `<配置目录>\projects\<项目目录>\<sessionid>.jsonl`，不会因结束对话/关插件自动删除（设计上默认清理 30 天前的旧记录，但本机实测不生效）。要「只收本地模型记录」，用 `SessionEnd` 钩子读 transcript 里全部 `message.model`：出现本地模型名（`qwen4-local`）且不含云端模型名才移动到 `G:\本地AI工作区\<编程类|文学类>\`，按 cwd + 前 10 条用户消息的关键词分类；云端模型静默跳过。

## 触发条件与影响

- 项目或功能：Claude Code CLI / VS Code CC GUI 插件（配置目录 `D:\DevCache\.claude`，经 `C:\Users\<用户名>\.claude` 符号链接）与 CC-Haha 桌面版（`E:\cc-haha`）
- 环境与版本：Windows 11；本地模型端点 `http://127.0.0.1:18240`（模型名 `qwen4-local`）
- 触发条件：会话结束（SessionEnd 事件）；手动跑 `sort-transcript.js --scan`
- 影响范围：仅移动命中本地模型的 jsonl；云端模型记录（`claude-opus-5-5`、`deepseek-v4.1-flash`、`group/domestic-mix` 等）原地不动

## 复现步骤

1. 前置条件：本机存在两处 projects 目录（`D:\DevCache\.claude\projects`、`E:\cc-haha\projects`）
2. 操作：`node sort-transcript.js --scan --dry-run <projects目录>`
3. 预期结果：仅本地模型 jsonl 被标为「本地模型 → 编程类/文学类」，其余输出「跳过 非本地模型」
4. 实际结果：扫描 21 个 jsonl 只有 1 个命中（`C--Users-<用户名>__3bf39af5-...jsonl`，用户消息为 你好/ok?/卡了 → 文学类），其余 20 个云端记录全部跳过

## 证据

- 记录位置：`C:\Users\<用户名>\.claude` 是指向 `D:\DevCache\.claude` 的符号链接；`E:\cc-haha\projects` 为 CC-Haha 桌面版记录
- 本地模型判定实测：`grep -rhoE '"model":"[^"]*[Qq]wen[^"]*"' .../projects` 命中 `qwen4-local` 4 次、`qwen38-flash`（云端）5 次
- 干跑输出：`[dry-run] 本地模型 → 文学类: .../3bf39af5-....jsonl`；云端文件输出 `[跳过] 非本地模型 ... (models: claude-opus-5-5, <synthetic>)`
- 钩子模拟（与 settings 注册命令相同，stdin 传 `transcript_path`）3 用例 PASS：本地+代码报错→编程类；本地+写诗→文学类；云端→跳过不动；退出码均 0
- 迁移后：D 盘 11→10 个 jsonl，E 盘 10 个不变；目标 `G:\本地AI工作区\文学类\C--Users-<用户名>__3bf39af5-....jsonl` 存在
- 两处 settings 改后 `python -m json.tool` 均通过

## 根因分析

- 已确认的根因：
  1. Claude Code 的会话记录路径由 `CLAUDE_CONFIG_DIR`（或默认 `~/.claude`）下的 `projects\` 决定，没有单独的「记录目录」配置项；本机两套客户端各有一份 projects 目录。
  2. 记录里 `message.model` 才是实际用过的模型名；`settings.json` 的 `ANTHROPIC_BASE_URL` 只能说明当前配置指向本地端点，不能代表历史会话（同一配置目录下历史会话多数是云端模型）。
- 排除过的假设：`settings.json` 指向本地端点 ≠ 该配置目录的记录全是本地模型（实测 11 个里仅 1 个是 `qwen4-local`）；结束对话/关插件不会清记录。
- 问题归属：环境/工具机制（无按模型分流记录的原生能力）。

## 最小修复

1. 建 `G:\本地AI工作区\{编程类, 文学类, 工具}` 与 `README.md`。
2. 写 `G:\本地AI工作区\工具\sort-transcript.js`（node）：
   - `LOCAL_MODELS = ['qwen4-local']`；`isLocal = 出现本地模型名 && 不含其他非 <synthetic> 模型名`
   - `CODE_KEYWORDS`（代码/工程/调试/报错/脚本/vue/python/git…）命中 cwd 或前 10 条用户消息 → `编程类`，否则 `文学类`
   - 移动为 `G:\本地AI工作区\<分类>\<原项目目录名>__<sessionid>.jsonl`；支持 `--dry-run`、`--scan <目录>`、`--from-hook`
3. 两处 `settings.json` 的 `hooks.SessionEnd` 追加：
   `D:/nodejs-current/node.exe "G:/本地AI工作区/工具/sort-transcript.js" --from-hook`（备份 `settings.json.bak-localworkspace-20261216`）。

## 验证记录

- [x] 静态/语法：node 直接运行无报错；两处 settings.json `json.tool` 通过
- [x] 干跑与正式扫描：本地命中 1 个归口、云端 20 个跳过
- [x] 钩子命令模拟：3 用例 PASS，退出码 0，测试产物已清理
- [ ] 真实会话结束时 CC-Haha 自动触发：未执行（无 CLI 入口起本地模型会话，待下次本地模型会话自然结束实证）

## 可复用规则

1. **判定「本地模型记录」看记录内容，不看配置**：解析 jsonl 的 `message.model`；有本地模型名且无云端模型名才算本地。新本地模型（如 KVMem）要加进 `LOCAL_MODELS`。
2. **给 Claude Code 系做「按模型分流记录」**：没有原生配置项，用 `SessionEnd` 钩子 + stdin 的 `transcript_path` 在会话结束时移动最省事；云端记录不动。
3. **Windows 下测钩子 stdin 必须传 Windows 路径**：Git Bash 的 `/tmp/...`、`/d/...` 喂给 Windows 版 node 会「文件不存在」；用 `os.path.abspath` 或 `cygpath -w` 构造。
4. **记录不会自动清**：关插件/结束对话都不删；默认 30 天清理不可靠（实测 10 月的 jsonl 仍在）。要清就手动删（先关占用会话）。

## 适用范围与不适用范围

- 适用：Claude Code CLI / CC GUI 插件 / CC-Haha 桌面版在 Windows 上的会话记录归口；任何按 `message.model` 做筛选的 jsonl 处理
- 不适用：需要按会话中途切换模型做部分归档的场景（本脚本整文件判定：只要出现云端模型即跳过）；非 Claude Code 格式的记录

## 剩余风险

- 真实 CC-Haha 会话结束触发未实证，下次本地模型会话后需复查文件是否自动出现在 `编程类/` 或 `文学类/`。
- 分类是关键词规则，边界样本可能误分；关键词表在脚本顶部可调。
- 若会话内混用本地与云端模型，整文件被判为云端而跳过归口（按「不是本地模型别放进去」的保守口径）。

## 关联

- 相关记录：[[踩坑-CC-Haha钩子在Windows由bash执行-PowerShell写法报错改cmd.exe双斜杠c]]、[[经验-本地OpenAI端点补Anthropic-messages让ClaudeSDK直连]]
- 相关分类：`03-通用/03-调试与验证`
- 相关代码、命令或文档：`G:\本地AI工作区\工具\sort-transcript.js`、`G:\本地AI工作区\README.md`、`D:\DevCache\.claude\settings.json`、`E:\cc-haha\settings.json`、任务报告 `01_任务归档/2026-12-16_本地AI工作区会话记录归口/01_报告/2026-12-16_本地AI工作区会话记录归口.md`
