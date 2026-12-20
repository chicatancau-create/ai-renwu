---
title: "KVMem 本机 8G 显存 Qwen4 分层部署与 256K 验收：质量档读长文更快，Host KV 不必拉满"
date: 2026-12-14
domain: common
category: 调试与验证
status: verified
stack: [KVMem v0.20.poly2, Qwen4-35B-A3B, RTX 5070 Laptop, Windows 11]
tags: [本地大模型, KVMem, PolyStrata, MoE, KV分层, 256K, Agent, 性能调优]
---

# KVMem 本机 8G 显存 Qwen4 分层部署与 256K 验收

## 一句话结论

本机 32 GB RAM / RTX 5070 Laptop 8 GB 可以用 KVMem 跑 Qwen4-35B-A3B Q4_K_M：默认选 **MTP3 + Q8 KV + Host 8 GiB + Speed**；长文/Agent 选 **Quality（32K/4K、Prefill 2048）**，实测读长文比 Speed 快约 50%。Host KV 不必拉到 12 GiB，8 GiB 已能完成 256K 档召回。

## 事实与验证

- 权重：Qwen4-35B-A3B UD-Q4_K_M 两个分片共 32.77 GiB，主权重 22.039 GiB + n-gram 10.729 GiB，后者走 NVMe 按需读取；不是整份都进显存。
- 运行时：KVMem v0.20.poly2，PolyStrata `qwen4exp`，模型体检识别 912 tensors、2 分片、内置 MTP。
- 基线三轮 decode：41.8 / 59.6 / 71.9 tok/s，对应 TTFT 1.542 / 0.432 / 0.346 s；专家缓存热身会让后轮明显变快。
- 长文真实累计输入约 261,060 token（为后端最低 1024 token 生成空间留余量），Speed 最终段 1131.9 tok/s、Quality 最终段 1733.2 tok/s；ALPHA/BETA/GAMMA 三针均逐字命中。
- Agent 工具调用→工具结果回填→后续历史引用全流程通过；最终一轮 TTFT 0.452 s、decode 63.7 tok/s。
- 另有 38 组短文三轮矩阵、MTP2/3 对照、Host 4/8 GiB 对照，证据见任务目录。

## 必守口径

1. **长文必须区分累计 token 与当轮新增 token**。不能拿复用 131K/196K 历史后的 prefill 速度说成整段从头读取速度。
2. **最低生成空间是 1024 token**。不能只留 8/152 token 就说“256K 能问答”；验收做到约 261,060 token 并三针召回。
3. **medium 不是这个模型的独立档**。体检给出 low/high/xhigh，配置 medium 会映射为 high；按真实档位比较。
4. **MTP4 非法**。Qwen4 内置 MTP 合法档是 0–3；DMTP 属外部权重路线，不等于把内置 MTP 调到 4。
5. **Host 12 GiB 不是越大越好**。本机短文无收益且 RAM 更紧；Host 4 GiB 也可通过 256K，但最终段比 Host 8 慢约 9%。
6. **判走 GPU 不只看面板**。要检查真实 `--kvmem-*` 命令、GPU 专家/KV 分层与进程显存，不能把 32.77 GiB 文件大小当显存需求。

## 使用与稳定建议

- 服务只监听 `127.0.0.1`，后台 `-NoBrowser`，默认不注册开机自启。
- 模型运行前关闭不需要的大内存/大显存程序；长文拉满后物理 RAM 余量可能只有约 1–3 GiB。
- Agent 多轮用 `kvmem.conversation_id` 或 `prompt_cache_key`，同一任务复用同一 ID，不同项目不共用。
- 运行时首次 `-Check` 会让 Python 重新生成 `.pyc`，包内 SHA256SUMS 中这些派生缓存随后不同属预期，不应当成源码/二进制被篡改。
- 以实际 `monitor.ttft_ms`、`timings.prompt_per_second`、`predicted_per_second` 为指标；不要从不存在的 `time_to_first_token` 读 TTFT。

## 证据与适用范围

完整报告、矩阵、原始监控、错误与配置：`01_任务归档/2026-12-14_KVMem部署与性能极限调优/`。使用说明与启停入口：该任务 `04_产物/`。

适用于本机 KVMem/PolyStrata 同版本 Qwen4 MoE 分层部署与长文验收，不外推为其它模型/硬件的保证，也不把官方 8 GB 35W 卡自报速度当本机结果。

## 接入 CC GUI / Codex CLI（2026-12-15 补）

- 新版 codex CLI（0.179）**只认 `wire_api = "responses"`**，写 `"chat"` 会直接报 `wire_api = "chat" is no longer supported` 退出；KVMem 的 `/v1/responses` 接口可用。
- `env_key = "OPENAI_API_KEY"` 这行要删（否则报 Missing environment variable）；KVMem 不校验鉴权，也不校验模型名（填 gpt-5.6-sol 也能跑）。
- CC GUI（mossx.vscode-cc-gui）的 CODEX_HOME 是 `D:\DevCache\.codex`（与 `C:\Users\Admin\.codex` 同一份文件），供应商模板另存在 `C:\Users\Admin\.codemoss\config.json` 的 configToml 字符串里——**三处要同步改**，否则切换供应商会把旧值写回 config.toml。
