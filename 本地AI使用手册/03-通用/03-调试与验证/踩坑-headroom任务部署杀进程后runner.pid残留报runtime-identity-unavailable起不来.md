---
title: "headroom 任务部署杀进程后 runner.pid 残留，报 runtime identity is unavailable 起不来"
date: 2026-12-01
domain: common
category: "调试与验证"
status: verified
severity: high
stack: [headroom-ai 0.44.0, Windows, PowerShell]
tags: [headroom, 8787, runner.pid, persistent-task, 重启, 省token]
---

# 踩坑：headroom 任务部署杀进程后 runner.pid 残留，起不来

## 一句话结论

`persistent-task` 部署不支持 `headroom install restart`；改了启动配置想重启，用 `taskkill /T` 杀掉进程树后，`runner.pid` 里的旧 PID 仍被 headroom 判为「存活」，`ensure` 一律报 `runtime identity is unavailable` 不再拉起，8787 断供，所有指向 8787 的 Agent（Claude Code CLI、Codex、cc-haha 的 headroom 线路）同时断。把 `runner.pid` 改名挪开再跑 `ensure-headroom.ps1`，6 秒恢复。

## 触发条件与影响

- 环境：headroom-ai 0.44.0，`C:\Users\Admin\.headroom\deploy\default`，preset `persistent-task`，supervisor `task`
- 触发：改了 `run-headroom.ps1` / `ensure-headroom.ps1` / `manifest.json` 的 `HEADROOM_*` 变量后需要让代理重读环境
- 影响：代理停掉后不会自己回来；5 分钟一次的 `headroom-default-health` 计划任务走的也是同一个 `ensure`，同样起不来

## 复现步骤

1. `python D:\Skills\skill-router\ops.py restart` → `Error: Deployment 'default' uses persistent-task scheduling; headroom install restart is not supported for task deployments.`
2. `taskkill /PID <headroom.exe 根进程> /T /F` 杀掉整棵进程树（6 个进程）
3. 跑 `ensure-headroom.ps1` → `Error: Cannot start deployment 'default': runtime identity is unavailable.`，exit 1
4. `Get-Process -Id 12708` 不存在，但 `headroom.install.runtime.pid_alive(12708)` 返回 `True`

## 根因分析

- `install/runtime.py` 的 `runtime_status()`：读到 PID 且 `pid_alive()` 为真时去取进程身份，取不到就返回 `"unknown"`；`_start_deployment()` 遇到 `unknown` 直接抛错，不会清 PID 文件。
- Windows 上 `pid_alive()` 靠 OpenProcess 判活，被强杀的进程对象在别处仍有句柄时会被误判存活，于是落进 `unknown` 分支。
- 排除：不是 manifest 改坏（JSON 校验通过，健康检查周期正常）；不是端口占用（8787 已无监听）。

## 最小修复

```powershell
$d = 'C:\Users\Admin\.headroom\deploy\default'
Rename-Item "$d\runner.pid" "runner.pid.stale-<旧PID>"      # 挪开，不删
Start-Process -WindowStyle Hidden powershell.exe '-NoProfile','-ExecutionPolicy','Bypass','-File',"$d\ensure-headroom.ps1"
```

## 验证记录

- [x] 挪开 PID 文件后 6 秒 `/health` = 200，新 `runner.pid` = 39504
- [x] 新环境变量生效：同一段 401 行日志挂在 `PowerShell` 工具名下 `route_counts={'excluded_tool': 1}`、`tok_saved=0`；挂在 `Bash` 下 2457 → 2092 tokens
- [x] cc-haha 新建的 headroom 线路 `/api/providers/<id>/test` 返回 `success=true`

## 可复用规则

改 headroom 部署环境后需要重启时：**先确认没有 Agent 正在经 8787 通信 → 杀进程树 → 立刻把 `runner.pid` 改名挪开 → 跑 `ensure-headroom.ps1` → 轮询 `/health` 到 200**。不要指望 `ops.py restart`（task 部署不支持），也不要等健康检查任务自愈（它同样被 `unknown` 挡住）。

## 适用范围与不适用范围

- 适用：Windows 上 `headroom install apply --preset persistent-task` 的部署
- 不适用：`headroom proxy` 前台直跑、docker 部署

## 剩余风险

开机自启 `headroom-autostart.vbs` 若遇到同样残留也会起不来；症状是开机后 8787 不通、`runner.log` 无新行。

## 关联

- 相关记录：[[踩坑-回退备份与取证放TEMP会被更新重启清空且日志会滚存]]
- 相关代码、命令或文档：`D:\uv\tools\headroom-ai\Lib\site-packages\headroom\install\runtime.py`（`runtime_status`）、`cli\install.py:174`；任务档案 `G:\AIrenwu\01_任务归档\2026-12-01_技能扫描与headroom接入\`
