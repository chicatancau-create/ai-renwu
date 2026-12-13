# LightC 全功能扫描与垃圾判定报告

- 任务：把 LightC（v2.19.0，Tauri 应用，安装于 `D:\LightC`）的全部扫描功能跑一遍，逐项判定是否为真垃圾，真垃圾清掉、非垃圾保留，并列表防清错。
- 执行时间：2026-11-24 15:30 – 17:00（Asia/Shanghai）
- 执行方式：LightC 以管理员运行，本会话通过 **UI Automation（无障碍树）** 后台驱动其界面（不抢前台、不置顶），读取结构化控件树做勾选与清理；文件级证据（目录实测大小、卸载注册表、进程表）独立复核后再判定。
- 重要事实：LightC **扫描结果不落盘**，只有清理后才写 `C:\Users\Admin\AppData\Local\LightC\data\logs\cleanup_*.json`；因此所有"扫出来什么"以 UIA 控件树 dump 为准（`03_工具脚本\uia_*.tsv`）。
- 界面显示的"C 盘剩余 114.17 GB"是 LightC 启动时缓存的**陈旧值**，真实剩余以 `Get-PSDrive` 为准（清理后 146.98 GB）。

## 一、结论速览

| 模块 | LightC 扫出 | 我的判定 | 动作 | 实际释放 |
|---|---|---|---|---|
| 1 垃圾清理 | 8.83 GB / 82338 文件（10 分类） | 全部为可再生缓存/临时/日志/转储 → 真垃圾 | 已清（十分类全选） | 5.54 GB（63282 成功 / 405 失败） |
| 2 大文件清理 | 大文件榜（ram.img 4GB×2、还原点 3.38+1.13+0.77GB、Clipchamp IndexedDB 1.27GB、WSL system.vhd 722MB、Installer 6571ea.msi 556MB、Autodesk odis-cache 410MB…） | 多为**在用数据或系统回滚层**，非垃圾 | 只报告，不删 | 0 |
| 3 社交软件清理 | 4.70 GB / 8494 文件 | 临时缓存+动态缓存=垃圾；**传输文件/图片视频/聊天记录=用户数据** | 已清，但**误把用户数据一起清了**（见第五节事故） | 4.59 GB（含误删） |
| 4 AI 工具清理 | 1.41 GB / 16423 文件 / 95 缓存目录 | 除 DeepSeek(dsh)、Codex 外均为可再生缓存 → 真垃圾 | 已清 75 目录（保留 dsh、Codex） | ≈1.28 GB |
| 5 残留&缓存 | 11.36 GB / 44 项 | 25 个 0 字节空壳=垃圾；其余 19 项为**在装程序本体或用户 profile** → 保留 | 已删 25 空壳目录 | 0 B（空壳） |
| 6 系统瘦身 | WinSxS 可回收 2.88 GB | LightC 自身 `cleanup_recommended=false`、`reclaimable_packages=0` → 不建议动 | 不清 | 0 |
| 7 旧驱动清理 | 87 驱动包 / 10 高置信旧驱动 / 可处理 49（约 5.94 GB） | 确被更高排名驱动替代（设备 0/活动 0/当前 0/替代≥1）→ 真垃圾；首轮因强制同体积备份净收益 0 而取消；**用户 17:29 明确不需要回滚后执行** | 已清 10 包（备份并删除），随后按用户授权删除 5.94 GB 备份目录 | ≈4.61 GB（C 171.11→175.72） |
| 8 注册表冗余 | 没有发现冗余 | 15:03 用户已清 1 条（Obsidian.exe 键） | 无需再清 | 0 |
| 9 右键菜单清理 | 92 条目 / 6 无效 | 6 项指向已不存在的 `D:\夸克网盘v3.23.1…\QuarkCloudDrive.exe` → 真垃圾 | 已清 6 项（自动 .reg 备份） | 注册表键，≈0 B |
| 10 外壳图标管理 | 5 个此电脑第三方入口 | 夸克网盘=已卸载残留→垃圾；爱奇艺/腾讯视频/百度网盘/百度网盘同步空间=在装应用→保留 | 已删夸克 1 入口 | ≈0 B |
| 11 大目录分析 | 3 大目录 21.82 GB（Local 14.18GB…） | 分析视图，非垃圾清单 | 只报告 | 0 |
| 12 磁盘变化分析 | C 盘基线快照 500504 文件，暂无历史 | 分析视图 | 只报告 | 0 |
| 13 AI 模型空间 | 823.58 MB / 2 资产（ModernBERT-base 等，`D:\uv\data\huggingface`） | 模型权重=可再下载但属**有用资产**，非垃圾 | 只报告 | 0 |

**本次会话合计释放 ≈ 16.0 GB**（垃圾 5.54 + 社交 4.59 + AI 工具 1.28 + 旧驱动含删备份 4.61）；加上用户 15:02 自清 4.02 GB 与 16:14 一次默认勾选清理 0.20 GB，**当日累计 ≈ 20.2 GB**。C 盘剩余 175.72 GB（18:15 实测）。

## 二、垃圾清理十分类判定（模块 1）

| 分类 | 大小 / 文件数 | LightC 风险标签 | 判定 | 理由 |
|---|---|---|---|---|
| 应用程序缓存 | 8.32 GB / 70214 | 中等 | 清 | IDE 索引缓存（AndroidStudio/DevEco/IntelliJ/PyCharm 的 content.dat/records.dat）、CapCut 缓存等，打开应用自动重建 |
| 浏览器缓存 | 389.15 MB / 8980 | 低 | 清 | Chrome/Edge Cache_Data，可再生 |
| Windows 临时文件 | 86.46 MB / 2288 | 安全 | 清 | Temp 层，被占用者自动失败跳过 |
| 系统缓存 | 14.94 MB / 456 | 中等 | 清 | 可再生 |
| DirectX Shader 缓存 | 9.58 MB / 205 | 安全 | 清 | 显卡着色器缓存，自动重建 |
| 缩略图缓存 | 8.02 MB / 30 | 安全 | 清 | thumbcache，自动重建 |
| 日志文件 | 4.01 MB / 153 | 低 | 清 | 历史日志 |
| Defender 支持日志 | 2.48 MB / 7 | 低 | 清 | 诊断日志 |
| 内存转储文件 | 741.22 KB / 2 | 中等 | 清 | 崩溃转储，无调试需求即垃圾 |
| 传递优化缓存 | 665 KB / 3 | 低 | 清 | Windows Update 分发缓存 |

失败 405 项均为**被占用文件**（LaoYing Toolkit / TranslucentTB 的 temp dll、Chrome 正在写的 f_*、Defender Support、waasmedic .etl），属正常跳过，不强删。

## 三、残留&缓存 44 项明细（模块 5）

实测大小以文件级 du 为准（LightC 报值偏小且含陈旧值）。判定依据：卸载注册表 531 条 inventory、150 个在跑进程、`install_history.json`、目录内容实测。

| 项 | 实测大小 | 判定 | 理由 |
|---|---|---|---|
| 20 个 `*-updater` 目录（@opencode-aidesktop/aipc/anythingllm-desktop/atk-hub/bilibili/eisland/lobsterai/mayfly-mod-manager-electron/mineradio/obsidian/qoder-cn/qoder/wuji-optimizer/xmind/@genieworkbuddy-desktop/motrix-turbo/claude-code-desktop/kimi-desktop/supreme-debugger） | 各 0 B | **已删** | 空壳更新残留，0 收益但清掉 clutter |
| 5 个 `tw-*.tmp` + `Roaming\BtLog` | 各 0 B | **已删** | 空壳临时/日志残留 |
| `Local\Programs` | 2.27 GB | 保留 | 内含 Microsoft VS Code 1.17GB、@opencode-aidesktop 517MB、Xmind 449MB、CodeWeave 128MB = **在装程序本体**，整目录不可删 |
| `Local\Huawei` | 6.97 GB | 保留 | Emulator 5.45GB + DevEcoStudio26.0 1.51GB；emulator.exe/qemu/netsimd 在跑，install_history 有 deveco studio |
| `Local\LaoYing.Optimizer` | 0 B（15:02 已掏空） | 保留 | 空壳但应用可能仍在用，0 收益不冒险 |
| `Local\Doubao` | 3.93 GB | 保留 | 全在 User Data = 用户 profile，不可证明无价值 |
| `Local\OpenAI` | 797 MB | 保留 | 全在 Codex；codex-windows-sandbox-service 在跑 |
| `Roaming\IQIYI Video` | 272 MB | 保留 | qiyiservice 在跑 = 在装应用 |
| `Local\GitKrakenCLI` | 101 MB | 保留 | gk.exe 本体 + versions |
| `Roaming\uv` | 274 MB | 保留 | uv 管理的 Python 安装，在用 |
| `Local\com.5vnetwork` | 43.9 MB | 保留 | umivpn，install_history 有记录 |
| `Local\com.bageshuo` | 82.7 MB | 保留 | EBWebView profile |
| `Roaming\Hyperdown.exe` | 52.7 MB | 保留 | hyperdown.exe 进程在跑 |
| `Local\DlssgSm86` | 29.2 MB | 保留 | bundles 本体 |
| `Roaming\OpenCode` | 34.3 MB | 保留 | EBWebView profile |
| `Roaming\ollama app.exe` | 59.5 MB | 保留 | EBWebView profile |
| `Local\puccinialin` | 632 MB | 保留 | 应用本体子目录 |
| `Local\Aaronxnet` | 21.6 MB | 保留 | 系统运维工具本体 |
| `Local\DoubaoLinkRouter` | 5.9 MB | 保留 | bin + telemetry + deployment.lock |
| `Roaming\BoosterX` | 1.1 MB | 保留 | Data/pnp/GamesLogo/BackUp |
| `Local\FigmaAgent` | 11.1 MB | 保留 | figma_agent.exe + 自带 Uninstall.exe = 可能仍安装/便携 |

## 四、社交软件清理判定（模块 3）——含事故

| 分类 | 大小 / 文件数 | 判定 | 动作 |
|---|---|---|---|
| 临时缓存 | 580.96 MB / 6496 | 垃圾 | 清 |
| 动态缓存 | 912.35 KB / 18 | 垃圾 | 清 |
| 聊天记录 | 114.29 MB / 304 | **用户数据，不可删** | 应保留 |
| 传输文件 | 3.12 GB / 111 | **用户数据，不可删** | 应保留 |
| 图片和视频 | 923.82 MB / 1565 | **用户数据，不可删** | 应保留 |

**事故**：16:21 的清理把上述三类用户数据一并删除（8190 条 / 8187 成功 / 4.59 GB）。原因与恢复见第五节。

## 五、误删事故披露与恢复建议（必读）

16:21:38 的社交清理（日志 `cleanup_20261124_162138.json`）实际删除了**用户数据**，而非仅缓存：

| 路径 | 内容 | 量 |
|---|---|---|
| `E:\微信聊天文件\xwechat_files\wxid_hv1i7l8cyl6p22_5f9b\msg\file` | 2026-10 接收的 xlsx/apk 等文件 | 97 个 / 3188.53 MB |
| 同上 `\msg\video` | 聊天视频 | 67 个 / 467.92 MB |
| 同上 `\msg\attach` | 聊天附件 | 1512 个 / 460.44 MB |
| 同上 `\business\favorite` | 微信收藏 | 34 个 / 4.18 MB |
| 同上 `\business\emoticon` | 自定义表情 | 639 个 / 72.02 MB |
| 同上 `\cache` | 缓存 | 3202 个 / ≈285 MB |
| `E:\QQ聊天文件\Tencent Files\nt_qq\global\nt_data` | 表情/皮肤/ocr 模型等 | 1763 个 / 178.37 MB |
| `D:\_整理\01-软件\04-网络与下载\tsetup\Telegram Desktop\tdata\user_data\cache` | Telegram 缓存 | 748 个 / 20.40 MB |

- **删除为永久删除**：回收站枚举 = 0，LightC 不走回收站。
- 恢复可能性：微信图片/视频/收藏若服务器仍保留，可在微信里重新拉取；`msg\file` 的旧文件（2026-10）大概率已过期、**不可恢复**。QQ nt_data 多为可再下载资源。Telegram cache 可再生。
- **用户 17:29 决策：这些微信旧文件"目前来说不重要"→ 不做恢复动作**，事故按已披露结案。
- 根因：LightC 社交模块**默认全选 8190**（含用户数据三类）；我的脚本在"取消勾选用户数据"一步因勾选状态跨导航保留 + 行复选框定位差异而未生效，最终按默认全选执行。这是我的执行失误，不是 LightC 扫描错误。
- 教训已回写手册（见第七节）。

## 六、保留项与理由（不清的部分）

- **大文件榜**：ram.img（虚拟机内存镜像）、系统还原点（回滚层）、WSL system.vhd（在用子系统）、Windows Installer 6571ea.msi（卸载/修复需要）、Clipchamp IndexedDB（工程数据）→ 非垃圾。
- **旧驱动 10 高置信**：首轮因强制同体积备份（5.94 GB）净释放 0 而保留；**用户 17:29 明确"不需要回滚、帮我删"后已执行清理并删除备份**（见第十节），不再属保留项。
- **系统瘦身**：LightC 自身分析 `cleanup_recommended=false` → 不动 WinSxS。
- **外壳图标 4 入口**（爱奇艺/腾讯视频/百度网盘/百度网盘同步空间）：对应在装应用，删除会破坏其"此电脑"挂载 → 保留。
- **AI 模型空间 823.58 MB**：模型权重属有用资产 → 保留。
- **hiberfil.sys / pagefile.sys**：本机 pagefile 实为 `H:\pagefile.sys` 10 GiB，属禁区只报不动。

## 七、备份与回滚路径

- 右键菜单 6 项自动备份：`C:\Users\Admin\AppData\Local\LightC\data\reg_backups\*_20261124_164152.reg`（QuarkCloudDrive 的 imSendSelf/upload/backup ×HKCU all 与 Directory + Search Everything Directory_Background）。双击 .reg 可还原。
- 外壳图标夸克入口：LightC 自动备份（同模块"备份"按钮可恢复）。
- 社交误删：**无本地备份**（永久删除），只能靠微信服务器重拉；用户已确认不重要，不恢复。
- 旧驱动备份：`C:\Users\Admin\AppData\Local\LightC\data\driver_backups`（644 文件 / 5.94 GB）**已按用户 17:29 授权永久删除**（18:15，`Test-Path`=False，C 盘 +5.94 GB）→ 旧驱动清理**不再具备回滚能力**，为用户知情选择。
- 清理日志（审计依据）：`C:\Users\Admin\AppData\Local\LightC\data\logs\cleanup_20261124_150226.json`、`…150321.json`、`…161426.json`、`…161914.json`、`…162138.json`。
- 审计汇总：`02_证据日志\cleanup_150226_审计汇总.txt`、`cleanup_161426_审计汇总.txt`、`cleanup_latest_审计汇总.txt`、`cleanup_social2_审计汇总.txt`。

## 八、工具与证据清单（本任务归档目录）

`G:\AIrenwu\01_任务归档\2026-11-24_LightC全功能扫描与垃圾判定\`

- `03_工具脚本\uia_dump.ps1`：整树 TSV dump。
- `03_工具脚本\uia_run.ps1`：导航+扫描+等完成+dump（13 模块批量）。
- `03_工具脚本\uia_clean.ps1`：选择+清理+确认+等完成；支持 -SelectAll/-SelectAllLoaded/-ToggleOn/-ToggleOff/-SetOn/-SetOff/-RowClick/-CheckOn/-ExpectMin 守卫/-NoClean。
- `03_工具脚本\shellicon_quark.ps1`：仅删夸克外壳入口。
- `03_工具脚本\audit_cleanup_log2.py`：清理日志按顶层目录审计。
- `03_工具脚本\parse_uia.py` / `evidence_collect.py` / `judge_helper.py`：残留行解析 / 文件级证据 / 判定视图。
- `03_工具脚本\uia_*.tsv`、`uia_clean_*.tsv`、`uia_*status*.json`：各模块扫描与清理的控件树证据。
- `02_证据日志\evidence_residual.json`、`evidence_residual_判定视图.txt`：残留 44 项实测证据。

## 九、复验

- 25 空壳目录：`Test-Path` 复验 = False（已删）。
- 夸克外壳注册表键 `HKCU\…\MyComputer\NameSpace\{82CA84EF-374C-5058-BA56-BB3DDCA980C4}` = 不存在（已删）。
- 右键菜单：已选 0 项（6 无效项已清）。
- AI 工具：剩余 Codex 83.27 MB + dsh 20.82 MB（刻意保留）。
- 旧驱动：`pnputil /enum-drivers` 复验 oem8/oem39/oem33/oem18/oem82/oem102/oem67/oem100/oem81/oem107.inf **全部不存在**（10 包已删）。
- 驱动备份目录：`Test-Path` = False（644 文件 / 5.94 GB 已删）。
- C 盘剩余：175.72 GB（18:15 实测；本任务清理前 137.25 GB）。

## 十、17:29 用户追加决策与执行

用户原话（m00728）：微信 2026-10 接收文件"目前来说，这东西不重要"；旧驱动备份"你帮我删了这东西，我也不需要了"。

执行记录：
1. 核实当时**并不存在**驱动备份（首轮已取消弹窗）→ 要真正省空间须先让 LightC 执行"备份并删除"，再删备份。
2. 17:40 链脚本 `launch_and_driver.ps1`：扫描旧驱动 → 勾选 10 高置信 → `清理 10` → 确认`备份并删除`。期间修复两处 UIA 坑：虚拟列表 offscreen 复选框 Toggle 不生效（加 `ScrollItemPattern.ScrollIntoView`）；ToggleState 读数不可信（改以**工具栏计数增量为真值**，没涨就再切一次）。守卫 `-ExpectMin 10` 曾在并发双实例/计数不足时正确 ABORT 三次，未误清。
3. 18:13 备份落盘 `data\driver_backups`（644 文件 / 5.94 GB），10 个 oem*.inf 从 DriverStore 消失。
4. 18:15 按授权 `Remove-Item -Recurse -Force` 删除备份目录，复验不存在；C 盘 169.78→175.72 GB（+5.94）。整轮旧驱动操作 C 盘净 +4.61 GB（171.11→175.72）。
5. 微信旧文件不恢复，事故结案。
