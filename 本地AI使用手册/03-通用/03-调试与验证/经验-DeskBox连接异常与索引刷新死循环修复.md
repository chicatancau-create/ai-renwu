# DeskBox 连接异常与索引刷新死循环修复（自建 Everything 兼容服务）

- **日期**：2026-12-13
- **适用**：DeskBox 设置页「无法检测 Everything 连接」、Alt+D 面板「Everything 当前未运行」，且 `D:\AI-Tool-State\fullindex\` 自建服务时好时坏。
- **一句话**：连接失败通常不是索引坏了，而是「刷新死循环 + 看门狗误判」把 IPC 窗口反复打掉；先看 `usn_watch.log` 和 `watchdog.log`，再看 DeskBox。

## 判据（按顺序查，10 分钟内定位）

1. `ensure_service.py --status` → `watchdog=alive ipc=ok usn=alive` 才算健康。
2. `logs\usn_watch.log` 搜 `refresh finished`：若紧接着出现 `recent_log too large`，且计数（如 104xxx）只增不减 ⇒ **刷新在切换阶段失败，进入死循环**。
3. `logs\watchdog.log` 若反复 `service missing, starting` / `still down after 20s` ⇒ 看门狗误判在拉进程风暴。
4. `logs\ipc.out.log` 里 `WM_USER code=...` 出现即说明 DeskBox 探测已到达窗口；没有则说明 `FindWindow` 都没找到（会话/窗口问题）。

## 根因与修法（均已落地在 `D:\AI-Tool-State\fullindex\`）

| 根因 | 修法 |
|---|---|
| `usn_watch.py` 持有 `index.db` 的 SQLite 连接（Windows 下不带 FILE_SHARE_DELETE），`refresh.py` 的 `os.replace` 必失败 → 刷新死循环 | 增量服务看到 `refreshing.flag` 暂停时**关闭 DB 连接**；`refresh.py` 切换前 `kill_usn_watch()`、切换后 `start_usn_watch()` |
| `watchdog.py` 跨权限读不到进程路径 → 误判 `service missing` → 每 3 秒拉进程 | `is_our_window()` 打不开进程时用互斥体 `Local\AI_INDEX_EVERYTHING_IPC` 兜底；SYSTEM/Session 0 直接退出 |
| `ensure_service.py` 刷新期间抢跑补拉服务 | `refresh_in_progress()` 同时检查 `refreshing.flag`（30 分钟阈值） |
| IPC 窗口建在 SYSTEM/Session 0，普通桌面 `FindWindow` 看不见 | `everything_ipc_server.py` / `watchdog.py` / `ensure_service.py` 全部拒绝 SYSTEM/Session 0 运行 |
| 闲置内存 ~245MB | 60 秒无查询 → `engine._release_cache()` 关闭 mmap + 清空索引数组 + `EmptyWorkingSet`；查询时懒重载 |
| 换库后报 `database disk image is malformed` | 旧库的 `index.db-wal`/`index.db-shm` 残留，新库挂上后被旧 WAL 回放写坏。`swap()` 换库前把 `-wal`/`-shm` 一起挪走；建库后先 `PRAGMA quick_check`，不是 `ok` 拒绝替换 |

## 闲置省内存机制（实测 2026-12-13）

- 闲置 68 秒：Working Set **1.78 MB**、Private 11.7 MB（修复前 ~245 MB）。
- 唤醒首查 120.8ms（mmap 重映射，OS 页缓存命中）；连续查询 30~120ms；极端大结果集（README 8.8 万条）410ms。
- IPC 窗口与 `WM_USER` 探活**常驻**，所以 DeskBox 检测永远显示「在运行」，不会因为省内存而掉连接。

## 硬规矩（下次别再踩）

1. **Windows 上任何进程持有 `index.db` 都会让原子替换失败**：刷新前必须关掉 SQLite 连接，不只是「暂停写入」；**并且要把 `-wal`/`-shm` 一起挪走**，否则旧 WAL 会把新库回放成 malformed。
2. **刷新死循环的判据是计数只增不减**，不要被「recent_log too large」字面骗成「增量太多」。
3. **持久化进程只走计划任务**：从工具 shell 用 `Start-Process` / WMI `Win32_Process.Create` 拉起的进程会被回收，撑不过几分钟；`Start-ScheduledTask` 才稳。
4. **kill 脚本按命令行匹配必须先限定进程名**（`Name -match 'python'`），否则 PowerShell 自己命令行含关键字会被自杀。
5. **SYSTEM/Session 0 的窗口普通会话看不见**：服务必须在登录用户会话建窗口。
6. DeskBox 手动指定路径：`D:\AI-Tool-State\Everything\Everything.exe`（设置页「选择 Everything.exe」）。
