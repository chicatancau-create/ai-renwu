# Everything索引接管与刷新
- **日期**：2026-12-02
- **标签**：#Everything兼容服务 #全盘索引 #任务计划 #归档安全
- **一句话总结**：接管额度耗尽的 Everything 兼容索引任务，订正真实路径并锁定活体依赖；将每日刷新从 03:30 调整为上午 10:00，服务与 IPC 验证正常。

## 核心方案与经验

- 真实项目路径是 `D:\AI-Tool-State\fullindex`；截图里的 `D:\AI-Tool-Stack\FullIndex` 实测不存在，后续查找、操作、清理都以真实路径为准。
- 当前索引版本：`built_at = 2026-12-02 13:54:52`，共 `4,361,403` 条，其中文件 `3,716,791`、目录 `644,612`、数据量 `1,193,573,885,141` 字节（约 1.19 TB）。
- 接管时盘点 102 个文件、1,553,679,030 字节、0 个 reparse point/Junction；逐文件路径与 SHA256 已落入 JSON/CSV 证据。
- 核心数据：
  - `D:\AI-Tool-State\fullindex\index.db`：818,302,976 字节，SHA256 `e3722fa5a0f8bf51d89f28ec19d27889d1e7185969e8a892fd0cacad9523fd2a`
  - `D:\AI-Tool-State\fullindex\cache.bin`：733,879,500 字节，SHA256 `1e24fb10b6f6b415866fc22f915027e3925cefb300b5e06bd4688aae35d1d9fc`
- 活体依赖包括：`D:\AI-Tool-State\fullindex\`、`D:\AI-Tool-State\Everything\`、Startup `ai-search-service.vbs`、计划任务 `AI-Index-Refresh` / `AI-Search-IPC-Watchdog`、HKLM/HKCU `voidtools\Everything` 键、看门狗与 IPC 进程。
- 自动刷新由 **Windows 任务计划程序**执行，不是 Everything 服务自身定时：
  `Windows 任务计划程序 → cmd.exe → D:\PyCharm\Python\python.exe → D:\AI-Tool-State\fullindex\refresh.py`。
- `refresh.py` 会扫描 `C/D/H` 与 `E/F/G`，重建 `index.db.new`、`cache.bin.new`，停看门狗与 IPC 后原子替换，再重新拉起看门狗。
- 2026-12-02 14:30 将 `AI-Index-Refresh` 从每天 03:30 改为每天上午 10:00；核验结果：`State=Ready`、`NextRunTime=2026-12-03 10:00:00`、`LastTaskResult=0`。
- 当前任务设置：允许电池运行，`StartWhenAvailable=True`，`WakeToRun=False`。电脑休眠时不会唤醒，错过任务后会在醒来或登录时补跑。
- 修改前后任务 XML 已保存：
  - `02_证据日志/当前快照/AI-Index-Refresh_改10点前_20261202.xml`
  - `02_证据日志/当前快照/AI-Index-Refresh_改10点后_20261202.xml`
- 最新盘点证据：`02_证据日志/当前快照/fullindex_inventory_20261202_143038.json`。

## 踩坑记录

- **问题**：截图中的项目路径找不到。
  - **原因**：截图把 `AI-Tool-State` 写成了 `AI-Tool-Stack`，目录名与大小写形态均不符。
  - **解法**：以 `D:\AI-Tool-State\fullindex` 为权威路径；将错误路径标记为无效，不新建同名目录或 Junction。
- **问题**：索引 meta 中显示 `raw_disk0.bin,raw_disk1.bin`，但目录里没有这两个文件。
  - **原因**：它们是构建时的逻辑中间文件名，`refresh.py` 默认在成功切换后清理 raw 文件。
  - **解法**：按设计记录，不判为产物丢失；只有 `--keep-raw` 才会保留。
- **问题**：`index.db`、`cache.bin` 看似可重建，清理时容易误当垃圾。
  - **原因**：服务运行时直接依赖这两个文件，删除会导致 DeskBox 全局搜索失效。
  - **解法**：登记为活体依赖；停服后才能重建，不能以“可重建”为理由直接删除。
- **问题**：旧文档仍写每天 03:30。
  - **原因**：用户调整了任务触发时间，但项目说明未同步。
  - **解法**：同步更新 `D:\AI-Tool-State\fullindex\使用说明.md` 与接管文档，并重新生成盘点证据。

## 可复用内容

### 状态检查

```powershell
& 'D:\PyCharm\Python\python.exe' -X utf8 'D:\AI-Tool-State\fullindex\refresh.py' --check
& 'D:\PyCharm\Python\python.exe' -X utf8 'D:\AI-Tool-State\fullindex\ensure_service.py' --status
& 'D:\PyCharm\Python\python.exe' -X utf8 'D:\AI-Tool-State\fullindex\client_test.py' --q 'check-workspace.ps1' --max 3 --q2
```

实测结果：索引条目与截图一致；`watchdog=alive ipc=ok`；真实 IPC 查询命中 `check-workspace.ps1`。

### 修改每日刷新时间

```powershell
$trigger = New-ScheduledTaskTrigger -Daily -At '10:00'
Set-ScheduledTask -TaskName 'AI-Index-Refresh' -Trigger $trigger
Get-ScheduledTaskInfo -TaskName 'AI-Index-Refresh'
```

### 任务实际执行命令

```text
C:\Windows\System32\cmd.exe /c ""D:\PyCharm\Python\python.exe" -X utf8 "D:\AI-Tool-State\fullindex\refresh.py" >> "D:\AI-Tool-State\fullindex\logs\refresh-task.log" 2>&1"
```

### 刷新继承证据

```powershell
& 'C:\Users\Admin\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe' -X utf8 'G:\AIrenwu\01_任务归档\2026-12-02_Everything索引任务接管\03_工具脚本\inventory_fullindex.py'
```

### 未验证项

- 2026-12-03 10:00 的下一次自动刷新尚未实际发生，当前只验证了任务配置、下次时间与历史结果。
- DeskBox 面板到打开文件的完整 UI 端到端流程未验证；本次验证的是服务端真实 IPC 查询。
