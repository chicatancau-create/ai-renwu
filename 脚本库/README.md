# 脚本库 · 可复用脚本索引

> 本目录沉淀**能重复用的脚本**，区别于 `G:\数据库\AI归档\*/03_工具脚本/` 里的一次性探针。
> 分工：任务目录放「这次任务怎么查出来的」的一次性脚本；这里放「下次还会再用」的成品。
> 本文件 = 分类导航 + 使用约定 + 逐脚本明细（2026-12-01 起逐脚本明细从根 README 迁到本文件末尾）。

## 分类导航

| 编号 | 目录 | 放什么 |
|---|---|---|
| 00 | `00_工作区治理/` | **治理框架总入口**：主程序 `workspace.ps1`（check/slim/index/archive 子命令）+ 共享库 `lib/Workspace.psm1` + 单一配置 `config/workspace.config.json` + 可插拔组件 `components/*.ps1`。加新能力=加一个组件并登记，不动主程序 |
| 01 | `01_git账号验证/` | Git 账号检查、凭据活验、邮箱修复、提交归属验证 |
| 02 | `02_提交推送/` | 三仓库提交/推送、分块推送、提交信息模板 |
| 03 | `03_工作区扫描/` | 工作区盘点、结构审查、技能质量审计、文档重生成 |
| 04 | `04_规则审计/` | 规则一致性审计探针、全量只读体检、工作区规范自检（`check-workspace.ps1`） |
| 05 | `05_建仓预检与密钥扫描/` | 目录盘点、密钥/许可扫描、来源识别、掩码分类 |
| 06 | `06_建仓与双推/` | 建 GitHub/GitCode 私有库、双推、字节保真修复、可还原性验证 |
| 07 | `07_机器修复与clash清理/` | 机器修复、依赖安装、沙箱/权限修复、手册记录移动 |
| 08 | `08_实验与预览/` | 临时实验与预览，长期不用可清理 |
| 09 | `09_机器体检与垃圾扫描/` | 机器体检、垃圾/大文件扫描 |
| 10 | `10_清理与空间回收/` | 磁盘清理、空间回收（**含硬编码删除路径的脚本一律先读再跑**） |
| 11 | `11_电源与游戏模式/` | 高性能场景自动切电源计划 + GPU 限频；`信标.ps1` 负责按软件名维护规则 |
| 12 | `12_硬件监控/` | 硬件温度/功耗监控 |
| 13 | `13_超权模式/` | 临时最高权限：成品是桌面 exe「系统维护模式.exe」（明文源码已删、双击进入输 yes+分钟数、借 `D:\Tools\superuser\PsExec64.exe` 弹 SYSTEM 独立「维护终端」窗口，到点/误关自动杀树退出）；不入启动项不注册任务；本目录只留 `README-使用与重建说明.md`（不记 exe 去向） |
| 14 | `14_记忆归类/` | 工作区知识图谱（graphify）与 cc-haha 记忆库维护：`update-graph.ps1`（增量建图/更新，code/docs/all/archive/memory）、`check-graph.ps1`（体检）、`tidy-memory.ps1`（记忆备份+只读检查） |

## 使用约定

- **跑之前先读**：带删除逻辑的脚本（尤其 10 类）先看头部注释与危险参数，确认目标路径是变量而非写死。
- **路径用 `$PSScriptRoot`**：脚本内部引用同目录文件不得写死 `G:\AIrenwu\...`，搬家不用改代码。
- **编码**：`.ps1` 存 UTF-8 **带 BOM** + CRLF；`.cmd/.bat` 用 GBK 无 BOM。否则 PowerShell 5.1 会把中文当乱码。
- **解释器**：Python 一律用正主 `C:\Users\Admin\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe -X utf8`，不要用系统 PATH 里的。
- **`_已废弃` 前缀**：已退役但留作证据的脚本按 `03_备份\_已废弃脚本归档_<日期>` 归档，不在本目录堆放。

## 现状

14 个分类目录（`00_工作区治理` 框架 + `01`–`14` 用途分类）。新增脚本请归入最贴近的现有分类；确实没有合适分类再新建编号目录，并在本表补一行。完整放置与命名规则见 [工作区规范](../.agents/rules/workspace.md)。

> **框架化（2026-12-13）**：工作区治理从「两个各自为政的脚本」收成「主程序 + 组件」。`check-workspace.ps1`（04 类）与 `workspace-slim.ps1`（03 类）保留为**薄封装**，逻辑单一真源在 `00_工作区治理/components/`；活体保护清单、体积阈值、H 盘归档根统一在 `config/workspace.config.json`，改规则只改配置，不再到处改脚本。

## 逐脚本明细（2026-12-01 从根 README「脚本索引」原样迁入）

> 下面各节内容未改写，只是换了位置；脚本名均相对本目录对应分类子目录。

### 00_工作区治理 — 治理框架（主程序 + 组件）
| 文件 | 作用 |
|---|---|
| `workspace.ps1` | **主入口/调度器**：`check` / `slim` / `index` / `archive` / `help`。稳定的总接口，内部换组件不影响调用方 |
| `lib/Workspace.psm1` | 共享库：根路径推导、配置加载、体积统计、任务夹枚举、活体判定、索引合并、参数解析。组件都从这里取公共能力 |
| `config/workspace.config.json` | **单一配置**：活体保护清单、体积阈值、H 盘归档根、可清理类别。改规则只改这里 |
| `components/check.ps1` | 组件：规范只读自检（命名/分层/索引覆盖/活体）。默认全量；`-Scope archive -Task 名` 只核本次归档（报告/索引/计数），不扫历史体积与系统项。旧 `04_规则审计/check-workspace.ps1` 薄封装到此 |
| `components/slim.ps1` | 组件：膨胀体检（依赖/构建/缓存/临时profile/日志、超限任务夹与大文件）。旧 `03_工作区扫描/workspace-slim.ps1` 薄封装到此 |
| `components/index.ps1` | 组件：任务索引覆盖校验与按月统计（`-Missing` 列出未进索引的任务夹） |
| `components/archive.ps1` | 组件：老任务按月打包迁出（默认 dry-run，`-Apply` 打包→解压校验→移除原夹，自动跳过活体） |

用法示例：
```powershell
pwsh -NoProfile -File 脚本库\00_工作区治理\workspace.ps1 check
pwsh -NoProfile -File 脚本库\00_工作区治理\workspace.ps1 check -Scope archive -Task YYYY-MM-DD_任务名
pwsh -NoProfile -File 脚本库\00_工作区治理\workspace.ps1 slim -Apply -Categories cache,logs
pwsh -NoProfile -File 脚本库\00_工作区治理\workspace.ps1 archive -Month 2026-11 -Apply
```

### 01_git账号验证 — Git 账号检查 / 验证 / 邮箱修复
| 脚本 | 作用 |
|---|---|
| `git-accounts-check.ps1` | 盘点本机两个 git 账号（config/ssh/cmdkey/gh/GCM） |
| `verify_gitcode.py` | CredReadW 读 GitCode 凭据 + api/v5/user 活验（不回显密钥） |
| `store-git-credential.py` | 把 GitCode/AtomGit 令牌存进 Windows 凭据管理器：getpass 隐藏输入、令牌形状闸门（挡住「把命令当密钥粘贴」）、用户名不留系统账户名默认值（2026-10-15 由会话产物沉淀，原名 `store-atomgit-credential.py`） |
| `check_gitcode_emails.py` | 查 GitCode 账号绑定邮箱（api/v5/emails） |
| `verify-github.ps1` | GitHub 验证初版（**已废弃**，jq 内嵌双引号被 PS5.1 拆参） |
| `verify-github2.ps1` | GitHub 验证（系统代理/进程排查） |
| `verify-final.ps1` / `verify-final2.ps1` | GitHub 账号/仓库最终验证（显式 -X GET） |
| `verify-proxy7890.ps1` | 验证 7890 代理可用 |
| `fix-commit-email.ps1` | 改全局提交邮箱为 chicatancau@gmail.com |
| `verify-attribution.ps1` / `verify-cw-attribution.ps1` | 验证提交归属（author.login） |

### 02_提交推送 — 三仓库提交 / 推送
| 脚本 | 作用 |
|---|---|
| `precheck-commit.ps1` | 提交前预检（远端/进程/并行会话） |
| `commit-fullstack.ps1` | fullstack-code 分 5 次提交 |
| `commit-codeweave.ps1` | CodeWeave 提交 + 推送 |
| `push-cw-chunked.ps1` | CodeWeave 67 提交分块推送（大包被重置的解法） |
| `msg-cw.txt` / `msg-fs-1..5.txt` / `msg-20261115-cleanup-scripts.txt` | 对应提交信息 |

### 03_工作区扫描
`scan-other-issues.ps1`、`scan-sync-lfs.ps1`、`scan-workspace.ps1` / `scan-workspace2.ps1` / `scan-workspace3.ps1`、
`audit_skills_quality.py`（D:\Skills 逐技能质量审计：frontmatter/触发词/死路径/搬迁前旧引用，只读）、
`regen_docs.py`（重生成 D:\Skills\README.md + THIRD_PARTY.md 来源/许可登记，未知来源记 unknown 不臆造）、
`inventory.py`（全量盘点：树状清单+统计+异常候选+Junction/重复检测；`[ROOT] [OUTDIR]` 参数化，2026-11-19 沉淀）、
`structure_review.py`（结构审查：浅层树+任务归档四目录合规+手册全树；读 inventory.py 的 filelist.csv，`[OUTDIR]` 参数化，2026-11-19 沉淀）、
`workspace-slim.ps1`（膨胀体检：只读列出 node_modules/构建产物/缓存/临时 profile/日志等可清理项、>200MB 任务夹、>10MB 大文件，输出 Markdown/CSV；`-Apply -Categories` 才按白名单类别删，2026-12-13 沉淀）

### 04_规则审计
`audit-snapshot.ps1`、`audit-probe2.ps1` … `audit-probe8.ps1`（规则审计探针）、
`audit_all.py`（技能路由+省 token 安装的全量只读体检，11 组 57 项；原在「04_规则审计（机器快照）」，2026-11-19 并入本类消除编号撞车）、
`check-workspace.ps1`（**工作区规范只读自检**，对应 `.agents/rules/workspace.md`：根目录白名单 / 任务夹命名与分层 / 各 README 索引覆盖与计数 / 本次改动脚本不写死根路径且含中文的 .ps1 带 BOM / WindowCenter·Junction·dsh-preset-switcher 活体依赖；不递归 03_备份；有 FAIL 退出码 1；2026-12-01 新增）

### 05_建仓预检与密钥扫描
`repo-precheck.ps1`（目录盘点+根部密钥扫描）、`repo-precheck-dirs.ps1`（候选目录扫描）、
`gemini-pack-classify.ps1`（掩码分类）、`gemini-pack-passcontext.ps1`（掩码上下文）、
`probe_provenance.py`（识别真实来源：licence 文本/clawx 元数据/SKILL.md 上游 URL/cc-switch repo_owner 列，不猜）、
`probe_qoder_push.py`（推 QoderToolkit 前：licence+密钥扫描+垃圾检测，13k 文件限定文本跳二进制）、
`scan_handbook_secrets.py`（手册密钥扫描：AWS_AKID/GitHub_PAT/OpenAI_key 等正则）

### 06_建仓与双推
`create-github-repo.ps1`（gh 建 GitHub 私有库）、`create_gitcode_repo.py`（GitCode v5 建私有库）、
`init-and-push.ps1`（init+提交+双推+验证）、`msg-repo.txt`（初始提交信息）、
`fix_byte_fidelity.py`（修 D:\Skills 首次 add 早于 .gitattributes 致 79 文件 CRLF→LF 归一化，按当前属性重暂存使 blob=磁盘字节）、
`gitcode_push.py`（建 GitCode 镜像库并推送，密钥从 Windows 凭据管理器读不回显；`<repo-name> <local-path> [--create-only]`）、
`verify_restore.py`（证明备份真可还原：从各远端 clone 到临时目录逐文件 sha256 比对活体库；"push 成功"不算证据，字节一致还原才算）

### 07_机器修复与clash清理 — 机器修复 / 依赖 / 手册记录移动 / 本仓库同步
`fix-machine.ps1`、`install-flask.ps1`、`move-sandbox.ps1`、`move-vslang.ps1`、
`admin-fix-worker.ps1` + `run-admin-fix.ps1` + `fix-admin-items.cmd`（Radmin metric 提权修复；clash 段已退役为**仅报告存在性**）、
`make-admin-cmd.ps1`（v1 生成器，**已加 exit 0 永久停用**：一跑就会把「0 文件就删」危险逻辑写回 .cmd）、
`clash-inspect.ps1`（只读排查；精确 `*verge*`/`*mihomo*` 判存活，FlClash 单独列出；枚举加 Test-Path 护栏防「遍历到父目录」）、`set-unzip-open-default.cmd`、
`clash-cleanup-precheck.ps1` + `clash-cleanup-worker.ps1` + `run-clash-cleanup.ps1`（clash 残留目录：六项引用预检→提权完整枚举→逐文件删除→ItemNotFoundException 判别复核）、
`make-admin-cmd-v2.ps1`（重生成退役版 fix-admin-items.cmd，去掉「0 文件就删」危险逻辑）、
`sync-repo-clash.ps1` + `msg-clash-cleanup.txt`（clash 清理轮增量提交与双推）、
`sync-repo.ps1`（**通用**增量提交+双推：`-MsgFile` 传提交信息，含隐私/体积护栏与双远端 HEAD 比对；**内置出口回退**——2026-11-13 实测 7890 端口活但穿它打 GitHub 报 EOF/TLS 0A000126、直连反而通，故 origin 推送失败时自动用 per-command 覆盖走直连，**不改全局配置、不换地址**）、
`verify-optimizations.ps1` + `msg-retire-autodelete.txt`（退役验证：解析检查+活删除断言+v1 惰性哈希比对；**只数活代码行**，注释里提及 Remove-Item 不算）、
`diag-github-push.ps1`（GitHub 推送失败分层诊断：7890 真实握手 / 监听条目**不加 State 过滤** / 进程身份 / git 与系统代理 / 最小真实请求 / ls-remote；只用纯 fetch，绝不 `push --dry-run`）、
`try-direct-github.ps1`（直连判别 + per-command 出口覆盖完成双推 + 双远端比对 + 全局配置回读）、
`verify-remote-heads.ps1` + `msg-verify-verdict.txt`（**双远端 HEAD 三态校验**，`sync-repo.ps1` 末尾自动调用：有界读取 `http.lowSpeedLimit/lowSpeedTime` + 3 次重试 + 直连回退 + 40 位 hex 校验 + `api.github.com` 交叉核对；判定分 **VERIFIED / UNVERIFIED（读不到，明确不是不一致）/ 真 MISMATCH**，退出码 0/2/1。教训：无界 `ls-remote` 卡 300 秒返回空会误报不一致；PowerShell **函数内 `Write-Output` 会污染返回值**，诊断必须走 `Write-Host`）、
`msg-final-index.txt`（索引补齐的提交信息）、`msg-egress-fallback.txt`（出口回退轮提交信息）、
`restore_from_bin.py`（解析回收站 $I 元数据证明删了什么/何时/从哪，还原技能库/默认窗口所属文件）、
`search_recycle.py`（在回收站搜被清掉的 skill-router/headroom 文件）、
`who_reverted.py`（追查谁在 02:23:48 回退了 D:\Skills\skill-router\router.py；shutil.copy2 保留 mtime，镜像还原是头号嫌疑）、
`msg-organize-20261115.txt` / `msg-organize2-20261115.txt` / `msg-session-cleanup.txt`（归类/会话清理轮提交信息）、
`wait-steam-then-wallpaper.ps1`（Wallpaper Engine 开机自启辅助，2026-12-17 起由 Run 项 `WallpaperEngine` 调用：等 `steam.exe` 出现且 `connection_log.txt` 有晚于本次 Steam 启动时间的 `[Logged On` 记录后再 `wallpaper64.exe -silent`；超时 900 秒仍兜底启动；路径从注册表 `SteamPath` + `libraryfolders.vdf` 推导；点源加载时只定义函数不执行主流程，便于单测）

### 08_实验与预览 — 实验 / 预览测试
`vslang-probe.ps1` + `02_项目代码/vslang-probe/`（VSLANG A/B 实验夹具与日志）、
`preview-test.ps1` / `preview-fixture-test.ps1` + `02_项目代码/preview-fixture/`（flask 预览最小夹具）

### 09_机器体检与垃圾扫描 — 电源方案 / 全零损坏 / Agent 产物（2026-11-15 重建，原脚本随 %TEMP% 被更新重启清掉）
`power_schemes.py`（电源方案盘点：`powercfg -query` 归一化后 sha256 判重；`--delete` 对微软内建与当前活动方案硬拒绝；
`--backup DIR` 把 `.reg` + 方案名清单导出到 DIR，**DIR 落在 TEMP 直接拒绝**返回 3；背景：Driver Booster 每运行一次多复制一份同名方案）、
`zero_fill_scan.py`（扫「尺寸正常但内容全 `0x00`」的断电后遗症：头 1 MiB + 中点取样先判，`--full` 逐字节确认，
输出严格分「全零 / 疑似 / 有内容 / 读不了」四档，稀疏文件用 `GetCompressedFileSizeW` 单独标；
判据正负对照已在本机临时夹具上跑过）、
`agent_artifacts.py`（各 AI Agent 与工具产物点位：大小 / 文件数 / 静默天数 / 档位「安全·需确认·禁区」，**只报告不删除**；
本机 `DisableLastAccess=1` 所以只看 mtime）
经验记录在手册：`本地AI使用手册\03-通用\03-调试与验证\踩坑-电源计划被驱动更新工具复制成同名方案且FriendlyName是REG_EXPAND_SZ.md`、
`本地AI使用手册\03-通用\04-工程规范与安全\踩坑-回退备份与取证放TEMP会被更新重启清空且日志会滚存.md`

### 10_清理与空间回收 — 回收站 / 临时文件 / 系统日志
`cleanup_round2.ps1`（五段式清理：各盘空间快照 → 回收站（`Clear-RecycleBin` + 直接删 `$RECYCLE.BIN` 残渣，留目录壳）→
临时文件（`%TEMP%` / `Windows\Temp` / CrashDumps）→ `C:\Windows\Logs` → 其它候选（`SoftwareDistribution\Download`、
`C:\$SysReset`、Prefetch、WER）；**默认 `-DryRun` 只盘点，`-Apply` 才真删**，日志落任务目录 `02_证据日志`，
脚本库副本落 `%TEMP%\dsh-cleanup-logs`）、
`survey_junk.ps1`（盘点回收站 / 各垃圾候选 / 各盘现状）、
`inspect_recycle.ps1`（回收站按扩展名、按盘、最大文件、月份分布统计）、
`read_recycle_meta.ps1`（解析 `$I` 元数据还原原始路径：v2 偏移 8=原始大小、24=路径长度、28 起 UTF-16LE）、
`archive_recycle_list.ps1`（**删前存档**：回收站完整清单写成 CSV，删后仍可追溯删了什么；**带 `-Tag` 参数防覆盖历史存档**，
如 `-Tag 20261116_r3` → `回收站清单_删除前_20261116_r3.csv`）、
`analyze_recycle_authored.ps1`（按顶层目录聚合来源，判定哪些可能是用户原创内容、需人工过闸）、
`restore_selected.ps1`（按「原始路径前缀 → 目标根」规则表定向还原，命中后逐个数文件数与字节数校验）、
`system_cleanup_worker.ps1` + `run-system-cleanup.cmd`（**需管理员**的三个系统目录清理：`Windows\Logs` 只删
`.log/.etl/.txt/.cab/.old`、`SoftwareDistribution\Download` 先停 `wuauserv` 再删后重启、`C:\$SysReset`、`MEMORY.DMP`；
`.cmd` 用 `fltmc` 判管理员 + 自我提权护栏 + `choice` 取消档最大数最先判；**默认菜单 [1] 仅盘点**，[2] 才真删；
`Windows\Logs` 里没有 `.evtx`，实测 237 文件 = `.etl` 202 + `.log` 19 + `.json` 11 + `.xml` 5，故只命中 221 个）、
`msg-archive-round3.txt` / `msg-handbook-include.txt`（第三轮归档/手册纳入轮提交信息）
实测与判据（2026-11-15）：回收站 52,956 文件 / 21.22 GB 一次清空，全盘合计 +22.42 GB；
`C:\Windows\Logs`、`C:\$SysReset`、`SoftwareDistribution\Download` **非管理员删不掉**，按判据纪律记「失败」不记「已清理」；
还原**目录**必须 `robocopy /E`——`Copy-Item` 不加 `-Recurse` 只建空壳，且目录 `Length` 为 0 会让大小校验误报 PASS。
实测（2026-11-16 第二轮）：回收站又积 8,748 文件 / 2.09 GB → 清空；`%TEMP%` 1,480.8 MB → 73.1 MB；合计 +3.53 GB。
系统目录仍未清（非管理员），改用 `run-system-cleanup.cmd` 双击提权处理，脚本已 DryRun 验证：`Windows\Logs` 可删 221 个 / 27.3 MB。
**坑**：`Get-ChildItem -LiteralPath ... -Recurse -Include *.log` 的 `-Include` **不过滤**（PowerShell 已知行为），
必须改成 `Where-Object { $_.Extension -in '.log', '.etl' }`，否则会连 `.json/.xml` 一起删。


### 11_电源与游戏模式 — 高性能场景自动切电源计划

`游戏模式自动切换.ps1`（SYSTEM 计划任务 `GameModeAutoSwitch` 常驻）：办公时「办公静音」+ GPU 锁 210~1500MHz；
三层触发任一命中即切「游戏性能」并解除 GPU 限频——① 进程名白名单 51 项；② 游戏库路径白名单 3 项
（两个 Steam 库 + `D:\DaVinci`，今后 Steam 新装的游戏自动覆盖）；③ GPU≥50% 或 CPU≥70% 连续 4 次采样兜底。
退出需三条同时不满足并持续 15 次采样（约 75 秒）。另设 25 个常驻进程排除名单，防止「一开机就高性能」。

`信标.ps1`（规则维护工具）：`-Add "软件名"` 自动定位 exe → 查重 → 写入脚本的信标追加区 → 备份 → 重启任务 → 立即切高性能；
`-Scan` 全盘自检（Steam 库 + 注册表 + 各盘大体积 exe，自动过滤组件噪音）；`-List` 列出规则；`-Status` 查当前状态。
固定操作说明书：`E:\DeskBox\实用小工具\高性能信标.md`（2026-12-15 用户指定）。以后用户说「把某软件加进高性能」，
先读该说明并执行 `-Add`；只加按需运行的高性能主进程，常驻客户端、后台服务和 AI 会话进程不硬加，避免长期占满资源。

实测（2026-12-06）：路径级触发 21:01:26 生效、自动回落 21:03:14；单次匹配开销 26 ms。
**坑**：本机 PowerShell 7.6.4 不接受数组尾随逗号（`@('a', 'b',)` 报 `Missing expression after ','`）；
`$status` 与脚本参数 `[switch]$Status` 同名，PowerShell 变量名不区分大小写，会把字符串强转成 SwitchParameter 而报错。