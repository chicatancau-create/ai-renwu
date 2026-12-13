# 搜索索引增量更新

- **日期**：2026-12-13
- **目标**：让 DeskBox Alt+D 全局搜索在文件新增/改名/删除后 1~2 秒内可搜，不再等每天 10:00 全量重建。

## 现状

- 基础索引（`index.db` + `cache.bin`）由 `refresh.py` 每天 10:00 全量重建。
- 新增增量层：`usn_watch.py`（SYSTEM 计划任务 `AI-Index-USN-Watch`）读 NTFS USN 日志，写入 `recent_log` 表；`engine.py` 每 0.25 秒回放并合并结果。
- 未命中时 IPC 服务通知增量服务立即补读一次；增量停转则后台全量重建兜底。

## 目录

- `01_报告/`：部署报告
- `02_证据日志/`：刷新日志、验证输出、注册脚本
- `05_原件备份/scripts-backup/`：修改前的 Python 脚本备份

## 待办（需要管理员）

注册 SYSTEM 计划任务（增量服务）：

```
powershell -ExecutionPolicy Bypass -File "G:\AIrenwu\01_任务归档\2026-12-13_搜索索引增量更新\02_证据日志\register_usn_task.ps1"
```
