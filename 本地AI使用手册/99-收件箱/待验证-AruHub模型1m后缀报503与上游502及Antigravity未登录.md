---
title: "cc-switch 里 AruHub 模型测试报 502/503，Antigravity 显示需要登录"
date: 2026-12-01
domain: common
category: 99-收件箱
status: needs-review
severity: medium
stack: [CC Switch, AruHub, Antigravity CLI, Anthropic 兼容中转]
tags: [上游故障, 模型名后缀, ACP登录, 判据分层]
---

# 现象

用户截图（cc-switch 设置 → 模型配置）两处红字：

1. 供应商 `AruHub zhoumoyukuai`（`https://api.aruhub.com`，模型显示 `claude-opus-5-5`）测试失败：
   `连接失败: Upstream service temporarily unavailable (request id: ...)`。
2. 下方「本地 Agent API 代理」里 Antigravity 标「需要登录」，提示先跑 `agy acp --login`。

## 实测证据（2026-12-01 16:38–16:45）

- `curl https://api.aruhub.com/v1/models` 不带密钥 → 401；根路径 → 200。出口链路通，不是本地断网。
- 用 cc-switch 库中 AruHub Claude 供应商的 key（不回显）打最小 `POST /v1/messages`：
  - `GET /v1/models` → 200，模型列表只有 `claude-opus-5`、`claude-opus-5-5`。
  - `claude-opus-5-5` 5 发：`200, 502, 502, 502, 502`；502 body 为 `Upstream service temporarily unavailable (request id: ...)`。
  - `claude-opus-5-5[1m]` 5 发：全部 `503 model_not_found / No available channel for model claude-opus-5-5 in the selected group`。
  - `claude-opus-5` 5 发：全部 502。
  - 说明：**上游通道当时大面积不可用（502），且 `[1m]` 后缀稳定 503**；两者成因不同，不能合并叫「线路不通」。
- 对照：cc-switch 内 `Claude Official`（`https://api.pateway.ai/v1`）同法打 `claude-opus-5-5` → 200。可作临时切换目标。
- 同库 codex 版 aruhub 供应商 `provider_health.last_error` 为 2026-11-29 的 `insufficient_user_quota / Wallet balance exhausted`，属另一账号/额度问题，别和本次 Claude 502 混为一谈。
- `agy --version` → 1.5.21（PATH 上是 `D:\agy\bin\agy`）；`agy models` → `Error: Please sign in to view available models.`；本机 `~/.config/antigravity-cli`、`%APPDATA%\antigravity-cli`、`%LOCALAPPDATA%\antigravity-cli` 均不存在 ⇒ 确实未登录。
- cc-switch 日志显示 16:27–16:32 用户连续通过深链切换多个 AruHub provider，最后一次切到 `aruhubzhoumoyukuai-1796113876921`。

## 推断与建议（修复未执行，故留收件箱）

- 502 是 AruHub 自身上游通道临时故障，本机改配置救不了；等其恢复或切到可用供应商。
- AruHub 供应商配置里 `ANTHROPIC_MODEL` / `ANTHROPIC_DEFAULT_*_MODEL` 都写了 `claude-opus-5-5[1m]`，但该中转的模型表无 `[1m]` 变体，实测稳定 503。建议把这些值改为 `claude-opus-5-5`。
- Antigravity 需要在终端交互完成 Google 登录：`agy acp --login`，成功后回 cc-switch 点「刷新状态」；AI 不能代跑交互 OAuth。
- 不要在 cc-switch 运行时直接 `UPDATE cc-switch.db`（ handbook 既有结论：会撞锁/写坏）；改配置走 UI 或先退应用再改。

## 升级为 verified 的判据

- [ ] 用户/操作者把 `[1m]` 后缀去掉后，同一供应商测试连续多次 200；
- [ ] 或 AruHub 上游恢复后重测并记录 200/502 比例；
- [ ] `agy acp --login` 完成后 `agy models` 能列出模型且 cc-switch 状态变「已登录」。
