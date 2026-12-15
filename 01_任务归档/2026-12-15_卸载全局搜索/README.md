# 卸载全局搜索

- **日期**：2026-12-15
- **目标**：彻底卸载 DeskBox Alt+D 全局搜索背后的自建服务（fullindex 引擎 + Everything 伪装宿主 + 三个计划任务 + 注册表）。
- **原因**：用户不再需要这个搜索功能。

## 卸载范围

| 类别 | 对象 |
|---|---|
| 进程 | watchdog.py (16604)、Everything.exe IPC 宿主 (39892)、usn_watch.py (40328 SYSTEM/Session 0) |
| 计划任务 | `AI-Index-Refresh`、`AI-Search-IPC-Watchdog`、`AI-Index-USN-Watch`（最后一个归档误报说不存在，实际存在） |
| Startup | `ai-search-service.vbs`、`ai-usn-watch.vbs` |
| 文件 | `D:\AI-Tool-State\fullindex\`（1878.51 MB）、`D:\AI-Tool-State\Everything\`（0.20 MB） |
| 注册表 | `HKLM\SOFTWARE\voidtools`（含 Everything 子键）、`HKCU\Software\voidtools\Everything` |
| DeskBox 配置 | 未动（搜索开关本来就是 false，路径已空） |

## 执行方式

通过 `D:\Tools\superuser\PsExec64.exe` + `Start-Process -Verb RunAs` 提到 SYSTEM 跑卸载脚本，全程后台、不抢前台、用户零操作。

## 复扫结果

见 `02_证据日志/final-check.txt`：进程 / 计划任务 / 文件 / 注册表 / Startup 全部 0 残留。

## 目录

- `01_报告/卸载报告.md`
- `02_证据日志/uninstall-log.txt`：卸载脚本完整 Transcript
- `02_证据日志/final-check.txt`：复扫输出
- `03_工具脚本/uninstall-search.ps1`：卸载脚本
- `03_工具脚本/final-check.ps1`：复扫脚本

## 释放空间

约 1.88 GB（D 盘）。
