---
title: "magpie「编辑模型」接本地千问4：走统一入口 18240 + qwen4-local，额外请求参数留空"
date: 2026-12-16
domain: common
category: 调试与验证
status: needs-review
severity: low
stack: [magpie, 本地AI控制台 18240, KVMem, Strata, Qwen4]
tags: [本地大模型, 统一入口, qwen4-local, magpie, 模型配置, 最大输出Tokens]
---

# 问题：magpie「编辑模型」框接本地千问4 怎么填

> `needs-review`：填法来自既有约定与项目记忆，尚未点「测试连接」实测。

## 一句话结论

magpie「编辑模型」框接本地千问4，按统一入口填 **Base URL `http://127.0.0.1:18240/v1` + 模型代码 `qwen4-local`**，API Key 与「额外请求参数」留空；最大输出 Tokens 填 **4096 够用，上限可给 8192**（取决于后端模式）。

## 触发条件与影响

- 项目或功能：magpie 的「模型管理 → 编辑模型」弹窗（供应商选「本地部署」）
- 环境与版本：本机本地 AI 控制台统一入口 18240（后端为 KVMem 或 Strata，由控制台首页「模式 × 上下文」决定）
- 触发条件：在 magpie 里重新加/改本地千问4 模型；或截图上仍是旧填法（直连 KVMem `18200/v1` + `kvmem-polystrata-qwen4`）
- 影响范围：只影响 magpie 这一个客户端的模型配置

## 填法

| 字段 | 填法 |
|---|---|
| 供应商 / 服务商 | 本地部署（Ollama / LM Studio 等本机服务，无需 API Key） |
| 使用场景 | 文字生成（续写、建书、对话） |
| 模型名称 | Qwen4 本地（显示名，随意） |
| 模型代码 | `qwen4-local` |
| Base URL | `http://127.0.0.1:18240/v1` |
| API Key | 留空（编辑状态下「留空则不修改」） |
| 最大上下文 | 262144 可以 |
| 最大输出 Tokens | 4096（上限可给 8192） |
| 思考模式 | 跟随模型默认 |
| 额外请求参数 | 留空 |

## 要点与边界

1. **为什么走 18240 而不是 18200**：外部软件统一接本地AI控制台入口 `18240/v1` + 模型 `qwen4-local`；直连 `18200/v1` + `kvmem-polystrata-qwen4` 也能跑，但切 Strata 时还得回来改 Base URL 和模型代码。
2. **额外请求参数里的 `{"chat_template_kwargs":{"enable_thinking":false}}` 是 KVMem 专用关思考参数**：统一入口转给 Strata 引擎时可能不被识别或报错（**推断，未实测**），建议清空；想关思考在控制台切对应模式。
3. **最大输出 Tokens 只是请求上限**，不生成不耗资源。4096 各档都稳；8192 取决于后端模式——KVMem speed 档默认输出上限是否为 4K 未核实（推断，可能被截断或报错），Strata 各档无问题。
4. **速度现实**：本地 decode 约 50–70 tok/s，真写满 8192 tokens 需 2–3 分钟；日常问答用不到，写长文/长代码才碰到。
5. **测试连接前**须先启动后端引擎（服务默认停止），否则测试失败。

## 验证记录

- [ ] 格式化或静态检查：不适用
- [ ] 类型检查或编译：不适用
- [ ] 单元、集成或端到端测试：未执行（未点测试连接、未发实际请求）
- [ ] 构建：不适用
- [ ] 启动或手动回归：未执行

## 可复用规则

在 magpie 模型编辑框接本地千问4：Base URL 填 `http://127.0.0.1:18240/v1`、模型代码填 `qwen4-local`、API Key 与额外请求参数留空、最大输出填 4096。适用条件：本机本地AI控制台（18240）在跑、后端引擎已启动。例外：若明确要直连 KVMem，才填 `http://127.0.0.1:18200/v1` + `kvmem-polystrata-qwen4`。

## 适用范围与不适用范围

- 适用：magpie 接本机本地千问4（统一入口 18240）
- 不适用：接云端模型、接 CC GUI / Claude Code SDK（那条走 Anthropic 协议，见关联记录）

## 剩余风险

填法实际测试连接结果、`chat_template_kwargs` 对 Strata 的影响、KVMem speed 档输出上限均未实测。

## 关联

- 任务归档：`01_任务归档\2026-12-16_magpie模型编辑接本地千问4\01_报告\2026-12-16_magpie模型编辑接本地千问4.md`
- 相关记录：`经验-Strata5070Laptop复现Qwen4极速方案与默认即最优`（18240 统一入口 + qwen4-local）、`经验-本地OpenAI端点补Anthropic-messages让ClaudeSDK直连`（CC GUI 走 Anthropic 协议）
- 相关分类：`03-通用\03-调试与验证`
