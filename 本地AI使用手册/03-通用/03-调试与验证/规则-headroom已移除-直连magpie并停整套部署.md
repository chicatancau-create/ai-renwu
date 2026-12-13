---
title: "headroom 已移除：省 token 效果太差，改回 magpie 直连"
date: 2026-12-13
updated: 2026-12-13
domain: common
category: 03-通用/03-调试与验证
status: verified
severity: high
stack: [headroom-ai, cc-haha, magpie, Windows]
tags: [headroom, 省token, 移除, magpie, 直连]
---

# 规则：headroom 已移除，客户端改回 magpie 直连

> 2026-12-13 决定：headroom 压缩层累计省 token 仅 **0.48%**（3.49 亿 input 只省 169 万），
> 却常驻吃 2.2GB 内存（onnx 模型 + Python 运行时）。不值得，已整套移除。

## 做了什么

1. **客户端改回 magpie 直连**：`E:\cc-haha\cc-haha\providers.json` 里 Magpie 的
   `baseUrl` 由 `http://127.0.0.1:8787` 改回 `http://127.0.0.1:3425`。
2. **停掉整套 headroom 进程**：`taskkill` 杀 headroom.exe → python supervisor →
   python proxy 进程树（5 个 PID）。
3. **删除启动项**：`Startup\headroom-autostart.vbs` 里删掉 `ensure-headroom` 那行，
   防止开机自己拉起。
4. **正式移除部署**：`headroom install remove --profile default`，自动终止并删除
   `headroom-default-health` 计划任务、清理配置。

## 验证

- `Get-NetTCPConnection -State Listen | Where-Object LocalPort -eq 8787` → 无监听。
- `headroom install status` → 无部署。
- 3425 端口由 `magpie.exe` 监听，客户端已直连。
- 系统内存使用从 55.8% 降至 55.0%（释放约 250MB，剩余为 Python 运行时残留，不影响）。

## 备份

- `G:\AIrenwu\03_备份\headroom-remove-20261213\`：manifest.json、ensure-headroom.ps1、
  headroom-autostart.vbs（移除前快照）。
- 如需恢复：重装 `uv tool install headroom-ai[proxy]`，重新 `headroom install apply`，
  再把 providers.json 的 baseUrl 改回 8787。

## 关联

- [[规则-headroom串在cc-haha与magpie前面并去ccswitch守护]]（2026-12-13 已废弃）
- [[规则-headroom省token串在ccswitch前面并加接线守护]]（更早废弃）
- [[踩坑-headroom任务部署杀进程后runner.pid残留报runtime-identity-unavailable起不来]]
