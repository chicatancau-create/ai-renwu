# 桌面核心脚本（Desktop Core Script）

> 本机桌面的核心常驻脚本。以计划任务 `WindowCenter` 在**登录时自动启动**，
> 承担三件事：**① 新窗口自动居中/缩放**、**② 开机进桌面后清理指定后台软件**、
> **③ 关机/休眠前关系统代理并退出 Clash Verge**。

- **技术栈**：Python 3（仅标准库 `ctypes` / `json` / `time`，无第三方依赖）
- **运行方式**：计划任务 `WindowCenter`（LogonTrigger，`RunLevel=Limited`，**不需要管理员**）
- **常驻机制**：进程常驻、**自适应轮询**（有活 50ms / 过渡 200ms / 连续 3 轮空闲 400ms）；
  任务配置崩溃自动重启（最多 3 次，间隔 1 分钟）

---

## 一、职责一 · 窗口居中（红圈规则 v3.0）

新出现的顶层窗口按**所在显示器的工作区**居中。核心概念是**红圈**：

> 红圈 = 工作区宽 × `zone_w`(0.86) ，高 × `zone_h`(0.87)，四边居中。
> 本机 2560×1540 → 红圈 **2202 × 1340**，左右各留 179、上下各留 100。

三档判定：

| 档位 | 条件 | 处理 |
|---|---|---|
| ① 小应用 | 宽 < 工作区×45% **或** 高 < 40% | **保持原尺寸**，只居中（记事本不会被撑成半屏） |
| ② 比例异常 | 套红圈形变系数 > `stretch_tol`(1.25)，或明显比红圈更扁 | **按原比例**装进红圈，绝不拉扁/拉高（终端走此档） |
| ③ 其余大应用 | — | **统一落进红圈 2202×1340**，四边留白完全一致 |

配套机制：

- **熔断**：同一窗口"改了又被改回"累计 `stubborn_threshold`(2) 次 → 放弃缩放、只放行，避免拉锯。
  已知顽固进程（`stubborn_processes` 默认含 clash-verge / WindowsTerminal）走白名单：**只居中不改尺寸**。
- **位移动画**：尺寸一次到位，位置分 3 帧缓入（`animate_position_ms` 默认 90ms）。
  只动位置不动尺寸，避免 Electron/Qt 每帧重排闪白；用户拖动会立即中止。设为 0 则关闭动画。
- **自适应轮询**：有待处理窗口时 `poll_fast_ms`(50)；连续 `idle_rounds`(3) 轮空闲后降到
  `poll_idle_ms`(400)；过渡期 `poll_ms`(200)。

其它约定：

- 悬浮小卡、消息提示、右键菜单、托盘面板 → **不居中**（不是"窗口"）
- 就位后用户手动拖动/改大小 → **尊重操作**，不再自动拉回
- 规则全机生效，新增应用只需往 `watch.py` 的 `MAIN_FAMILIES` 加一条正则
- 全部参数见 `01_报告/规则速查表.md`

**历史**：v2.2（2026-10-18）曾用"宽度 ≤ 半屏只居中、> 半屏缩到 3/4 宽、高跟随比例"，
该方法只保证左右等距、上下留白仅约 13%，且不同窗口高度乱跳，已于 v2.3 被红圈规则取代。

## 二、职责二 · 开机进桌面收尾（2026-10-12 新增）

面容解锁软件 **FaceWinUnlock** 开机自启后常驻后台、占摄像头与内存。
本脚本在会话启动延时 `delay_s` 秒后，**一次性关闭它的 GUI 主进程**
（`facewinunlock-tauri.exe`），同时**保留** `FaceWinUnlock-Server.exe`。

> **为什么要保留 Server？**
> `FaceWinUnlock-Server.exe` 运行在 Session 0，是锁屏界面面容识别的提权组件。
> 它是"**下次锁屏仍能面容解锁**"的前提。杀掉它 = 软件只在本次开机有效。
> 本方案（路线 A）只解决"占后台"，不牺牲"下次解锁"。

配套的四重安全保障详见 `04_工程档案/变更记录.md`。**一键关闭**：
把 `watch.json` 里 `post_unlock_cleanup.enabled` 改成 `false` 即可。

## 二·五、职责三 · 关机/休眠收尾（2026-11-03 新增）

**问题**：系统代理是全局注册表设置（`ProxyEnable=1` → `127.0.0.1:7897`）。
如果 Clash Verge 被关掉而注册表仍指向它，下次开机所有程序都会连一个不存在的端口，
表现为"能 ping 通但网页打不开"。

**做法**：关机 / 注销 / 休眠**之前**，先把系统代理关掉，再退出 Clash Verge。

| 时机 | 动作 |
|---|---|
| `WM_QUERYENDSESSION`（关机/注销） | ① `ProxyEnable=0` 并通知系统 → ② 温和关闭 clash-verge，超时强制 |
| `WM_POWERBROADCAST` + `PBT_APMSUSPEND`（休眠） | 同上 |
| `PBT_APMRESUMEAUTOMATIC`（唤醒） | 若 `restart_on_resume=true`，自动重新拉起 Clash Verge，代理随之恢复 |

实现要点（`session_end.py`）：

- 用一个**隐藏的顶层窗口**接收上述广播消息（消息只窗口收不到），由主循环每轮 `pump()` 泵消息，
  不另起线程、不额外 sleep。
- 动作在 WndProc 里同步执行，总耗时控制在约 2 秒内，避免拖慢关机。
- 幂等：同一波事件只执行一次。

**一键关闭**：把 `watch.json` 里 `session_end.enabled` 改成 `false`。

> ⚠️ 注意：`verge-mihomo.exe`（内核）是 `clash-verge-service` 服务（LocalSystem）的子进程，
> 只关 GUI 不会停内核。但本功能的核心目的——**不让系统代理指向一个死端口**——已在第一步达成。

### 开机自启（2026-11-03 修复）

实测发现：Clash Verge 的 `verge.yaml` 里 `enable_auto_launch: true` 已是开启状态，
但 **HKCU/HKLM Run 与「启动」文件夹里都没有对应条目**，即该开关实际没有落地。

`set_autostart.py` 直接把自启项写进 `HKCU\...\Run\ClashVerge`：

```bash
python -X utf8 set_autostart.py            # 写入/刷新
python -X utf8 set_autostart.py --check    # 只检查
python -X utf8 set_autostart.py --remove   # 移除
```

## 三、目录结构

```
2026-10-10_桌面核心脚本/
├── README.md                    本文件
├── 执行此命令_让修复生效.md       部署与生效速查
├── 01_报告/                     设计与方案说明（给人看的）
│   ├── 规则速查表.md             ★ 一页纸：红圈/三档/13 个参数/症状对照
│   ├── 施工方案_v3.0.md          本次升级的施工依据
│   ├── 窗口居中方案说明.md
│   └── 应用窗口特征清单.md
├── 02_证据日志/                 运行日志与实测证据（给验证用的）
│   ├── watch.log                ← 常驻脚本的运行日志（权威证据）
│   ├── 窗口全量特征.tsv          全机窗口采集原始数据
│   ├── 采集结果.jsonl / 采集队列.tsv / 分组汇总.tsv
│   └── 归档/                    陈旧临时文件（日志备份、一次性诊断输出）
├── 03_工具脚本/                 ★ 可执行代码
│   ├── watch.py                 ★ 主程序（三职责）
│   ├── watch.json               ★ 主配置
│   ├── session_end.py           ★ 职责三：关机/休眠守卫（隐藏窗口 + 消息泵）
│   ├── set_autostart.py         ← 设置 Clash Verge 开机自启（HKCU Run，无需管理员）
│   ├── 保护基线.json             采集期安全基线（被归档工具引用）
│   ├── register.ps1             ← 注册计划任务（**需管理员**，改名后必须重跑一次）
│   ├── register_runkey.ps1      ← 备选：用户级 Run 自启（**无需管理员**；与计划任务互斥，当前未启用）
│   ├── unregister.ps1           ← 卸载计划任务
│   ├── rollback.ps1             一键回滚到 v2.3（含重启任务）
│   ├── deploy.md                部署/切换/回滚手册（含失败判定与演练记录）
│   ├── doctor.py                运行时体检 / 确认跑的是新代码
│   ├── live_accept.py           活体验收（以监视器自己的日志为证）
│   ├── live_check_skip_title.py 活体验证 skip_titles 规则已加载
│   ├── e2e_verify.py            端到端验证（自包含）
│   ├── measure.py               窗口四边距取证
│   ├── test_*.py                回归测试（15 个文件，见 01_报告/规则速查表.md §6）
│   ├── 诊断/                    ★ 只读诊断工具（新装软件排障，见其 README）
│   │   ├── diag_windows.py      当前窗口会被怎么处理 / 为什么被跳过
│   │   ├── probe_class.py       查某类名窗口的样式位与判定
│   │   ├── analyze_log.py       日志拉锯/刷屏分析
│   │   └── recent_installs.py   最近安装的软件清单
│   └── 采集归档/                 2026-10-11 采集阶段的一次性工具（13 个）
│       └── README.md            归档说明（含各脚本作用与路径改动）
├── 04_工程档案/                 工程管理文档
│   └── 变更记录.md              ★ 每次改动：改了什么/为什么/怎么回滚
└── tmp/                         临时工作区（可随时清空）
    └── 备份_20261013/           2026-10-13 整理前的完整快照（回滚点）
```

## 四、常用命令

```bash
# 健康检查（确认在跑、且跑的是新代码 —— 看日志里有没有"真实目标="）
python "G:\AIrenwu\01_任务归档\2026-10-10_桌面核心脚本\03_工具脚本\doctor.py"

# 全量回归（15 个测试文件 + 端到端；逐个跑，每个都 exit 0 才算过）
cd "G:\AIrenwu\01_任务归档\2026-10-10_桌面核心脚本\03_工具脚本"
Get-ChildItem test_*.py | ForEach-Object { python -X utf8 $_.Name }
python -X utf8 e2e_verify.py

# 新装软件后排障（只读，不动窗口）
python -X utf8 诊断\diag_windows.py --all     # 当前窗口会被怎么处理 / 为什么被跳过
python -X utf8 诊断\analyze_log.py            # 日志拉锯/刷屏分析

# Clash Verge 开机自启
python -X utf8 set_autostart.py --check       # 检查
python -X utf8 set_autostart.py               # 写入（无需管理员）
```

> ⚠️ 别用 `python -m unittest test_*.py` 一把梭：`test_margin_rule` / `test_animation` 这类
> 脚本式测试在 import 阶段就 `sys.exit()`，会被 unittest 记成 error（假失败）。

```powershell
# 以管理员身份注册计划任务（首次部署 / 改名后必须重跑一次）
powershell -ExecutionPolicy Bypass -File "G:\AIrenwu\01_任务归档\2026-10-10_桌面核心脚本\03_工具脚本\register.ps1"

# 备选（无管理员权限时）：改用 HKCU Run 用户级自启。与上面互斥，二者只留其一！
powershell -ExecutionPolicy Bypass -File "G:\AIrenwu\01_任务归档\2026-10-10_桌面核心脚本\03_工具脚本\register_runkey.ps1"

# 改完 watch.py / watch.json 后必须重启任务才生效（常驻进程跑的是内存里的旧代码）
Stop-ScheduledTask  -TaskName WindowCenter
Start-ScheduledTask -TaskName WindowCenter
```

## 五、改动须知

⚠️ **计划任务是"登录时启动一次"的常驻进程，改完代码保存文件不会生效**，必须重启任务
（或注销重登）。这是本项目最容易踩的坑。

所有实质改动请同步登记到 `04_工程档案/变更记录.md`。
