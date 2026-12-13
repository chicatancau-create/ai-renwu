---
title: "headroom 省 token 现在串在 cc-haha + magpie 前面，cc-switch 守护已废弃"
date: 2026-12-13
updated: 2026-12-13
domain: common
category: 03-通用/03-调试与验证
status: deprecated
superseded_by: 规则-headroom已移除-直连magpie并停整套部署
severity: high
stack: [headroom-ai, cc-haha, magpie, Windows]
tags: [省token, 代理链路, headroom, magpie, cc-haha, wire_guard, 重构]
---

# 规则：headroom 现在串在 cc-haha(客户端) 与 magpie 之间，cc-switch 那套守卫已删

> 本条取代 2026-11-15 的 [[规则-headroom省token串在ccswitch前面并加接线守护]]。cc-switch 已弃用、15721 已死，旧链路与旧守护作废。

## 一句话结论

链路是 **Agent(cc-haha) → headroom:8787 → magpie:3425 → 上游**。

- headroom 侧：`C:\Users\Admin\.headroom\deploy\default\manifest.json` 的 `proxy_args` 里
  `--anthropic-api-url http://127.0.0.1:3425`、`--openai-api-url http://127.0.0.1:3425/v1`
  （`ensure-headroom.ps1` 的 `ANTHROPIC_TARGET_API_URL` / `OPENAI_TARGET_API_URL` 同步）。
- 客户端侧：`E:\cc-haha\cc-haha\providers.json` 里 Magpie 的 `baseUrl` 指向 `http://127.0.0.1:8787`。
- 不再有 cc-switch：`127.0.0.1:15721` 已无监听；`wire_guard.py` 的 cc-switch BASE_URL 守卫已于 2026-12-13 删除。

## 触发条件与影响

- 2026-12-13 前：客户端用 cc-switch（15721）切供应商，headroom 8787 串在其前。
- 之后：客户端换 cc-haha + magpie。若只把 cc-haha 的 baseUrl 指向 magpie(3425) 而不接 headroom，
  请求会**静默绕过压缩**——不报错，只是 `savings_events.jsonl` 不再新增、`proxy-8787.log` 不再出现 `forwarder` 记录。
  2026-12-13 实测曾空转 8 天（最后一次真实压缩停在 2026-12-05）。

## 怎么改 / 怎么重启（实测）

1. 改上游：编辑 `manifest.json` 的 `proxy_args` 两处 15721→3425，及 `ensure-headroom.ps1` 两个 `TARGET_API_URL`。
2. 重启 headroom：`taskkill /T /F /PID <headroom.exe 根 PID>` → 立即跑
   `C:\Users\Admin\.headroom\deploy\default\ensure-headroom.ps1`（它会 `headroom install agent ensure`）→ 轮询 `http://127.0.0.1:8787/health`。
3. 改客户端：`providers.json` 的 Magpie `baseUrl` → `http://127.0.0.1:8787`（cc-haha 可能缓存，必要时重启 cc-haha 或在界面确认一次）。

## 验证「压缩真的在走」

- `C:\Users\Admin\.headroom\savings_events.jsonl` 出现**当天**新行，`client=claude-code`、`pid=<headroom proxy pid>`、`saved>0`。
- `C:\Users\Admin\.headroom\logs\proxy-8787.log` 出现
  `event=outbound_request ... path=http://127.0.0.1:3425/v1/messages body_mutated=true`。
- `GET http://127.0.0.1:8787/health` 里 `checks.upstream.url=http://127.0.0.1:3425`、`status=healthy`。
- 注意：`Get-NetTCPConnection` 采样瞬间 8787 可能「无 Established 连接」——请求是短连接，**不能据此判没在用**，要看 savings 新行。

## 坑

- **pythonw 路径带 `python\` 子目录**：正确是
  `C:\Users\Admin\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\pythonw.exe`，
  少了 `python\` 会「系统找不到指定的文件」。`headroom-autostart.vbs` 里用的就是带 `python\` 的正确路径。
- 本机 `schtasks /create` 一律被拒，自启只能走启动文件夹（`headroom-autostart.vbs`、`proxy-guard-autostart.vbs`）。
- headroom 的 `install agent` 只有 `ensure`/`run`，没有 `stop`/`restart`；重启只能杀进程树再 `ensure`。

## 守护职责变化（wire_guard.py 2026-12-13 重构）

- 删除了「cc-switch BASE_URL 守卫」（`check_claude`/`check_codex` + 15721 逻辑）。
- 保留三职责：`skill_shield` 技能库镜像保护、`git_backup` 技能库 git 备份、`proxy_guard` 心跳看门狗。
- `git_backup` 自动推送间隔由 600s（10 分钟）改为 86400s（1 天）；手动立即推用 `python git_backup.py now`。
- 接口不变（`--watch`/`--once`/`--status`），`ops.py guard`、启动链 vbs 不受影响。

## 关联

- [[规则-headroom省token串在ccswitch前面并加接线守护]]（旧链路，已废弃）
- [[修复-FlClash关闭后悬空系统代理的常驻守卫与自动运行]]
- [[踩坑-headroom任务部署杀进程后runner.pid残留报runtime-identity-unavailable起不来]]
