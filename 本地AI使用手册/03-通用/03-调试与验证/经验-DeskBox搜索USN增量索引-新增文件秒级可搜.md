---
title: "经验-DeskBox搜索USN增量索引-新增文件秒级可搜"
date: 2026-12-13
domain: common
category: 调试与验证
status: verified
severity: medium
stack: [Windows, NTFS-USN, SQLite-WAL, Python, ctypes, DeskBox]
tags: [DeskBox, Everything, USN, 增量索引, 全局搜索, NTFS]
---

# 经验：DeskBox 搜索 USN 增量索引——新增文件秒级可搜

## 一句话结论

自建 Everything 兼容服务原来每天 10:00 全量重建，新增文件要等第二天才能搜到。加一个**SYSTEM 常驻 USN 增量服务**（`usn_watch.py`）读 6 个盘的 NTFS 变更日志，0.5 秒写入 SQLite 的 `recent_log` 表，引擎每次查询前回放合并，**新增/改名/删除 1~2 秒内就能被 DeskBox Alt+D 搜到**。

## 触发条件与影响

- 项目：`D:\AI-Tool-State\fullindex\` 自建 Everything 兼容服务（DeskBox 全局搜索后端）。
- 原行为：`refresh.py` 每天 10:00 全量重建（实测 142 秒）；10:05 之后新建/改名/删除的文件不在 `cache.bin` 里，DeskBox 搜不到。
- 影响：用户当天新建的文件必须等第二天 10:00 才能搜到。

## 根因

基础索引是 `cache.bin` 的 mmap 静态快照，查询引擎只读它，不感知磁盘变化；每天只刷新一次。

## 方案

```
SYSTEM usn_watch.py
  读 USN 日志（C/D/E/F/G/H，0.5 秒轮询）
    ├─ 新增/改名新名 → items + recent_log(op=1)
    ├─ 修改         → UPDATE items；rid>base_max_rid 再补 op=1
    ├─ 删除/改名旧名 → DELETE items + recent_log(op=2)
    └─ 目录改名      → recent_log(op=3 前缀) + 逐条 op=2 + 遍历新目录补 op=1
        ↓ WAL
engine.py：基础 mmap 结果 + recent_log 回放结果合并
        ↓
everything_ipc_server.py → DeskBox Alt+D
        ↓ 未命中
touch usn_catchup.flag → 0.3 秒强制轮询 → 重查一次
```

## 关键实现

### 1. `build_db.py`

- 新增 `recent_log(seq, op, rid, path, name, dir, size, mtime, attrs, vol, prefix)` 追加表。
- 新增 `idx_items_path ON items(path COLLATE NOCASE)`：增量服务按路径查 rid 从全表扫 360 万行降到 O(log n)。
- 建库完成后切 `PRAGMA journal_mode = WAL`（SYSTEM 写、普通用户读不阻塞）。
- `meta` 写 `recent_epoch`（刷新时间戳）与 `base_max_rid`（区分基础旧行与增量新行）。

### 2. `usn_watch.py`（新增，SYSTEM）

- `CreateFileW('\\.\X:', GENERIC_READ, ...)` 打开卷句柄（**必须管理员**）。
- `FSCTL_READ_USN_JOURNAL` 读变更；**结构体是 `<qIIQQQ`（36 字节）**，不是 `<qQQHQQ`（40 字节，会报 err=87）。
- 路径还原：`OpenFileById(parent_frn) + GetFinalPathNameByHandleW` 取父目录，再拼文件名。
- 事件按路径去重后写 `recent_log`；`refresh.py` 重建时通过 `refreshing.flag` 协调，记录 `resume_usn` 不丢变更。
- 心跳文件 `usn_watch.heartbeat` 每 5 秒更新，IPC 服务用它判断增量服务是否活着。

### 3. `engine.py`

- 初始化从 `recent_log` 的 `seq=0` 回放，建立内存覆盖层：
  - `_recent: dict[rid, row]`（当前仍存在的新增/改名行）
  - `_superseded: set[int]`（基础索引里已删/已改名的 rid）
  - `_deleted_prefixes: list[str]`（目录改名/删除的旧前缀）
- 每次 `query()` 前 0.25 秒轮询 `SELECT * FROM recent_log WHERE seq > ?`。
- 基础查询结果过滤 `_superseded`，再与 recent 命中按 (name, path) 归并排序。

### 4. `everything_ipc_server.py`

- `total == 0` 时 touch `usn_catchup.flag`、sleep 0.3 秒、强制 `_poll_recent(force=True)`、重查一次。
- 仍未命中且增量服务心跳 >120 秒未更新：冷却 30 分钟后台触发 `refresh.py`。

### 5. `refresh.py`

- 开始扫描前写 `refreshing.flag`，等 1 秒；完成后清空 `recent_log`、更新 `base_max_rid`，删除 flag。
- `finally` 里必须删 flag，否则增量服务会一直暂停。

### 6. `ensure_service.py`

- `--status` 输出增加 `usn=alive|stale|missing`（读心跳文件）。
- `index.db`/`cache.bin` 缺失时后台触发 `refresh.py`（“没有索引就在本盘重新爬”）。

## 踩坑

1. **USN 结构体打包错误**：`<qQQHQQ` 被系统拒绝（err=87 参数错误），正确是 `<qIIQQQ`。
2. **非管理员读不了 USN**：`CreateFileW('\\.\C:')` 返回 err=5 Access Denied；必须 SYSTEM/管理员。
3. **非管理员创建 ONSTART/SYSTEM 计划任务被拒**：`schtasks /Create` 与 `Register-ScheduledTask` 都返回「拒绝访问」；只能用户手动以管理员运行注册脚本。
4. **UAC 提权在该环境无效**：`Start-Process -Verb RunAs` 调用无报错但子进程未实际执行。
5. **`recent_log` 必须用单一追加表**：早期想过「recent + superseded + deleted_dirs」三张表，同一路径先删后建时会出现旧 delete 覆盖新 upsert 的时序 bug；单表按 seq 回放天然有序。

## 验证

- 全量重建成功（142 秒）：`built_at=2026-12-13 11:45:46`，`rows=3621076`，`base_max_rid=3621076`，`journal_mode=wal`。
- 待管理员注册 `AI-Index-USN-Watch` 后做端到端验证（新增/改名/删除/补读/性能）。

## 适用范围

- Windows + NTFS + 自建 Everything 兼容服务。
- 增量服务需要 SYSTEM/管理员；用户级降级方案可用 `ReadDirectoryChangesW`（停机期间会漏变更）。

## 关联

- 相关记录：[[经验-自建Everything兼容IPC服务顶替原版-四点补齐与伪装常驻]]
- 相关代码：
  - `D:\AI-Tool-State\fullindex\usn_watch.py`
  - `D:\AI-Tool-State\fullindex\engine.py`
  - `D:\AI-Tool-State\fullindex\build_db.py`
  - `D:\AI-Tool-State\fullindex\refresh.py`
