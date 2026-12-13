---
title: "CC Switch 配置 Codex Fast 后核对完成档位"
date: 2026-12-02
domain: common
category: 调试与验证
status: verified
severity: low
stack: [Codex, CC Switch, Responses API]
tags: [Fast, service-tier]
---

CC Switch 4.0.46 按供应商的模型行配置 `fast: true`。使用原生 Responses 协议时，Codex 用户配置可以用 `service_tier = "fast"` 设默认，模型目录还需要声明 `additional_speed_tiers: ["fast"]` 和 `service_tiers` 中的 `priority` 档。通过 `codex debug models` 可检查 Codex 实际加载的目录。

排查时用临时回环监听确认客户端请求体含 `service_tier: "priority"`，然后检查当前线路的 `response.completed.response.service_tier`。本机回环测试确认 Codex 发送 `priority`，同一中转线路对 Astra、Sol 的完成响应均报告 `default`。这一判据适用于会在完成响应中报告实际档位的上游。中转内部处理仍待验证。
