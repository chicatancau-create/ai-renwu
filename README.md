# AIrenwu 脚本仓库

G:\AIrenwu（AI 任务工作区）的版本化备份，**双平台私有仓库**，免得日后找不到。

- GitHub：`https://github.com/chicatancau-create/ai-renwu`（私有，remote 名 `origin`）
- GitCode：`https://gitcode.com/zhoumoyukuai/ai-renwu`（私有，remote 名 `gitcode`）
- 提交身份：`chicatancau@gmail.com`（两平台均计入贡献归属）

## 工作区规范（开工必读，2026-12-01 建立）

**所有智能体在本工作区新增内容前，先读 [.agents/rules/workspace.md](.agents/rules/workspace.md)**（唯一权威版本；`AGENTS.md` 有摘要）。
它规定：新内容放哪里、怎么命名、任务夹分层、不许散放、不写死绝对路径、编码换行格式、体积与入库、多会话提交纪律、禁区与收尾自检。
自检脚本：`pwsh -NoProfile -File 脚本库\04_规则审计\check-workspace.ps1`（只读；FAIL 必须处理，WARN 是已登记的历史存量）。

## 根目录大纲（2026-11-15 第二轮归类后，长期规矩；2026-12-01 校准）

**根目录只允许下列 8 类文件夹 + 本 README + `AGENTS.md` + `.gitignore` + `.gitattributes` + `.editorconfig` + `.ignore` + `.agents/`（另有应用私有记忆目录），不散放任何文件、任何新文件夹。**

| 目录 | 放什么 |
|---|---|
| `01_任务归档/` | 所有 `YYYY-MM-DD_任务名/` 任务文件夹（含历史任务），内部标准分层 `01_报告 / 02_证据日志 / 03_工具脚本 / 04_产物 / 05_原件备份(可选)` |
| `02_项目代码/` | 长期维护的 9 个项目：`ai-daily-checkin/` `dsh-preset-switcher/` `dsh-tools/` `dsh-session-json-fix/` `dsh-llm-stream-repair/` `gemini-pack/` `vslang-probe/` `preview-fixture/` `douyin-group-collector/` |
| `03_备份/` | 原件备份与配置备份：`DeskBox-原件备份-*` `_backup/` `_已废弃脚本归档_20261115/` `archived-cleanup-20261115/` `本地AI使用手册-原件备份-20261115/` `配置备份_20261126/` |
| `04_磁盘与系统/` | `磁盘整理/` `磁盘占用体检/` `磁盘日报/` `C盘整理/` 等磁盘/系统级盘点 |
| `05_取证扫描/` | `_scan/` 与并行会话的取证/探针散件 |
| `脚本库/` | 可复用脚本与提交信息，按用途 10 类分类（逐脚本明细见 `脚本库/README.md`） |
| `本地AI使用手册/` | 本地 AI 知识库（踩坑记录 / 规则 / 模板），约 320 文件 / 2.7 MB，**已纳入版本管理** |
| `G:/工程师教学方案/` | GZ031 赛项（双碳管理系统）离线教学工程与讲解资料，**纯学习资料，整体不入库**，见其 `README.md` |

**仓库自身文件**（2026-11-30 补齐并放行入库，2026-12-01 增补）：`.gitignore`（白名单规则）· `.gitattributes`（换行/二进制属性，此前缺失导致 79 文件被误归一化）· `.editorconfig`（编辑器统一规范）· `.ignore`（ripgrep 检索范围：放开各任务 `01_报告/`）· `AGENTS.md`（工作区规矩）· `.agents/rules/language.md`（中文规范）· `.agents/rules/workspace.md`（工作区规范）。

**分类导航**（每类目录都有自己的 README 索引）：
`01_任务归档\README.md`（任务索引 + 活体依赖 + 历史例外登记）· `02_项目代码\README.md`（9 项目）· `03_备份\README.md`（备份清单 + 危险 Junction 警告）· `04_磁盘与系统\README.md` · `05_取证扫描\README.md` · `脚本库\README.md`（10 类脚本导航 + 使用约定 + 逐脚本明细）· `本地AI使用手册\README.md` · `G:\工程师教学方案\README.md`（资料说明 + 构建产物重建方式，2026-12-11 迁出工作区）。

> **`本地AI使用手册/` 2026-11-16 从 `E:\本地AI使用手册` 迁入工作区根目录**（E 盘当时在做 ACL 修复，
> 不少会话写不进去；原目录已被移走、`E:\本地AI使用手册` 已不存在）。迁入后它成为工作区顶层目录之一（2026-11-30 校准后为 8 类中的一类），
> 并由 `.gitignore` 显式放行、随本仓库双推备份。**新记录一律写到 `G:\AIrenwu\本地AI使用手册\`，
> 不要再往 E 盘写**；旧文档里出现的 `E:\本地AI使用手册` 路径按本行理解。

> **`02_项目代码/KaihongOS/` 目前未建**：KaihongOS 的安装镜像与 QEMU/VMware 使用文档存放在
> `H:\下载\KaihongOS桌面版（x86）6.1试用版安装镜像包\`（2026-11-15 从回收站抢救还原），属资料、不入库；将来有代码再建目录。

**以后创建任务/人物后的一切产出**：按 [工作区规范](.agents/rules/workspace.md) 第 1、3 节放置与分层，禁止散落到根目录、桌面、下载目录。

**移不动的东西**（用户 2026-11-15 授权）：先停掉占用进程 → 移动/删除 → 恢复进程（计划任务改路径后重启、
链接重建、应用重启）。历史证据快照（`02_证据日志/`、备份、盘点清单）不改写、不搬运内部内容。

## 本地AI使用手册联动（2026-11-16 整合）

手册与任务区一体两面：任务区存证据与脚本，手册存可复用结论，双向互链，不孤军奋战。

- **入口**：`本地AI使用手册\首页.md`（Obsidian）；`本地AI使用手册\AGENTS.md` 是手册工作区级规则，DSH 在手册内任务自动加载。
- **开工前检索**：按症状关键词 grep `本地AI使用手册\03-通用`，或经 skill-router 按需读 `D:\Skills\local-ai-handbook\SKILL.md` 症状索引表。
- **完工回写（已授权自动）**：用户 2026-10-13 授权完工自动回写——已验证经验按 `本地AI使用手册\90-模板\问题记录模板.md` 写对应分类（verified），把握不足写 `99-收件箱`（needs-review），汇报中说明写了什么、写到哪里；写入后补分类 README、`03-通用\通用索引.md` 与 SKILL.md 症状表链接。
- **全局触发**：`~/.dsh/AGENTS.md`（≡`D:\DevCache\.dsh\AGENTS.md`）第〇节「默认先查本手册」，2026-11-16 重建（曾缺失）。
- **经验↔脚本互链**：`脚本库\README.md` 逐脚本明细 09/10 节已引用手册记录；手册记录的证据路径指向 `01_任务归档\…\02_证据日志`。
- 联动规则详情：`本地AI使用手册\03-通用\04-工程规范与安全\规则-任务区与手册一体化联动.md`。

## 知识与记忆地图（四库分治，2026-11-19 整理）

工作区融入了「本地 AI 使用手册」和「原 Qoder Agent 的全局记忆」，加上技能库与各应用私有记忆，共 **4 套知识/记忆体系**。它们实体不同、入口不同、触发方式不同、写入纪律不同——**别混为一谈**：

| 库 | 实体位置 | 是什么 | 入口 | 怎么被触发 | 写入纪律 |
|---|---|---|---|---|---|
| ① 本地 AI 使用手册 | `G:\AIrenwu\本地AI使用手册`（工作区内，Obsidian，已入库） | 已验证的工程经验/踩坑/规则/模板 | `首页.md` | AGENTS.md 第〇节 + skill-router→`D:\Skills\local-ai-handbook\SKILL.md` 症状表 | 完工回写（已授权）：verified 写分类、needs-review 写 99-收件箱 |
| ② 全局记忆（原 Qoder Agent） | `D:\Skills\global-memory`（工作区外，125 条，随技能库双远端备份） | 旧 Agent 的全局记忆/用户偏好/任务边界 | `MEMORY.md`（一行一条索引） | AGENTS.md 第〇节之二：动手前先扫索引 | **只追加**新条目+新索引行，不改写/删除已有 |
| ③ 技能库 | `D:\Skills`（工作区外，53 技能） | 可复用任务技能 | `skill-router\SKILL.md` | 默认只常驻 skill-router+headroom，其余按需读 | 经 skill-router 路由，不直接按名加载 |
| ④ 应用私有记忆 | `.memsearch\` `.workbuddy\` `.workbuddy-ai\`（工作区内隐藏目录） | 各应用自己的会话记忆 | 应用自管 | 应用内部 | **不搬不动、不手工改**（隐私/应用状态） |

### 工作区外资源导航（2026-12-11 增）

工作区外与本工作区相关的资源入口。**只登记入口，不整理其内部内容**：

| 位置 | 是什么 | 边界 |
|---|---|---|
| `G:\数据库\` | **本机专用纯数据归口**（2026-12-11 改名自 `G:\数据备份\`）：学习资料库、跨项目共享的用户数据、长期留存的数据快照 | 只放**纯数据**；AI 操作记录/脚本/AI 工具备份**回本工作区** `01_任务归档/`。当前内容：`全栈工程师学习资料库\`（13.72 GB，唯一副本）。索引见其 README |
| `D:\Skills\` | 技能库（62 技能）+ 全局记忆（`global-memory/`） | 经 skill-router 按需取用，不直接按名加载；全局记忆**只追加**不改写。详见上文四库分治表 ②③ |
| `D:\DevCache\` | 各应用状态与历史快照（codex/dsh/qoder-cli 等的会话归档、全局状态、插件缓存） | **只读**，不改写、不删除；这些是过去状态的快照，改了等于篡改历史 |
| `D:\AI-Tool-State\` | 自建工具运行态（`fullindex/` 全盘索引、`net-tools/` 网络工具、`DSH-Guard/` 防回归守护等） | 活体依赖，见上方「活体依赖与危险点」表 |
| `H:\_归档\安装包归档\` | >10MB 安装包/视频移出后的归档位置（2026-12-12 整机整理后统一到 `H:\_归档\`；旧文档的 `H:\下载\安装包归档` 按此理解） | 按 workspace.md 第 7 节，先复制比 SHA256 再删源，并留 `已移出说明.md` |

**调用链（任何工程任务）**：动手前 → AGENTS.md 第〇节查手册 + 第〇节之二扫全局记忆索引 → skill-router 判定用哪个技能 → 干活 → 完工回写手册（已授权）。
- 全局记忆刷新（单向导入 Qoder 新增，no-clobber）：`C:\Users\Admin\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe -X utf8 D:\Skills\global-memory\sync_from_qoder.py`。
- 记忆导入与 6 Agent 接线详情：`01_任务归档\2026-11-19_导入Qoder全局记忆\01_报告\导入与接线报告.md`；规则：`本地AI使用手册\03-通用\02-AI协作与提示词\规则-全机AI共享全局记忆存D盘Skills库并接线各Agent.md`。
- **任务证据**在 `01_任务归档`、**可复用脚本**在 `脚本库`——它们是产出与工具，不是"记忆"，别和上面 4 库混淆。

## 活体依赖与危险点（搬动/删除前必查）

| 对象 | 依赖/危险 | 后果 |
|---|---|---|
| `01_任务归档\2026-10-10_桌面核心脚本\03_工具脚本\watch.py` | 计划任务 **WindowCenter** 运行中（`D:\PyCharm\Python\pythonw.exe`） | 移动/删除→窗口居中失效 |
| `02_项目代码\dsh-preset-switcher` | DSH desktop profile 以 `link:` 引用，node_modules 内 Junction | 移动/改名→预设切换插件失效 |
| `03_备份\archived-cleanup-20261115\node_modules` | 🔴 Junction 指向活体 `D:\DevCache\.dsh\profiles\desktop\node_modules` | 递归删该备份会**穿透删活体依赖**；须先 `rmdir` 拆链接 |
| `脚本库\07_机器修复与clash清理\sync-repo.ps1` | 本仓库双推入口，内置 `git add -A` | 多会话并行时会把**别人的未提交改动**卷进提交（见「日常用法」警告） |
| 根目录临时探针散件（`_*.py` / `_tmp_*` 等） | **可能有并行会话正在写** | 属临时探针，**勿动**；工作区整理时只把**已确认无进程占用**的挪进对应任务目录（2026-11-30 处理了 26 个），不删除 |
| `D:\AI-Tool-State\fullindex\` 与 `D:\AI-Tool-State\Everything\` | 自建 Everything 兼容全盘索引；依赖 Startup `ai-search-service.vbs`、计划任务 `AI-Index-Refresh` / `AI-Search-IPC-Watchdog`、HKLM/HKCU `voidtools\Everything` 键 | 移动/删除→DeskBox 全局搜索失效；接管清单见 `01_任务归档\2026-12-02_Everything索引任务接管\01_报告\继承清单.md` |
| `D:\Tools\superuser\PsExec64.exe`（同目录 `PsExec.exe`） | Sysinternals PsExec v2.43，提权到 SYSTEM 跑卸载/杀 Session 0 进程/写 HKLM 靠它；不在 PATH，调用前 `Test-Path`；提权入口=`Start-Process -Verb RunAs` 先提 PsExec 自己，再 `-s -h` 派 SYSTEM 子进程 | 勿删；脚本示例与踩坑见 `本地AI使用手册\03-通用\03-调试与验证\踩坑-PsExec在普通shell装服务被拒需Start-Process提权.md` |

## 仓库设计：白名单 .gitignore

工作区里有大量子目录（历史任务、隐私记忆、应用状态、大备份、含密钥/venv/嵌套仓库的项目），
**不能整目录全推**。所以 `.gitignore` 用白名单：默认忽略根目录一切，只显式放行
`脚本库/` + `02_项目代码/` 下 5 个工具目录 + `本地AI使用手册/` + **各分类目录的直属 README.md**（01/02/03/04/05 的索引，2026-11-19 加，只放行 README 不放行任务内容）+ **仓库自身文件**（`.gitignore` `.gitattributes` `.editorconfig` `.ignore` `AGENTS.md` `.agents/rules/*.md`）。新增任务目录/隐私目录默认不入库；根目录散脚本也不再放行（逼着归类）。

**纳入的工具目录**：`02_项目代码/vslang-probe/`、`02_项目代码/preview-fixture/`、
`02_项目代码/dsh-preset-switcher/`、`02_项目代码/ai-daily-checkin/`（`logs/`、`报告_*.md`、`__pycache__/` 由项目内 `.gitignore` 排除）、
`02_项目代码/gemini-pack/`（仅构建脚本，排除三个大快照 .md）、`本地AI使用手册/`（2026-11-16 迁入，已密钥扫描干净后放行）。
其余 4 个项目（`dsh-llm-stream-repair` `dsh-session-json-fix` `dsh-tools` `douyin-group-collector`）不入库，原因见 `02_项目代码\README.md`。

**检索范围与入库是两回事**：根 `.ignore`（2026-12-01 加）让 ripgrep/Grep 能搜到各任务的 `01_报告/` 与任务根层 `.md`，但不改变 git 入库范围。

**排除**：`.memsearch/` `.workbuddy*/` `.agent-teams/`（隐私/应用状态）、`01_任务归档/`（历史任务）、
`03_备份/`、`G:/工程师教学方案/`（纯学习资料 + 可重建工程，2026-11-30 明确整体排除）、
`02_项目代码/KaihongOS/`、`02_项目代码/gemini-pack/0[012]-*.md`（派生快照）、
`*.log` `*.bak*` `*.tmp`（运行日志与临时件，结论已沉淀进 `本地AI使用手册/`）、
`node_modules/` `target/` `dist/` `build/` `__pycache__/`（构建产物与依赖，可重建，一律不入库）。

## 脚本索引

可复用脚本在 `脚本库/` 下按 10 类存放，分类导航、使用约定与**逐脚本明细**见 [脚本库/README.md](脚本库/README.md)（2026-12-01 从本文件迁出）。

## 日常用法

> ⚠ **多会话并行警告（2026-11-19）**：`sync-repo.ps1` 内置 `git add -A`，会把**其它会话尚未提交的手册改动**一起卷进提交。
> 多会话共用同一 git 索引时，**改用显式路径暂存**：`git add <只属本会话的路径>` → `git diff --cached --name-only` 核对只含自己的文件 →
> `git commit -F <提交信息>` → `git push gitcode main` + `git push origin main`（失败按 sync-repo 的 per-command 直连回退）→ 跑 `verify-remote-heads.ps1` 校验。
> 单会话、无他人未提交改动时才可直接用 sync-repo.ps1。

```powershell
# 单会话时：新脚本放进 脚本库/<分类>/ 后，用通用同步脚本提交+双推+校验（在仓库根执行）：
powershell -NoProfile -ExecutionPolicy Bypass -File .\脚本库\07_机器修复与clash清理\sync-repo.ps1 -MsgFile <提交信息文件路径>
# 多会话时手动（显式路径，勿 add -A）：
git add <本会话的文件路径>
git commit -F <提交信息文件>
git push gitcode main   # 国内直连
git push origin main    # GitHub，走本机 7890 出口（git 全局已配代理；失败时 per-command 直连回退）
```

> **Python 解释器**：正主用 DSH 运行时 `C:\Users\Admin\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe -X utf8`（含 numpy/pandas 等）。
> 本机 `D:\PyCharm\Python\python.exe` 的 console exe 于 2026-11-13 发现消失（`pythonw.exe` 仍在，WindowCenter 用它）；
> 备选 uv 的 `C:\Users\Admin\AppData\Roaming\uv\python\cpython-3.12.13-windows-x86_64-none\python.exe`。`python3` 是坏存根，勿用。
> `.ps1` 必须 UTF-8 BOM+CRLF、`.cmd/.bat` GBK 无 BOM（PS5.1 否则按 GBK 解析报错）。
