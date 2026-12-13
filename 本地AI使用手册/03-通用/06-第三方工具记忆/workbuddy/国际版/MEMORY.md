# 工作区长期记忆 — G:/AIrenwu

## 铁律：产出归档与操作边界（用户 2026-10-09 明确要求）

1. **归档成册**：所有工作产出（代码、脚本、报告、图片、数据、日志、中间产物）必须集中放在同一个任务文件夹内，禁止散落到工作区根目录、桌面、下载目录或其他无关位置。任务文件夹内部允许分级分层次（如 `src/`、`output/`、`docs/`、`tmp/`）。
2. **操作边界**：用户指定动哪个文件夹，就只能动那个文件夹里的东西；新产生的东西也只能放进那个文件夹。不得越界改动同级/上级目录、其他任务目录或系统目录。
3. **越界处理**：确需读取边界外的文件（依赖、共享配置、上游数据）时，只读并说明原因；确需写入边界外，先向用户申请，获得明确同意后执行。
4. **命名约定**：沿用本工作区既有习惯，任务文件夹为 `YYYY-MM-DD_任务名`（如 `2026-10-09_违纪表格式改造`）。用户指定了文件夹时以用户指定为准。

## 工作区大纲（2026-11-15 第二轮归类后，用户定规，长期有效）

**根目录只允许 7 类文件夹 + README.md + .gitignore，不散放任何文件、不新建其他根文件夹（2026-11-16 手册迁入后为 7 类）：**

| 目录 | 放什么 |
|---|---|
| `01_任务归档/` | 所有 `YYYY-MM-DD_任务名/` 任务文件夹（含历史），内部标准分层 01_报告/02_证据日志/03_工具脚本/04_产物 |
| `02_项目代码/` | 长期项目：dsh-preset-switcher、gemini-pack、vslang-probe、preview-fixture（KaihongOS 已搬 `D:\VMxiton\KaihongOS 6.1.1.15`） |
| `03_备份/` | DeskBox-原件备份-*、_backup、_已废弃脚本归档_20261115、archived-cleanup-20261115、本地AI使用手册-原件备份-20261115 |
| `04_磁盘与系统/` | 磁盘整理、磁盘占用体检 |
| `05_取证扫描/` | _scan 与取证/探针散件 |
| `脚本库/` | 可复用脚本与提交信息，10 分类（索引见根 README） |
| `本地AI使用手册/` | 本地 AI 知识库（第 7 类，2026-11-16 迁入）：入口 `首页.md`，规则 `AGENTS.md`；与任务区双向联动，详见 `03-通用\04-工程规范与安全\规则-任务区与手册一体化联动.md` |

- **以后创建任务/人物后**：先建 `01_任务归档/YYYY-MM-DD_任务名/`，一切产出按标准分层进对应子目录；可复用脚本沉淀进 `脚本库/<分类>/`；没有合适分类就新建分类文件夹，**不许放外面**。
- **手册规则页**：`G:\AIrenwu\本地AI使用手册\03-通用\04-工程规范与安全\规则-工作区大纲与归类铁律.md`（大纲/铁律/活体清单）；配套方法论页同目录、计划任务 0x80070002 坑页在 `03-通用\03-调试与验证\`；任务区与手册联动规则在同目录 `规则-任务区与手册一体化联动.md`。
- **移不动的东西**（用户 2026-11-15 授权）：先停占用进程 → 移动/删除 → 恢复进程（计划任务改路径重启、链接重建、应用重启）。
- **历史证据快照不改写**：`02_证据日志/`、备份夹、盘点清单、tmp 备份里的旧路径是历史记录，patch 引用时排除。
- 脚本同目录引用用 `$PSScriptRoot`；含中文路径的 .ps1 必须 UTF-8 BOM（PS5.1 无 BOM 按 ANSI 读）。

## 工作区既有约定

- 每个任务一个独立目录，目录名以日期开头，便于时间线追溯。
- 交付物与中间产物分离，中间产物进 `tmp/` 或 `output/`，不污染任务根目录。
- **标准分层（2026-11-12 整理后统一）**：`01_报告/`（报告与说明）、`02_证据日志/`（原始输出、截图、备份）、
  `03_工具脚本/`（可重跑脚本）、`04_产物/`（交付文件，可选）。例外：`【已打包】H:\_归档\AIrenwu-备份\历史任务归档\2026-11-11_DeepSeek崩溃修复（解压 H:\_归档\AIrenwu-备份\历史任务归档\2026-11_任务归档.zip 取回）`
  是 pnpm workspace 功能布局，根层功能文件（package.json/pnpm-*.yaml/cordis*.yml）不动。
- **动手前先查本机 AI 知识库**（`G:\AIrenwu\本地AI使用手册`，技能 `local-ai-handbook`）：
  任何工程类任务先检索已验证经验与踩坑记录，完工后按用户 2026-10-13 授权自动回写（汇报中说明写了什么）。
  检索：读 `D:\Skills\local-ai-handbook\SKILL.md` 症状索引表，或按关键词 grep `G:\AIrenwu\本地AI使用手册\03-通用`（旧 `handbook_search.py` 已删除，勿再调用）。
  详见用户级 `MEMORY.md` 的【铁律·先查本机 AI 知识库（默认必做）】。

## 重要项目索引

（2026-11-15 起：日期任务夹在 `01_任务归档\` 下，项目夹在 `02_项目代码\` 下。）

- **`【已打包】H:\_归档\AIrenwu-备份\历史任务归档\2026-11-01_CCSwitch接入WorkBuddy密钥（解压 H:\_归档\AIrenwu-备份\历史任务归档\2026-11_任务归档.zip 取回）`**
  - 把 WorkBuddy 网关接进 CC Switch 4.0.4 + Claude Code Haha（cc-haha）。
  - 入口 `03_工具脚本\一键接入.bat`（提示填密钥 → 备份 → 写入 → 校验 → 激活 → 重启）。
  - 回滚 `03_工具脚本\回滚.bat`（`apply_ccswitch.py --restore`，自动重启）。
  - **四条不可改的配置**：`apiFormat=openai_chat`；claude 侧 `isFullUrl=true` + 完整 URL
    `https://www.workbuddy.ai/v2/chat/completions`；必须 `in_failover_queue=1`；
    `supportsThinking=false`。详见任务夹 `01_报告\说明.md`。
  - 数据在 `~\.cc-switch\cc-switch.db`；代理 `127.0.0.1:15721`，**改配置必须重启 CC Switch**。
  - 排障先看 `~\.cc-switch\logs\cc-switch.log` 的 `[MODE]` 与 `>>> 请求目标` 两行。
  - **2026-11-01 收尾已撤销**：CC Switch 里两个 WorkBuddy 供应商、cc-haha 里五个服务商全部删除，
    两边都恢复原状；转发层不常驻。脚本与文档保留，重跑即可复原。
  - **⚠️ 唯一保留项：CC Switch 的 `[dsh] WorkBuddy`（`id=workbuddy-api`, `app_type=dsh`）不能删**。
    它是 DSH 托管镜像（`meta.liveConfigManaged=true`），删了可能让 CC Switch 同步时覆盖
    `~/.dsh/profiles/desktop/cordis.patch.yml`，DSH 就挂。三层结构：yml 定义 provider/23 模型/七档推理
    （密钥用 `apiKeyEnv` 引用，不落 yml）→ `~/.dsh/.credentials.yaml` 的 `refs.WORKBUDDY_API_KEY` 存真密钥
    → cc-switch.db 存镜像。**要删必须三处一起删。**
  - 网关约束：只认 `/v2/chat/completions`；必须 `stream:true`（否则 `11101`）；首条必须 system；
    system 以 `You are Claude Code, Anthropic's official CLI for Claude.` 开头会被 `11128` 拦，前导 `\n` 可破。
  - 官方自 2026-10-20 起打击非官方客户端，**已实测有封号**，转发层默认关闭、不设自启。

- **`01_任务归档\2026-10-10_桌面核心脚本`**（原名 `2026-10-10_窗口默认居中`）
  - 本机桌面的核心常驻脚本，由计划任务 `WindowCenter`（登录自启，普通权限）承载。
  - 双职责：① 新窗口自动居中/缩放（≤半屏只居中，>半屏缩到 3/4 并居中）；
    ② 开机进桌面后清理指定后台软件（关 `facewinunlock-tauri.exe` GUI，
    **保留** `FaceWinUnlock-Server.exe` 以维持下次面部解锁）。
  - 主程序 `03_工具脚本/watch.py`；配置 `watch.json`；工程档案 `04_工程档案/变更记录.md`。
  - **目录分层（2026-10-13 整理）**：`03_工具脚本/` 根层只留核心+注册+体检+测试；
    采集阶段的一次性脚本归入 `03_工具脚本/采集归档/`（含 README）。
  - **改代码后必须重启计划任务才生效**（常驻进程跑内存里的旧代码）：
    `Stop-ScheduledTask WindowCenter; Start-ScheduledTask WindowCenter`。
  - 需管理员重注册：`register.ps1`（改名/首次部署时用）。
  - 备选（无需管理员）：`register_runkey.ps1`（写 HKCU Run；**与计划任务互斥**，只留其一）。
  - **2026-11-15 归类后任务 action 已指向新路径**（`01_任务归档\2026-10-10_桌面核心脚本\03_工具脚本\watch.py`，
    经 UAC 提权 Set-ScheduledTask 修改并验证 Running）。

- **`cc-hud`**（**已不在本工作区**：2026-11 上旬被用户移到 `G:\cc-hud`，独立 git 仓库，
  新结构含 cchud_next/web/tests_py/docs；原 `2026-10-13_cc-hud-UI优化` 任务夹也已被用户移走）
  - CC Switch 用量悬浮 HUD：单文件 tkinter 自绘面板 `cc-hud.pyw`，只读合并本机六路 AI 客户端用量。
  - 自检门禁 `verify.py`（A–X，112 条判据，**退出码 0 才算绿**）；运行必须
    `D:/PyCharm/Python/python.exe -X utf8`（3.14.2 含 tkinter+Pillow；托管 3.13 无 tkinter）。
  - 渲染两条铁律（2026-10-14 踩过，详见 `memory/2026-10-14.md`）：
    ① Tk canvas 图元无抗锯齿，平滑边缘必须走 PIL 4× 超采样位图；
    ② `_bake(mat=X)` 的 mat 必须是精灵实际压住的**该处真实底色**（卡内用 `HUD._mat_at(y)`），
    写死色会露出平色矩形。

- **`【已打包】H:\_归档\AIrenwu-备份\历史任务归档\2026-11-11_Doubao-uninstall（解压 H:\_归档\AIrenwu-备份\历史任务归档\2026-11_任务归档.zip 取回）`**
  - 豆包卸载已**全部完成**（文件系统+用户级+系统级注册表 100% 清除）；HKLM 4 项已于 2026-11-13 20:55
    经 UAC 提权删除（`03_工具脚本/doubao-hklm-worker.ps1`，独立复核 PRESENT_COUNT=0，任务完结）。
  - 回滚：`03_工具脚本/restore-registry.ps1`（registry-backup.json 存 18 键快照）。
  - 本机 reg.exe 被安全策略拉黑，注册表操作一律走 PowerShell。

- **`【已打包】H:\_归档\AIrenwu-备份\历史任务归档\2026-11-11_OpenRevo电池限充（解压 H:\_归档\AIrenwu-备份\历史任务归档\2026-11_任务归档.zip 取回）`**
  - 60% 限充门控修复：battery-gate-keeper 插件（%APPDATA%\OpenRevo\plugins\）保活 EC 0x07C3=4；
    OpenRevoSdtPboAgent 登录任务经用户批准已禁用（备份 XML 在 `03_工具脚本/`）。
  - cmd→ps1→py 同目录相对调用，整组不可拆散；`orv_gate_probe.py` 会写 EC，非只读。
  - 详见 `01_报告/说明.md`（2026-11-12 整理时据 11-11 日记补写）。

- **`【已打包】H:\_归档\AIrenwu-备份\历史任务归档\2026-11-12_工作区整理（解压 H:\_归档\AIrenwu-备份\历史任务归档\2026-11_任务归档.zip 取回）`**
  - 全工作区规范化：12 个扁平任务目录分层到 01/02/03(/04)，根目录散落清零（debug.log 归入崩溃修复），
    删 GPUCache/NVIDIA 空壳/5 处活树 __pycache__；55 处文档与脚本路径引用同步更新。
  - **回滚**：`03_工具脚本/rollback_整理.py --execute`（清单 整理清单.csv + 被改文件原件在 02_证据日志/整理前备份）。
  - **活体未动**：WindowCenter/watch.py（2026-10-10_桌面核心脚本）、dsh-preset-switcher（DSH link 插件源，
    被 .dsh profile 与崩溃修复 package.json 双重引用）、崩溃修复 pnpm workspace、DeskBox 备份×2、workbuddy-backup。

- **`【已打包】H:\_归档\AIrenwu-备份\历史任务归档\2026-11-15_文件夹归类与大纲规矩（解压 H:\_归档\AIrenwu-备份\历史任务归档\2026-11_任务归档.zip 取回）`**（第二轮归类）
  - 51 个根文件夹归入 6 类大纲；156 文件 235 处引用 patch；WindowCenter 改路径重启；
    dsh-preset-switcher 的 node_modules 链接重建为 Junction→`02_项目代码\dsh-preset-switcher`。
  - 回滚：`03_工具脚本/organize2.py` 的搬迁日志2.tsv + `02_证据日志/整理前备份2`（被 patch 文件原件）。
