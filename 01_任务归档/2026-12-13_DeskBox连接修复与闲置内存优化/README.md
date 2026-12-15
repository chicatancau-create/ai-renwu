# DeskBox 连接修复与闲置内存优化

- **日期**：2026-12-13
- **目标**：修复 DeskBox 设置页「无法检测 Everything 连接」与 Alt+D 面板「Everything 当前未运行」；并让自建搜索服务闲置时把内存压到极致低，同时不影响 Alt+D 秒搜。

## 结论

- 连接失败的根因有三层叠加：①`watchdog.py` 跨权限读不到服务进程路径 → 误判 `service missing` → 每 3 秒狂拉新进程；②`usn_watch.py` 持有 `index.db` 的 SQLite 句柄，`refresh.py` 的 `os.replace` 原子替换必然失败 → 全量刷新进入死循环（每 ~3.5 分钟一次），每次都在切换阶段杀掉看门狗与服务；③刷新循环导致 IPC 窗口反复消失，DeskBox 检测必然失败。
- 已修：看门狗互斥体兜底 + SYSTEM/Session 0 拦截；`usn_watch` 暂停时关闭 DB 句柄；`refresh.py` 切换前主动结束/切换后重启增量服务；`ensure_service` 把 `refreshing.flag` 纳入「重建中不插手」判定；换库连 `-wal/-shm` 一起处理 + 建库后 `quick_check`。
- 闲置内存：新增「60 秒无查询 → 关闭 mmap + 清空索引数组 + `EmptyWorkingSet`」懒释放，查询时 20ms 级重载；实测闲置 1.78MB、唤醒首查 120.8ms。
- 收尾状态：用户已重注册 `AI-Index-USN-Watch`，`watchdog=alive ipc=ok usn=alive`，新建/删除文件 3 秒内可搜/消失。

## 目录

- `01_报告/`：修复与验证报告
