# qoder 记忆库归档（2026-12-09）

来源：`D:\DevCache\.qoder\memory` + `D:\DevCache\.qoder-cn\memory`（qoder 软件已卸载，仅剩这两处数据）
合并规则：同名文件取体积更大的一份，两套独有的文件都保留。

共 127 篇。

| 文件 | 说明 |
| --- | --- |
| 第三方 API key 处理规则（Jules 保险库已于 2026-11-25 删除）.md | 处理用户持有的第三方 API key;判断本机是否还有密钥保险库;清理凭据明文残留 |
| feedback-agent-brief-trigger-words.md | 在 Qoder 本机，给子代理的 brief |
| feedback-api-key-handling.md | 用户明确要求：处理 Google API key 时不得触发泄露检测（org policy 默认 DISABLE_KEY… |
| feedback-autonomous-execution.md | User grants standing autonomy on the CodeWeave/OBsidian proj… |
| feedback-autostart-keep-clean-useless-only.md | 用户要保留全部开机自启（默认一直开着），清理时只动「多余没用的进程」，不要提议禁自启或改服务启动类型。 |
| feedback-backup-and-write-authorization.md | For irreversible/out-of-project work — back up outside the p… |
| feedback-bulk-regex-source-rewrites.md | 脚本批量改写源码的硬规则：先整目录备份、替换必须断言且全成才写盘、循环正则会因 \s 吃掉自己插入的换行而死循环、拆粘连… |
| feedback-c-drive-hibernate-pagefile-off-limits.md | C 盘清理时休眠文件与虚拟内存属于「不动项」——可以报出大小,但不要关休眠或改 pagefile,除非用户主动要求。 |
| feedback-capability-boundaries.md | 用户会明确要求「哪些工作你能胜任、哪些不能」——要给出可交付产物清单 + 硬边界及原因，高风险架构不自我签字，验收类工作… |
| feedback-check-remotes-before-missing.md | 任务声称的规范/工程文件在本地不存在时，先 fetch 所有远端并比对各 remote 的 main |
| feedback-clean-room-git-archive.md | 验证“干净环境可复现”时用 git archive HEAD 导出到临时目录再装依赖跑门禁，不复制工作树；manifes… |
| feedback-commit-to-verdict.md | 用户问「你认为需要几个/哪个好」时要的是数字或结论，不是条件分支；结尾抛反问会被无视并原样重问一遍 |
| feedback-control-test-needs-restart.md | 做「打了补丁 vs 没打补丁」这类 A/B |
| feedback-delivery-shortcut-and-location.md | 每次交付软件/项目部署，必须同时给出桌面快捷方式和明确的落点说明；小东西进 G:\AIrenwu 工作区，大文件与软件本… |
| feedback-destructive-file-ops.md | Rules for scripted delete/move of user folders on this box —… |
| feedback-force-push-with-precheck.md | 用户明示「本地为最终版本、可以强推」时不要再次反问，但强推前必须先体检本地与远端差异：干净就直接推，发现较大差异或明显错… |
| feedback-ghostwriting-no-falsifiable-claims.md | 代填他人材料（评优表/申报表/事迹）时只写不可核查的态度类表述，禁止编造具体项目、竞赛、活动名称。 |
| feedback-install-to-d-drive.md | 本机所有软件统一装到「软件盘 D:」，禁止装进 C:；下载的安装包/备份也不要留在 C:，动手前先确认目标盘。 |
| feedback-load-test-pool-ceiling.md | 压测并发要压过连接池上限；Prisma 默认池在 50 并发下会 500/长尾，URL 加 connection_lim… |
| feedback-local-ai-manual-protocol.md | 每次任务前后必须读写 E:\本地AI使用手册；结构只可加文件夹、不可大改，大改必须先报备。 |
| feedback-manual-vs-project-artifact-split.md | 手册回写时要把「通用工程经验」和「具体项目的痕迹」写成可分离的两层——用户废弃项目时会保留前者、抹掉后者。 |
| feedback-minimal-scope-changes.md | 用户给出清单式要求时（"只需要…其他的一切东西都不要动"）严格按条做，多加的东西必须自己标出来并给回退选项，不能混在"已… |
| feedback-never-git-add-dirs-in-codeweave.md | In E:\CodeWeave\workspace the user keeps dozens of uncommitt… |
| feedback-no-backup-for-junk-deletes.md | For deletions of dead/junk files the user wants them gone ou… |
| feedback-no-c-drive-scratch.md | 一切数据（含采集中间产物、下载包、临时脚本）只能落工作区或用户指定位置，禁止用 C:\...\Temp 当暂存区 |
| feedback-no-resident-process.md | 桌面/工具类交付默认不留常驻进程、不装开机自启；要常驻或自启必须先问，用户宁可自己手动点快捷方式 |
| feedback-no-unverified-cause-claims.md | 不要把没验证过的因果说法当结论讲给用户——他手里常有我没有的证据（2026-09-21 Gemini 语言排障） |
| feedback-plain-language-first.md | When the user says 我不懂你现在说的东西, stop explaining internals — r… |
| feedback-private-folder-and-no-delete.md | 「绅士」书签目录永不打开/枚举（只整棵原样搬运并验零泄漏）；判死的条目也只隔离不删除；每条结论必须标证据来源；用户授权全… |
| feedback-probing-side-effects-on-user-data.md | 我的探测/取证动作本身会造出真实损害（POST {} 写进用户库、uninstaller |
| feedback-recheck-wall-clock-before-status.md | 报「现状」前先跑 date、对比 HEAD、并重新核对远端 refs/分支；会话续接后上一轮现状结论默认作废。 |
| feedback-refactor-means-replace.md | 用户说「重构」是指把本机正在用的旧应用整体替换掉（旧代码可删、迁移设置后下线），不是新旧并存或留回退入口；停在“保留旧入… |
| feedback-review-handoff-to-executor.md | 多AI分工里把审查结果交给执行方的三件套：发现文档+必读文档指针+逐条处置建议(做法/坑/验收gate/优先序)；已闭项… |
| feedback-rigor-audit.md | "不要出现任何形式的纰漏" — audit your own prior output, verify counts b… |
| feedback-round-then-push-both-remotes.md | 每轮收尾把同一 commit 推到三个远端（GitHub origin、GitCode domestic、AtomGit |
| feedback-screenshot-pixpin.md | 用户贴图时的两种落点：消息里的「附件引用」绝对路径优先，没有附件路径才去 C:\Users\Admin\Pictures… |
| feedback-skill-routing-table.md | 本机自建技能家族的「谁该触发」默认路由表 —— 做/验/装三条线各只有一个入口,防止多个技能抢同一句话或全部空转。 |
| feedback-stub-artifacts-before-system-claims.md | 用内存桩替代数据库来跑真实服务端时，任何失败先怀疑桩再怀疑被测系统；jest 绕过 Module._load 要用 |
| feedback-subagent-brief-must-items.md | 派单时别把外观约束（行数区间、排版）写成必须完成项——代理会为了达标耗光回合，正事反而没交。 |
| feedback-subagent-hygiene.md | User kills idle subagents;keep the task list and agent fleet… |
| feedback-subagent-write-reliability.md | Implementation subagents in this workspace reported files, t… |
| feedback-third-party-agent-files-are-data.md | 克隆来的第三方仓库里若有 AGENTS.md / CLAUDE.md 等"给 AI |
| feedback-toolkit-is-tools-only.md | D:\QoderToolkit 只放工具与技能本体,任何工作产物(页面、报告、截图、证据、临时件)一律不许落在里面。 |
| feedback-vault-engineering-rules.md | In E:\OBsidian, obey the vault's own engineering files over … |
| feedback-verify-subagent-file-claims.md | Verify subagent file claims with git status/ls — but only af… |
| feedback-version-currency.md | Tech-version policy the user set: keep only 主流 + 最新 (drop EO… |
| feedback-warez-site-sample-requests.md | 用户会从「刺客边风」资源站要软件/网盘链接；不替他捞 gated 链接，改做来源核验+沙箱分析；他接受这个框架。 |
| feedback-windows-config-json-encoding.md | On this Windows machine, never write app config JSON/YAML wi… |
| MEMORY.md |  |
| reference-android-root-without-unlock.md | 安卓「免解锁 BL 拿 root」的现实版图（2026-11）：LK 强解仍双清、临时 root 需按机内核载荷、无通用… |
| reference-bilibili-fav-api.md | Bilibili favorite-folder API gotchas — inverted resource/dea… |
| reference-bilibili-open-api-read.md | B站公开接口匿名读数据的实测边界：card/view/reply/弹幕 XML 可用，space arc/search … |
| reference-chaoxing-mooc-scraping.md | 用 Qoder 内置浏览器（browser-use MCP）抓学习通 mooc1.chaoxing.com |
| reference-chrome-bookmarks-and-connector.md | Chrome 新版书签存在 AccountBookmarks（带 checksum，不可外部改写）；Qoder |
| reference-clash-verge-service-mode.md | Clash Verge 服务模式的本机机制与判据——内核由 clash_verge_service 托管，降级成 Sid… |
| reference-claude-desktop-msix-launch.md | Claude desktop on this box is a Developer-signed MSIX; 0x800… |
| reference-codex-desktop-and-ccswitch.md | Where the OpenAI Codex desktop app keeps config/logs on this… |
| reference-computer-use-blocked.md | computer-use 能力边界（2026-10-09 更新）：终端与 Electron 桌面窗口可驱动（截图有效），… |
| reference-curl-utf8-json-windows.md | Windows Git Bash 下 curl -d 传中文 JSON 会被按本地代码页转码导致服务端 400；用 AS… |
| reference-deskbox-zero-fill.md | 整文件被 0x00 覆写（尺寸保留、mtime 不可信）已发生三次：2026-10-03 E:\DeskBox，2026… |
| reference-docx-layout-verification.md | docx 排版/分页必须用本机 Word COM 无头渲染出 PDF 实测，不能靠字体度量推算；含仿宋行高、atLeas… |
| reference-dsh-desktop-internals.md | DeepSeek Harness 桌面端本机机制：崩溃日志落点、模型卡图片能力字段 input、预设要逐行声明、bund… |
| reference-gemini-cli-multi-profile.md | Gemini CLI 个人档已被 Google 停发（改用 Antigravity CLI `agy`）；本机 agy |
| reference-gemini-desktop-internals.md | Gemini 桌面版(Windows/Electron)主界面语言 —— 账号语言改了无效，必须给 asar 里 |
| reference-git-credential-manager-windows.md | 本机 git 凭据判据（cmdkey 目标名要带 https://、GCM 无 list、fill 探测会弹窗回显明文、… |
| reference-git-nonascii-path-quoting.md | git 文本模式输出会把非 ASCII 路径转成八进制转义串，导致「本地 vs 远端」文件集比对得出全不匹配的假结论；正… |
| reference-git-push-needs-local-proxy.md | 本机 git push 到 GitHub 直连会被连接重置，要走本机代理；端口会漂（7897→2026-11-15 实测 |
| reference-github-mirror-from-this-box.md | 本机批量取 GitHub 公开仓库的可用通路：codeload 直连可用、7897 代理与 github.com 网页域… |
| reference-harmony-hvigor-cli.md | 本机用 hvigor 命令行编译/取证鸿蒙 ArkTS 工程的方法，以及「编译过了」能证到哪一层（预览器缓存、增量幽灵产… |
| reference-headless-browser-debris.md | How to spot and clean leftover headless Chrome/Edge instance… |
| reference-inapp-browser-verification.md | How to get real-browser UI evidence in this environment — hi… |
| reference-jules-coding-agent.md | Google Jules 云端编码 agent 的实测机制（Pro 配额硬数字、只能对 GitHub 仓库干活、换 to… |
| reference-large-file-download-on-this-box.md | 本机大文件下载必须用 curl 子进程而不是 Python urllib（TLS 被重置），以及测速/进度测量的会给出假… |
| reference-local-ai-manual.md | 用户在 E:\本地AI使用手册 建的本地 AI 工程知识库（Obsidian 规则手册）的位置、入口、分类结构与记录规范… |
| reference-local-dns-and-link-verdicts.md | 本机 WLAN 路由器 DNS 会把 chatgpt.com/reuters.com 解析到 Facebook 网段；判… |
| reference-node-load-measurement.md | 本机 Node 24 做开放负载/CPU 采样的两个实测坑——process.cpuUsage 百分比会算出几万%，DB… |
| reference-obsidian-wiki-link-table-pipe.md | Obsidian 表格里 wiki 链接的别名竖线必须写成 \/ ，否则表格列数错乱；校验脚本数竖线要用 chr(92)… |
| reference-office-c2r-cleanup.md | This PC's Office Click-to-Run layout — which folders are liv… |
| reference-owasp-zap-local.md | 本机 OWASP ZAP 2.17.0 Core 的位置与实测边界——CLI 可启动，但 quick |
| reference-power-scheme-registry-clutter.md | This box accumulates duplicate Windows power plans in the re… |
| reference-powershell-through-bash-and-recyclebin.md | Gotchas running PowerShell from this Git-Bash shell ($_ gets |
| reference-ppt-master-workflow.md | D:\QoderToolkit\ppt-master 在本机出可编辑 PPTX 的实测边界：init 默认落 |
| reference-pywebview-host-traps.md | pywebview 6.2.1 + WebView2 宿主硬坑：http_server 在 start、js_api |
| reference-qemu-cloud-init-windows.md | 在本机用 QEMU + Ubuntu cloud image 跑 Docker/K3s 的可用配方与坑（无 WSL/不提… |
| reference-qoder-agent-team-squad.md | Qoder Desktop 实验性功能 Agent Team（内部代号 squad）的实测边界：1 负责人+1~4 |
| reference-qoder-app-internals.md | Where the Qoder desktop app keeps its own runtime state on t… |
| reference-qoder-artifact-locations.md | Where this Agent writes its own scripts/artifacts on this Wi… |
| reference-qoder-bash-spawn-token-limits.md | 本会话 Bash 工具派生的进程令牌受限——GUI 报「No usable temporary |
| reference-qoder-session-deadlock.md | 诊断「某个 Qoder 对话卡住、发消息没反应」：EXECUTION_TURN_ALREADY_ACTIVE |
| reference-qoder-taskstop-orphan-process.md | TaskStop on a background Bash task kills only the npm/cmd |
| reference-qoder-toolkit.md | 做PPT和做网页样式/交互默认自动走 D:\QoderToolkit(ppt-master + web-taste + |
| reference-qt-qml-build-traps.md | 安装/构建/部署/验收 Qt 6 Quick 应用的实测硬坑：中文路径废 qmlimportscanner、juncti… |
| reference-qt-qml-licensing-traps.md | 把 C++ 桌面应用迁到 Qt 6 + Qt Quick/QML 时的许可与性能陷阱：QScintilla 是 |
| reference-read-chat-session-limits.md | mcp__builtin__read_chat_session returns a small bounded snap… |
| reference-registry-surgery-windows-bash.md | 在本机从 Git Bash + Python 做注册表体检与删除的正确姿势：裸 exe 名要走 App |
| reference-relay-radar-limits.md | relay-radar(AetherCore-Dev) 未发布到 npm，只能克隆后跑 |
| reference-skill-placement-convention.md | Where newly authored Skills must live on this machine — |
| reference-skillstore-cli-windows.md | Installing skillstore.io packs on this box needs two workaro… |
| reference-sqlite-wal-checkpoint-on-close.md | Opening a WAL-mode SQLite file read-write — even just to COU… |
| reference-tech-jd-and-trend-sources.md | 判断「技术是否主流/岗位是否达标」时的可用检索源与其口径限制：官方调查可用，公司招聘官网 SPA 检索不到，WebFet… |
| reference-uipi-blocks-elevated-target-testing.md | 目标是提权进程时，中等完整性的测试脚本会被 UIPI 静默挡掉——SendInput 返回成功但事件丢弃、PostMes… |
| reference-unattended-elevated-scripts.md | 本机无人值守提权 PowerShell 的四个静默失败族（Stop-Service |
| reference-webgl-page-verification.md | How to actually verify a WebGL/Three.js page on this box — t… |
| reference-windows-archive-tools.md | 本机解压/打包能力边界：只有 WinRAR 7.22（D:\RAR），无 7-Zip；git-bash 是 GNU ta… |
| reference-windows-autostart-process-audit.md | 本机审计「自启项/后台进程」的方法与坑：带空格路径的解析陷阱、判"多余"的客观标准、哪些服务承载应用内核绝不能动。 |
| reference-windows-batch-entry-encoding.md | Windows .cmd/.bat 的十四个坑：UTF-8 正文会劈行(中文可用但必须 GBK+CRLF)、LF-onl… |
| reference-windows-desktop-distribution.md | Windows 桌面应用分发：代码签名各选项的真实条件与 2024+ 变化、MSIX |
| reference-windows-dir-locked-by-process-cwd.md | Windows 上目录改名/删除报 Permission denied |
| reference-windows-display-topology-probe.md | 只读判断本机能否造第二块屏：EnumDisplayDevices/EnumDisplaySettings 的判据、幻影输… |
| reference-windows-findwindow-tabproxy.md | FindWindow/窗口标题判断程序是否在跑会在 Win11 假阳性——命中的是 explorer 的 |
| reference-windows-ghost-drive-letter.md | Windows 多出来的盘符多半是 subst/DefineDosDevice 映射（同一卷所以卷名容量都相同）；判据是… |
| reference-windows-ie-and-shell-traps.md | IE11 capability fully removed on this box (state NotPresent … |
| reference-windows-longpath-scan.md | Windows 上不带 \\?\ 前缀的 os.walk/open 会「看不见」>260 字符的条目，据此得出的「超限 … |
| reference-windows-network-path-diagnosis.md | 判「谁在接管流量 / 是不是被限速 / 为什么时好时坏」的分层取证法：WARP 分片路由躲过 0.0.0.0/0、网关 … |
| reference-windows-permission-denied-as-missing.md | 本机非提权 shell 读 C:\ProgramData 等目录时，"访问被拒"会伪装成"文件不存在"；任何"不存在"结… |
| reference-windows-process-env-inheritance.md | 改了 HKCU/HKLM 环境变量却不生效时，真凶通常是长寿命启动器进程的旧环境块 —— 附读他人进程环境块的纯 cty… |
| reference-windows-python-encoding.md | 本机 Windows 的 Python/Java/curl 控制台编码与路径坑：python3 是 rc=49 坏存根、… |
| reference-windows-toast-notification-layers.md | 本机「通知/提示音不弹」的三层开关优先级与唯一判据(ETW Id=3150 PolicyReason)；组策略 |
| reference-windows-tray-icon-registration.md | Windows 托盘图标注册与取证判据：szTip WCHAR[128]、NIM_ADD=1≠可见、GetRect 要 … |
| reference-windows-window-capture-pixelcheck.md | 在本机证明一个 Windows 桌面窗口「真的渲染出来了」的取图与判读方法：PrintWindow 在 user32、W… |
| reference-workbuddy-data-layout.md | WorkBuddy 国内版数据在 ~/.workbuddy（userData 要从进程 --user-data-dir |
| reference-xiaomi-miui-root-automation.md | 小米/MIUI 解锁与 adb 驱动手机 UI 的实测判据：miflash_unlock 必须管理员才认设备、MIUI … |
| reference-youpei-zhengshu-check.md | 25级移应二班评优材料核查的口径与未决项：评分表只读、四类小节标注写法、志愿时长 1 小时=0.1 分、图片哈希判同一活… |
| reference-zen-browser-data.md | Where Zen browser stores workspaces / pinned tab groups |
| reference-zongce-weiji-table.md | 综合素质测评违纪情况表的取数来源与老师定的记分规则（晚归/迟到/旷课/寝室卫生），每学期复用的填表口径。 |
| user-dictation-homophones.md | 用户输入常是语音/手打的近音错字与简称（带复合=待复核、云度=云渡、"开头的那个文件夹"=E:\DeskBox），先查数… |
| user-role.md | User is a solo competition learner (全栈竞赛 个人赛, 6—10h/day) who… |

原目录已在归档后删除。
