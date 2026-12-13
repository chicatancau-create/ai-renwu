# Everything 索引任务接管

- **接管日期**：2026-12-02
- **原因**：原执行模型额度耗尽，后续由当前助手接管其全盘索引任务与产物。
- **实际项目根目录**：`D:\AI-Tool-State\fullindex`
- **截图中写的路径**：`D:\AI-Tool-Stack\FullIndex` —— **实测不存在**，不要照此路径查找或清理。

## 当前状态

- 索引版本：`built_at = 2026-12-02 13:54:52`
- 条目：`4,361,403`（文件 `3,716,791`，目录 `644,612`）
- 索引数据量：`1,193,573,885,141` 字节（约 1.19 TB）
- 服务：`watchdog=alive ipc=ok`，IPC 进程 PID `52780`
- 每日刷新：`AI-Index-Refresh`，每天上午 10:00，下次 `2026-12-03 10:00`
- 看门狗保活：`AI-Search-IPC-Watchdog`，每 5 分钟一次

## 入口

1. [接管报告](01_报告/Everything索引任务接管报告.md)
2. [继承清单](01_报告/继承清单.md)
3. [操作入口](04_产物/操作入口.md)
4. [最终盘点 JSON](02_证据日志/当前快照/fullindex_inventory_20261202_143038.json)
5. [最终文件清单 CSV](02_证据日志/当前快照/fullindex_files_20261202_143038.csv)
6. [状态探针输出](02_证据日志/当前快照/status_probe_20261202_143038.txt)
7. [只读盘点脚本](03_工具脚本/inventory_fullindex.py)

## 归档红线

以下对象是**活体依赖**，归档、清理、搬目录前必须保留：

- `D:\AI-Tool-State\fullindex\`
- `D:\AI-Tool-State\Everything\`
- `%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\ai-search-service.vbs`
- 计划任务 `AI-Index-Refresh`、`AI-Search-IPC-Watchdog`
- 注册表 `HKLM\SOFTWARE\voidtools\Everything`、`HKCU\Software\voidtools\Everything`

`index.db` 与 `cache.bin` 虽然可重建，但服务运行时**不能当垃圾删除**。
