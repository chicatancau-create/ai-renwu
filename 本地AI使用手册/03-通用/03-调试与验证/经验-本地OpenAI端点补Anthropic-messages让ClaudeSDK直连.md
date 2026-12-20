---
title: "给本地 OpenAI 端点补 Anthropic /v1/messages 让 Claude Code SDK/CC GUI 直连"
date: 2026-12-16
domain: common
category: 03-通用/03-调试与验证
status: verified
severity: medium
stack: [Claude Code, claude-agent-sdk, Python http.server, KVMem, magpie, SSE]
tags: [协议转换, Anthropic兼容, SSE流式, 端点路径, 模型校验]
---

# 问题：Claude Code SDK / CC GUI 插件报「selected model may not exist」，本地模型用不上

## 一句话结论

本地服务只讲 OpenAI 协议（`/v1/chat/completions`）、不流式，而 Claude Code SDK 讲 Anthropic 协议（`/v1/messages`）且强制流式；给本地控制台补一个 Anthropic→OpenAI 的转换端点即可直连。**两个必踩的硬点：① claude.exe 请求路径带 query string（`/v1/messages?beta=true`），端点必须按 `path.split("?")[0]` 匹配否则 404；② SSE 响应不能加 `Connection: keep-alive`，且要 `self.close_connection=True` 让客户端在 `message_stop` 后正常结束，否则客户端一直等、表现为「model may not exist」假象。**

## 触发条件与影响

- 项目或功能：VS Code 的 CC GUI 插件（`mossx.vscode-cc-gui`）切到 Claude 模式，想用本机千问4（本地 AI 控制台 `127.0.0.1:18240`，模型 `qwen4-local`，后端 KVMem）。
- 环境与版本：Windows；claude-agent-sdk 自带的 `claude.exe` 2.1.348；本地控制台为 `本地AI控制台.pyw`（Strata/KVMem 统一入口）。
- 触发条件：把插件 base URL 指到本地 18240，选任意模型（如 `claude-fable-5-2` / `group/domestic-mix`）发消息。
- 影响范围：误判为「模型不存在/没权限/网关坏了」，实际是协议 + 路径 + 流式三点没对齐。

## 复现步骤

1. 前置条件：本地控制台 18240 在跑、KVMem 已就绪；`~/.claude/settings.json` 的 `ANTHROPIC_BASE_URL` 指到 `http://127.0.0.1:18240`。
2. 操作或命令：直接 `curl POST /v1/messages`（不带 `?beta=true`）能通；但用真实 `claude.exe -p "say hi"` 或插件发消息 → 报 `There's an issue with the selected model (...)`。
3. 预期结果：请求到达本地端点并流式返回。
4. 实际结果：claude.exe 报了「unrecognized model」警告后仍失败；抓包（起一个转发到 18240 的临时代理）发现 claude.exe 实际发的是 `POST /v1/messages?beta=true`，而端点写死 `self.path == "/v1/messages"` → 404，被客户端包装成「model 问题」。

## 证据

- 临时代理日志：`>>> POST /v1/messages?beta=true`，随后 `<<< ERR 404 {}`（多条重试）。
- 直连对照：`curl POST /v1/messages`（无 query）→ 200 正常；`curl POST "/v1/messages?beta=true"` 在修复前 → `{}`（被旧逻辑当未知路径）。
- claude.exe 基线：同一条 claude.exe 打 magpie 网关 `3425`（Anthropic 协议）→ `exit=0` 正常返回，证明 claude.exe 本身没问题，差异在本地端点。
- 模型名校验：claude.exe 认识 `claude-opus-5-5`/`claude-sonnet-4-5`/`claude-fable-5-2` 等；`claude-sonnet-4-5` 因「已退役」被拒属客户端策略，与端点无关；未声明的自定义模型名只报 warning 不阻断。

## 根因分析

- 已确认的根因：
  1. 本地服务只有 OpenAI 协议端点，没有 Anthropic 的 `/v1/messages`。
  2. 端点路径匹配没考虑 query string：claude.exe 发 `?beta=true`，`self.path == "/v1/messages"` 不成立 → 404。
  3. SSE 流式响应加了 `Connection: keep-alive` 但服务端是 HTTP/1.0，连接不关闭，客户端 `for await` 永远不结束 → 表现为卡住/失败。
- 排除过的假设：不是模型名不存在（端点忽略模型名，固定走 `qwen4-local`）；不是 KVMem 没起（已就绪仍失败）；不是 claude.exe 坏了（打 3425 正常）。
- 问题归属：本地控制台缺 Anthropic 兼容层，本次新增修复。

## 最小修复

在 `本地AI控制台.pyw` 的 `Handler.do_POST` 增加 `/v1/messages` 分支，做 Anthropic→OpenAI 转换：

1. **路径匹配**：`elif self.path.split("?")[0] == "/v1/messages":`（关键，去 query string）。
2. **协议转换**：`system`（字符串或 blocks 数组）→ OpenAI system message；`messages[].content`（字符串或 blocks：text/tool_result）→ 文本拼接；`tools` 定义可忽略（本地模型不真调工具，透传文本即可）。
3. **流式转发**：把转换后的 messages 以 `stream:true` 打 KVMem `18200/v1/chat/completions`，逐行读上游 SSE，映射回 Anthropic 事件：`message_start` → `content_block_start/delta`（thinking 块用 `thinking_delta`、正文用 `text_delta`，块索引按到达顺序懒创建单调递增）→ `content_block_stop` → `message_delta`（带 `stop_reason`）→ `message_stop`。
4. **连接关闭**：流式响应头不加 `Connection: keep-alive`，设 `self.close_connection = True`，让客户端在 `message_stop` 后结束。
5. **非流式**：同样读上游 SSE 但聚合成单个 Anthropic message 对象返回（`content` 含 thinking+text 两块）。

插件侧：`~/.claude/settings.json` 的 `ANTHROPIC_BASE_URL` 设为 `http://127.0.0.1:18240`（**不带 `/v1`**，SDK 会拼 `baseURL + /v1/messages`），`ANTHROPIC_AUTH_TOKEN` 设任意占位值（本地无鉴权）。

## 验证记录

- [x] 语法检查：`python -c "import ast; ast.parse(...)"` → 语法OK。
- [x] 端点直测（非流式）：`curl POST /v1/messages` 返回 `{"type":"message",...,"content":[{"type":"thinking",...},{"type":"text",...}]}`。
- [x] 端点直测（流式）：事件序列 `message_start → content_block_start → …delta → content_block_stop → message_delta → message_stop`，curl 2.9s 正常退出。
- [x] 带 `?beta=true`：修复后返回正常 message。
- [x] 真实 claude.exe 端到端：`claude-fable-5-2` → `exit=0`「你好！」；`group/domestic-mix` → `exit=0`「你好，我在。」。
- [x] 真实 Anthropic SDK（`@anthropic-ai/sdk` 的 `messages.create({stream:true})`）→ `EVENTS 22 / THINK_LEN 53 / TEXT "Hi there!"`，流正常结束。

## 可复用规则

- 给 Claude Code / CC GUI 接任何「只讲 OpenAI 协议」的本地或第三方网关，中间必须有 Anthropic `/v1/messages` 兼容层，且要支持**流式**（SDK 默认流式、长回复强制流式）。
- 自写 Anthropic 兼容端点：**路径匹配一律 `path.split("?")[0]`**，claude.exe 会带 `?beta=true`。
- 自写 SSE：HTTP/1.0 的 `http.server` 上**不要加 `Connection: keep-alive`**，流结束要关连接（`close_connection=True`），否则客户端挂起、错误信息会伪装成「模型不存在」。
- base URL 写法：SDK 是 `baseURL + "/v1/messages"` 拼接，base 写 `http://host:port`（不带 `/v1`），写成 `.../v1` 会变 `/v1/v1/messages`。
- 判断「请求到底到没到端点」：起一个转发到目标端口的临时代理（`http.server` 记 `self.path` 和响应码），比看客户端文案可靠——客户端会把 404 包装成「model 问题」误导排查。

## 适用范围与不适用范围

- 适用：任何要接 Claude Code SDK / claude.exe / CC GUI 的本地或第三方 OpenAI 兼容网关；本机 `本地AI控制台.pyw` 的 18240 统一入口。
- 不适用：原生讲 Anthropic 协议的网关（如 magpie 3425）不需要转换层；纯 OpenAI 客户端（不讲 Anthropic 协议）用不到 `/v1/messages`。

## 剩余风险

- KVMem 会自己退出（测试中出现多次），用前须确认控制台「已就绪」，否则端点返回 503「模型未启动，正在自动启动」。
- 转换层不真解析 `tools`/`tool_use`，本地模型不会真正调用工具（只作文本对话），Agent 类强工具场景不适用。
- claude.exe 的「模型退役」策略（如 `claude-sonnet-4-5` 已退役被拒）属客户端行为，与本端点无关，选当前有效模型名即可。

## 关联

- 相关记录：[[踩坑-第三方Claude客户端自带服务商配置切全局路由无效]]（同属「客户端自带服务商/自定路由」排查）
- 相关分类：[[03-通用/03-调试与验证/README|调试与验证]]
- 相关代码、命令或文档：`本地AI控制台.pyw` 的 `_handle_anthropic_messages`；临时抓包代理模式（`http.server` + `urllib` 转发并记 `self.path`）
