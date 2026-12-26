---
title: "Argus 任务管理器：装 D 盘、关闭即退出、历史不后台记录"
date: 2026-12-19
domain: common
category: "调试与验证"
status: verified
severity: low
stack: [Windows, Argus]
tags: [任务管理器, Argus, 常驻, 历史记录, 软件安装]
---

# 经验：Argus 任务管理器装 D 盘、关闭即退出、历史不后台记录

## 一句话结论

Argus 0.9.1 用 NSIS `/S /D=D:\Program Files\Argus` 装到 D 盘；默认 `closeToTray=true` 关闭窗口只留托盘，设 `closeToTray=false` 后关闭即完全退出；30 天历史只在主界面运行时记录，关闭后停止，特权服务不记录历史。

## 触发条件与影响

- 项目或功能：Windows 任务管理器替代品 Argus 0.9.1
- 环境与版本：Windows 11 26H1；Argus 0.9.1 x64 安装版
- 触发条件：安装/配置 Argus，或需要判断其后台占用与历史记录行为
- 影响范围：关闭窗口是否驻留、后台 CPU/内存、历史记录是否继续、系统集成项（特权服务/IFEO/驱动/自启）

## 复现步骤

1. 前置条件：拿到 `Argus_0.9.1_x64-setup.exe`
2. 操作或命令：`Argus_0.9.1_x64-setup.exe /S /D=D:\Program Files\Argus`
3. 预期结果：安装到 `D:\Program Files\Argus`
4. 实际结果：成功；开始菜单快捷方式与卸载项均指向 D 盘

## 证据

- 冷启动到窗口可见：首次 533 ms；改设置后 516 ms；重装到 D 后 528 ms
- 窗口内存：约 151–153 MB 工作集 / 147–148 MB 私有（同机系统任务管理器约 199.57 MB / 156.46 MB）
- 窗口显示 CPU：约 20% 单核（同机系统任务管理器约 11.5% 单核）
- 默认 `closeToTray=true`：关闭窗口后 `argus-admin` 仍存活，60 秒后约 200 MB；后台 CPU 约 10–31% 单核
- `closeToTray=false` 后：关闭窗口后 argus 进程数 0
- 全服务开启、窗口隐藏时：`argus-admin` 188.5 MB 工作集 / 176.1 MB 私有 + `argus-service` 17.7 MB 工作集 / 3.9 MB 私有；CPU 约 8.1% 单核
- 用户最终状态：仅 `argus-service` 17.6 MB，5 秒 CPU 0 ms；历史文件最后写入 21:58:46，之后不再更新
- 历史保存位置：`E:\Argus信息储存`；文件为 `.hist/.idx/.proc/.measure/.roll`

## 根因分析

- 已确认的根因：
  - 关闭窗口驻留由设置 `closeToTray` 控制（默认 true），不是缺陷；
  - 历史记录由主界面采样线程写入，特权服务只提供权限操作，不负责记录历史；
  - 任务栏监控开启时会按前台刷新频率采样，后台 CPU 明显上升。
- 排除过的假设：不是服务在记录历史；不是关闭窗口必然退出。
- 问题归属：软件默认行为 + 用户配置

## 最小修复

1. 安装：NSIS 安装器显式加 `/D=D:\Program Files\Argus`（`/D=` 放最后）。
2. 要「关了就不占后台」：`settings.json` 设 `closeToTray=false`，关闭任务栏监控；关闭窗口后进程完全退出。
3. 要保留超级权限：安装并启用 `ArgusPrivileged` 特权服务（约 18 MB，CPU 接近 0）；需要内核传感器时保留 PawnIO。
4. 历史记录：需要持续记录就保持 Argus 主界面运行；不需要时关闭即可停止，已有历史仍在 `E:\Argus信息储存`。

## 验证记录

- [x] 格式化或静态检查：N/A
- [x] 类型检查或编译：N/A
- [x] 单元、集成或端到端测试：N/A
- [x] 构建：N/A
- [x] 启动或手动回归：安装到 D 盘、启动、关闭窗口进程数 0、服务与历史状态均已实测

## 可复用规则

- 软件一律装 D 盘；NSIS 用 `/S /D=<路径>`，装完核对实际路径、快捷方式与卸载注册表。
- **系统后台查询优先用 Argus（2026-12-26 增）**：查进程、开机自启、服务、资源占用、历史记录等系统后台信息，优先用 Argus 的 MCP 工具 `mcp__argus__*`（`get_overview`、`list_processes`、`list_services`、`list_startup_items`、`find_history_events`、`get_history_*`），不要先用 tasklist/Get-Process 手搓。`list_startup_items` 一次列出 HKCU/HKLM Run、启动文件夹、计划任务（含触发器和 enabled），但显示名与实际命令行可能不同（如 Node.js→CodeWeave Unified Local、Python→WindowCenter/MemSearch Tidy），需再用 `Get-ScheduledTask` 补查 Action 参数。汇报自启清单时区分「启用中/已禁用」，已禁用的不重复列成可关项；Argus 只读，关闭自启须用户点名。

> 📌 **2026-12-26 补充（自启漏网复查：禁用计划任务需提权、看 `Settings.Enabled`、隐藏任务要提权枚举）**
> - 普通权限 `Disable-ScheduledTask` 对 `FlClashAdmin`、NVIDIA 更新任务返回「拒绝访问」→ 用 `Start-Process powershell -Verb RunAs -WindowStyle Hidden -EncodedCommand <base64>` 提权执行并写日志回读。
> - 禁用后 `Get-ScheduledTask` 的 `State` 可能仍是 `Running`（登录时启动的实例还在跑），要看 `Settings.Enabled`（或 `schtasks`）判定，别误判没禁用成功。
> - 隐藏计划任务普通权限枚举不到（`\CloudflareWARPServiceRecovery`、`\LaoYing\RyzenTunerRecovery`），盘点自启要提权全量 `Get-ScheduledTask`；`\CloudflareWARPServiceRecovery` 是 Cloudflare 的 SessionUnlock 触发任务（`sc start CloudflareWARP cf-unlock-recovery-v1`），WARP 不用时也要禁。
> - Run 键禁了不等于没自启：`FlClash` 的 HKCU Run 已禁用，但 `\FlClashAdmin` 计划任务仍登录拉起 → 自启项要 Run 键 + 计划任务 + 服务 + 启动文件夹 + WMI 订阅交叉核对。
> - WMI 订阅核对：`Get-CimInstance -Namespace root/subscription -ClassName __EventFilter / CommandLineEventConsumer / ActiveScriptEventConsumer`（本机只有用户自配的 GameModeAutoSwitch 与 ProxyGuard）。
> - `SQLWriter` 随 SQL Server 2019 LocalDB 安装（无 MSSQL 引擎服务属正常，LocalDB 无常驻服务），不是孤儿，别当残留关。
> - 三轮补充：Argus `list_startup_items` 只扫当前用户 + HKLM，**不扫系统账户配置单元**（`HKU\S-1-5-18`/`.DEFAULT`/`S-1-5-19`/`S-1-5-20`）；卸载残留的失效 Run 项要提权遍历 `Registry::HKEY_USERS\*\Software\Microsoft\Windows\CurrentVersion\Run` 并用 `Test-Path` 校验目标程序（实例：GoogleDriveFS 4 处死链，已删）；`.DEFAULT` 与 `S-1-5-18` 是同一视图。
> - 更新器常分主/副两个服务：禁了 `edgeupdate` 还有 `edgeupdatem`（Manual + ETW 触发，`sc qtriggerinfo <服务>` 可查），要一起禁。
> - 证据：`G:\数据库\AI归档\2026-12-26_开机自启清理与3dsMax按需启动\01_报告\2026-12-26_开机自启清理与3dsMax按需启动.md` 第 10–14 节。
- 判断任务管理器类软件「关了是否占后台」：看 `closeToTray` 一类设置，并同时检查是否存在后台服务/自启/托盘监控。
- 判断历史记录是否继续：看历史文件最后写入时间；主程序退出后服务不会代替记录。
- 清理第三方驱动（如 PawnIO）前先查既有安装记录，不能把它当当前任务的附属物直接卸载。

## 适用范围与不适用范围

- 适用：Argus 0.9.x（Windows）；其他任务管理器仅作行为参考
- 不适用：不同版本的设置键名可能变化；系统自带任务管理器不是服务，不能按服务方式关闭

## 剩余风险

- 特权服务以 LocalSystem 运行并自动启动，权限面较大；IFEO 替换可能被部分安全软件报风险。
- 未做长时间稳定性测试。

## 关联

- 相关记录：[[规则-软件一律装D盘-安装器无视DIR先装C复制D再卸C]]
- 相关分类：03-调试与验证 / 04-工程规范与安全
- 相关代码、命令或文档：`01_任务归档/2026-12-19_Argus任务管理器选型与部署/01_报告/2026-12-19_Argus任务管理器选型与部署.md`
