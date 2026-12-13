# Everything 索引任务接管报告

- **日期**：2026-12-02
- **标签**：#Everything兼容服务 #全盘索引 #任务接管 #活体依赖 #归档安全
- **一句话结论**：截图中的任务已实际完成，服务当前健康；真实路径是 `D:\AI-Tool-State\fullindex`，不是截图所写的 `D:\AI-Tool-Stack\FullIndex`。本次已把文件、哈希、进程、计划任务、启动项和注册表依赖全部落成可归档清单。

## 1. 接管范围

原模型执行的是“更新 Everything 全量索引并验证服务”的任务。接管时确认：

- 六个分区 `C/D/E/F/G/H` 已建索引。
- 当前索引为 `2026-12-02 13:54:52` 重建版本。
- 服务、看门狗、定时刷新、开机启动和 DeskBox 所需的 IPC 身份探测均存在。
- 今日实际变化集中在 `index.db`、`cache.bin` 和运行日志；源代码仍是 2026-11-25/26 建立的版本。

## 2. 路径订正

| 来源 | 路径 | 实测结果 |
|---|---|---|
| 截图 | `D:\AI-Tool-Stack\FullIndex` | **不存在** |
| 实际服务目录 | `D:\AI-Tool-State\fullindex` | 存在，98 个文件 |
| 伪装程序目录 | `D:\AI-Tool-State\Everything` | 存在，4 个文件 |
| 开机启动项 | `%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\ai-search-service.vbs` | 存在 |

后续查找、操作、清理都以实际路径为准。不要为截图里的错误路径新建目录或 Junction。

## 3. 当前进度与状态

### 3.1 索引状态

`refresh.py --check` 实测：

```text
索引文件   D:\AI-Tool-State\fullindex\index.db  780.4 MB
缓存文件   D:\AI-Tool-State\fullindex\cache.bin  699.9 MB
  built_at  2026-12-02 13:54:52
  rows      4361403
  files     3716791
  dirs      644612
  bytes     1193573885141
  raw       raw_disk0.bin,raw_disk1.bin
```

说明：`meta.raw` 记录的是构建时的逻辑 raw 文件名；当前目录没有保留 `raw_disk*.bin`，这是 `refresh.py` 默认构建后清理中间文件的正常行为，不是产物丢失。

### 3.2 服务状态

`ensure_service.py --status` 实测：

```text
watchdog=alive ipc=ok hwnd=22155234 pid=52780
```

运行进程：

- PID `43120`：`D:\PyCharm\Python\pythonw.exe D:\AI-Tool-State\fullindex\watchdog.py`
- PID `52780`：`D:\AI-Tool-State\Everything\Everything.exe D:\AI-Tool-State\fullindex\everything_ipc_server.py --verbose --log D:\AI-Tool-State\fullindex\logs\ipc.out.log`

### 3.3 IPC 搜索验证

使用项目自带的 `client_test.py` 发送真实 `WM_COPYDATA` 查询：

```text
IPC window hwnd=22155234
SendMessage -> 1  (47.1 ms)
totitems=1 numitems=1 offset=0
[F] check-workspace.ps1 | G:\AIrenwu\脚本库\04_规则审计 | 7419 | 2026-12-01 17:13
```

结论：IPC 数据面可用，不是只有进程没有查询能力。

### 3.4 计划任务

| 任务 | 状态 | 频率 | 下次运行 | 最近结果 |
|---|---|---|---|---|
| `AI-Index-Refresh` | Ready | 每天上午 10:00 | 2026-12-03 10:00 | 0 |
| `AI-Search-IPC-Watchdog` | Ready | 每 5 分钟 | 2026-12-02 14:20（盘点时） | 0 |

当前 `AI-Index-Refresh` 配置为允许电池运行、`StartWhenAvailable=True`、`WakeToRun=False`。`WakeToRun=False` 是 2026-11-30 为避免凌晨自动唤醒电脑而调整的，不要按旧文档重新打开。

2026-12-02 14:30 按用户要求将触发时间从每天 03:30 改为每天上午 10:00；修改前后任务 XML 已保存为 `02_证据日志/当前快照/AI-Index-Refresh_改10点前_20261202.xml` 与 `AI-Index-Refresh_改10点后_20261202.xml`。

## 4. 产物盘点

最终机器可读清单：

- `02_证据日志/当前快照/fullindex_inventory_20261202_143038.json`
- `02_证据日志/当前快照/fullindex_files_20261202_143038.csv`
- `02_证据日志/当前快照/status_probe_20261202_143038.txt`

盘点结果：**102 个文件，1,553,678,901 字节，0 个 reparse point/Junction**。

### 4.1 核心活体数据

| 路径 | 大小（字节） | SHA256 | 处置 |
|---|---:|---|---|
| `D:\AI-Tool-State\fullindex\index.db` | 818,302,976 | `e3722fa5a0f8bf51d89f28ec19d27889d1e7185969e8a892fd0cacad9523fd2a` | 服务运行必需；可重建但不可当垃圾删 |
| `D:\AI-Tool-State\fullindex\cache.bin` | 733,879,500 | `1e24fb10b6f6b415866fc22f915027e3925cefb300b5e06bd4688aae35d1d9fc` | 服务运行必需；可重建但不可当垃圾删 |

### 4.2 源代码与文档

`D:\AI-Tool-State\fullindex\` 下 11 个 Python 源文件：

- `scan.py`、`build_db.py`、`build_cache.py`
- `engine.py`、`everything_ipc_server.py`
- `watchdog.py`、`ensure_service.py`、`refresh.py`
- `client_test.py`、`deskbox_search.py`、`optimize.py`

另有 `使用说明.md` 与 `sdk/`（Everything SDK 参考源码、头文件、DLL、ZIP）。

### 4.3 日志

`D:\AI-Tool-State\fullindex\logs\` 下 8 个文件：

- `ipc.out.log`、`ipc.err.log`
- `watchdog.log`
- `refresh-task.log`、`refresh-manual.log`、`refresh.log`
- `svc_change.txt`、`elev_probe.txt`

日志只能“先快照、再轮换”，不能直接删正在写入的文件。

### 4.4 伪装程序与启动链

`D:\AI-Tool-State\Everything\`：

- `Everything.exe`（实为 pythonw.exe 改名）
- `Everything64.dll`
- `Everything.h`
- `start-ai-search.cmd`

启动链：

```text
Startup\ai-search-service.vbs
  -> watchdog.py
    -> D:\AI-Tool-State\Everything\Everything.exe
      -> everything_ipc_server.py
```

### 4.5 注册表依赖

- `HKLM\SOFTWARE\voidtools\Everything\ExePath = D:\AI-Tool-State\Everything\Everything.exe`
- `HKCU\Software\voidtools\Everything\ExePath = D:\AI-Tool-State\Everything\Everything.exe`

这两个键是自建兼容方案组件，不是原版 Everything 残留，清理时不能误删。

## 5. 归档与清理红线

1. `D:\AI-Tool-State\fullindex\` 与 `D:\AI-Tool-State\Everything\` 是活体根目录，服务运行期间不移动、不删除、不改名。
2. `index.db`、`cache.bin` 是活体数据；“可从磁盘重建”不等于“现在可以删”。要停服重建必须先停计划任务、看门狗和 IPC 进程。
3. `logs\` 先快照再轮换；不要删正在写入的 `ipc.out.log`、`watchdog.log`、`refresh-task.log`。
4. 源码、SDK、启动 VBS、两个计划任务、两个注册表键都属于运行依赖，不能按“旧软件残留”清理。
5. 截图中错误的 `D:\AI-Tool-Stack\FullIndex` 不存在，不要把它当成第二个项目复制或清理。
6. 详细逐文件清单见 CSV；以后盘点运行 `03_工具脚本/inventory_fullindex.py` 即可刷新证据。

## 6. 验证命令与结果

| 命令 | 结果 |
|---|---|
| `python refresh.py --check` | exit 0，条目与截图一致 |
| `python ensure_service.py --status` | exit 0，watchdog/IPC 均正常 |
| `python client_test.py --q "check-workspace.ps1" --max 3 --q2` | exit 0，真实 IPC 查询命中 1 条 |
| `python inventory_fullindex.py` | exit 0，102 文件、0 reparse point、错误截图像径不存在 |
| `Get-ScheduledTask` / `Get-ScheduledTaskInfo` | 两任务 Ready，最近结果 0 |
| `Get-CimInstance Win32_Process` | 看门狗与 IPC 进程均存在 |
| 注册表读取 | HKLM/HKCU 两键均指向自建 `Everything.exe` |

## 7. 未验证项与边界

- **未验证**：2026-12-03 10:00 的下一次自动刷新；当前只验证了任务配置、下次时间与历史结果。
- **未验证**：DeskBox 面板到文件打开的完整 UI 端到端流程；本次验证的是服务端真实 IPC 查询。
- **未复制**：1.55 GB 的活体 `index.db`/`cache.bin` 进任务夹。这是有意为之，避免复制正在使用的大数据库；已用 SHA256、大小、时间、路径和重建脚本锁定。
- **未另建运行时副本**：源代码、SDK、伪装程序仍以 `D:\AI-Tool-State\` 下的原目录为唯一运行真源；逐文件路径与 SHA256 已全部落进 CSV，避免出现“归档副本与活体版本不一致”。
- **截图原件**：`C:\Users\Admin\.workbuddy\clipboard-images\clipboard-2026-12-02T06-11-59-871Z-cab3f7d7.png`；关键文字已转录进本报告，不依赖该临时剪贴板路径长期存在。
- **未修改**：没有改源代码、计划任务、启动项、注册表或服务配置。

## 8. 回滚方式

本次对活体服务零修改。若不需要本次接管文档：

1. 不使用本任务夹中的脚本与清单即可，服务不受影响。
2. 如需撤回工作区文档改动，只删除本任务夹并还原两个 README 的本会话追加行；删除前仍需用户确认。

## 9. 后续操作

统一从 [操作入口](04_产物/操作入口.md) 进入。日常优先使用只读状态命令；只有用户明确要求时才执行全量刷新或停服操作。
