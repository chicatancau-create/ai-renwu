# 规则-抖音聊天PC群采集GUI事实与启动链

- 状态：verified
- 日期：2026-11-26
- 分类：03-通用/03-调试与验证
- 关联项目：`G:\AIrenwu\02_项目代码\douyin-group-collector`（路线A 群消息采集管道）

## 触发条件

在 Windows 本机用官方「抖音聊天」PC 版（imdesktop.douyin.com，v1.1.35）做群消息自动化采集/检索时。

## 实际现象与根因（逐条已验证）

1. **静默安装后启动闪退**：`DouyinChat-x64-*.exe /S /D=...` 装完后 `douyinim.exe`/`douyinim_launcher.exe` 数秒 exit 0 无窗口；加 `--enable-logging=stderr --v=1` 得 exit 0x80000003，stderr 仅 `launcher_constants.cc:92] rc string len is 0, id is:202/204` 与 `parse array:[]`。根因：/S 漏首跑步骤。修复：GUI 向导重装一次即好。
2. **正确启动链**：先起 `D:\DouyinChat\抖音聊天\抖音聊天_guard.exe`，再跑 `D:\DouyinChat\抖音聊天\1.1.35\douyinim.exe --start_type=installer`（官方命令取自 `C:\Users\Admin\AppData\Roaming\抖音聊天\launch_info\launch_log.json`）。缺 guard 单跑必死；guard+launcher 组合也死。
3. **CEF 无 UIA 树**：主窗口类 `Chrome_WidgetWin_1`，UIA FindAll Descendants=0；`SPI_SETSCREENREADER` 开/关、`--force-renderer-accessibility` 均无效（后者直接启动死）。QQ NT 的 UIA 取文本经验**不可迁移**到抖音聊天。
4. **搜索框不索引群名**：搜「屏山研发」=「未搜索到相关内容」。开群唯一可靠路径：左栏通讯录图标→「群聊」头（展开/折叠 toggle，状态保持）→群行→主区群名片→中央绿色「聊天」按钮→会话。
5. **后台能力边界**：PrintWindow(PW_RENDERFULLCONTENT) 后台抓图**曾经** supported（被遮挡亦可）；PostMessage WM_MOUSEWHEEL 在他窗前台时 unsupported（windowless CEF 无渲染子窗），滚轮翻页仅 USER_IDLE 抢前台时生效。
8. **PrintWindow 永久全黑态（2026-11-26 19:0x 实测）**：抖音聊天主窗 PrintWindow 可突然全黑且不可恢复（聚焦、最小化恢复、SetWindowPos 移窗均无效；同机 Chrome 对照抓图正常 → 进程/窗口特有，非系统级）；屏幕区域直抓(ImageGrab bbox)始终有内容。窗口 exstyle 无 WS_EX_NOREDIRECTIONBITMAP、无子窗、未 cloaked → 根因未明（疑 GPU 进程崩溃后 DirectComposition 旁路）。对策：gui.capture_auto 混合抓图（PW 优先→全黑且空闲=聚焦+屏幕直抓→全黑且他窗前台=放弃本回合 skipped_black，不抢前台）；sweep 空闲首轮探测全黑则 taskkill douyinim 走启动链重建窗口重置（重启不掉登录）。**教训：后台抓图能力必须每轮自检全黑，不能一次验证终身supported。**
6. **powershell.exe -Command 尾参陷阱**：`powershell -Command "Set-Clipboard -Value $args[0]" 文本` 会把尾参**拼进命令串**（$args 为空），SendKeys 同理报 ParserError。修复：值内嵌为单引号字面量（`'`  doubling 转义）。
7. **消息时刻两档**：稀疏消息右侧显示精确时刻或「N分钟前/HH:MM」；密集连发不显示 → 入库 ts_precision=exact|day，不得把 day 推定写成精确时间。
9. **启动链全死态与唯一验证修复（2026-11-26 19:1x 实测）**：客户端崩溃后 guard 可能不再自愈（裸起数秒自退），此时第 2 条启动链、launcher、`--disable-gpu` 全部 exit 0x80000003（同第 1 条 stderr）。排除项：代理/内存提交59%/Defender/事件日志/服务提权均非根因。**唯一两次验证的修复=GUI 覆盖重装**（安装器日志 `%TEMP%\DouyinChat-x64-<ver>.log` 可取证 step103/backupAppConfig/launch app success）；重装走 backupAppConfig 保留 `Roaming\抖音聊天` 登录态，无需重扫码；重装同时修复第 8 条 PrintWindow 全黑态。教训：launch_log.json 里的"成功记录"可能是 guard 自愈拉起的，别误判手动命令有效。
10. **空闲门控要排除自己注入的输入**：gui.click 走 mouse_event 会重置 GetLastInputInfo；backfill 循环若直接判 idle<5 会在 open_group 点击后立即自杀。修复：记 t_open，`time.time()-t_open>6 and idle<5` 才判用户活跃。滚轮 PostMessage 与 SetForegroundWindow 不重置 idle。
11. **启动链真正决定性因素是「父进程」与 guard 持久模式（2026-11-26 22:04 实测，推翻第 2/9 条的因果）**：客户端再死一次后，按第 2 条 guard+`--start_type=installer` 仍 exit 9 / 0x80000003；把 `app_guard_config.json` 的 `persistent_mode_enabled` 从 false 改回 true 后 guard 才**能常驻**（false 时 guard 秒退 exit 0，这解释了第 9 条"guard 不自愈"）；但 guard 存活仍不足以拉起主程序，**必须用 `explorer.exe D:\DouyinChat\抖音聊天\1.1.35\douyinim.exe` 让资源管理器当父进程**，用 pwsh Popen/Start-Process 逐级派生一律 abort。改完立即 8 进程+主窗 pid 19064 起来、PrintWindow 有内容。教训：别把"某次手动命令成功"归因到命令行参数，先看父进程是谁、以及 guard 配置文件是否被杀软/自己写坏。`1.1.35\lock\<id>` 目录也属运行态，删成 .bak 会让退出码从 0x80000003 变 9，应原样还原。

12. **消息文本可以离线 OCR 自动提取（2026-11-27 实测，推翻"只能肉眼读图"）**：`rapidocr_onnxruntime` 已装本机（pytesseract/easyocr/paddleocr 均无、tesseract 命令无、8080 视觉服务 CLOSED）。关键标定（2203x1340 深色主题）：发送者名**灰**（文字块最亮 10% 像素均值 lum90≈130-145）、正文**白**（lum90≈248-255）、引用昵称≈185、时间/未读数在 x>1200。靠这个亮度差就能把每个气泡切成"谁说的/说了什么"，单图 ~1.4s。噪声过滤必须做：固定 UI 文案（发送消息/搜索/群聊/所有联系人/互相关注的人/翻译自日语显示原文/显示原文/查看更多/聊天）与纯数字串（实测把 QQ 号 `8557302090…` 当成发送者）。注意 `chat_rows` 里要函数内 import numpy/PIL，且容易漏 `import re` 导致 NameError。
13. **群名和群导航两个隐形坑（2026-11-27 实测，曾导致采错群）**：① 实际群名是「**屎山**研发团队01/02」，此前一直误记「屏山」（用户原话也是"屎山"），库里 1000+ 条存量靠 `fix_group_name.py` 连 `watermarks.group_id` 一起改，否则水位线断裂重复采；② **不要用左栏行号(row)定位群**——左栏按最近活跃时间排序会漂，实测团队02 从 row1 漂到第 4 位，`row=1` 点下去开的是「攸县高等生物学研究所」。正确做法：OCR 认群名所在行的 y 坐标再点；通讯录面板的群行**不带时间戳**，所以 `rail_rows()` 只挑带时间标记的行会认不出群名，需单独的 `find_row_by_name()`。进会话后必须用**全名**比对标题（`name[:3] in title` 会把「屎山研发团队01」当团队02 放过）。
14. **去重键与时间精度（2026-11-27 实测，两个都会静默毁数据）**：① 原 `UNIQUE(group_id,sender,ts,content_hash)` 同时含 ts 和全文 hash，day/exact 差异与 OCR 空格抖动都会漏判，实测累积 31 组假重复 → 改用 `norm_hash(group_id,sender,day,content,ts)`（去空白标点转小写；短句 <6 字额外带完整 ts，否则「好」「哈哈哈」会被合并），建 `ux_messages_norm` 唯一索引；② 界面写「昨天23:31」时若只取 HH:MM 当成今天，消息时间会跑到未来并把水位线推到 `T23:41`，之后每轮都以为"已采到今晚"而停止推进 —— 必须识别 前天/昨天/今天/昨日/前日 前缀回退天数并降级为 day。

15. **模糊去重要用相对较短文本的编辑距离，不能用 difflib.ratio()（2026-11-27 实测）**：同一条 300 字英文推文在相邻两页重叠区被 OCR 出 302/300/296 字三个版本（差异只有 `Studio`→`udio`、`.`→空格）。`difflib.SequenceMatcher.ratio()` 是 `2M/(la+lb)`，**共同前缀会把不相关消息推到 0.99**（群里大家都在转同一条新闻，实测确实出现）→ 直接卡阈值会误删真消息。正确判据：`sim = 1 - (max(la,lb)-matched)/min(la,lb)`（相对较短文本的编辑距离），再分两档 —— `sim>=0.93` 判重复；`0.75<=sim<0.93` 额外要求 `lenratio>=0.95`（OCR 噪声版本长度差 <2%，而"带引用块 vs 不带"这类真不同差 10%+）。阈值来自实测分布而非拍脑袋：同群同发送者同日 175 对长消息呈清晰双峰（≥0.96 有 9 对全真重复、≤0.82 仅 5 对全不同）。存量清洗要单独做（并查集分块、每组留 exact 优先/正文更长/id 更小的一条），因为判据升级只影响新插入。
16. **"接缝判定"必须在同一像素空间里算指纹（2026-11-27 修的真 bug）**：采集器抓 2203 宽、回填器抓 1400 宽，而消息区指纹框是写死的像素坐标 `(210,40,1400,830)` → 两边根本不在同一空间（2203 宽的框只覆盖左侧 2/3），**同一屏会算出完全不同的 hash**，于是"滚到此前采过的页面就停"这个判据永远不可能命中，表现为回填必然一路滚到底或误报 `scroll_dead`。修法：算指纹前先把图按比例归一到固定宽度再裁框。教训：任何跨模块共享的指纹/坐标体系，先验证两种输入产出同一 hash，再相信上层逻辑。
17. **OCR 切消息气泡的两条硬标定（2026-11-27 修）**：① 长消息会被切成碎片 —— 每个视觉行都成了一个"消息"（一段话拆成 7 条）。气泡内行距实测 28-32px、不同气泡间距 ≥56px，故「同发送者且 y 差 ≤42」判为续行合并，中文之间不留空格、纯英文数字之间留一个空格；② 气泡里的「某人：被引用的原文」是**灰色**文字，与发送者名同亮度（lum90≈130-145），会造出「某某：我用这个反重」这种假成员 —— 灰色块里命中 `[:：]` 即视为引用行跳过。

18. **发送者名必须归一，但只能用"保守归一"（2026-11-27 实测）**：OCR 把同一成员昵称认成多个变体，实测 115 个"发送者"里近三分之一是同几个人（`卡布^O^奇洛`/`卡布^0^奇洛`/`卡布^0奇洛`、`手川奈華`/`手川奈々華`/`手奈华`/`手奈華`、`国内外 ai 项目交流` 三种空格）。不归一的后果：活跃度统计摊散、按发送者范围做的去重漏判、摘要把一个人写成几个人。**只能做保守归一**：人工确认的变体表 + 折叠空白/去尾部标点/去「群主·管理员」修饰。两个反例（都实际踩了）：① 别用 `unicodedata.normalize('NFKC')` —— 它把 `（）`→`()`、`，`→`,`，会把不相关名字改成同一个，是自己造的错；② 别用拼音/编辑距离模糊匹配 —— 会合并两个真人，比误分更糟。另外 `canonical()` 对疑似噪声名（OCR 把正文当人名）要**原样返回**：一旦顺手去掉句号，重算的 norm_hash 与库里旧值对不上，幂等重放会冒出假新增（实测冒出 2 条）。
19. **水位线写入的两条纪律（2026-11-27 修，两次踩坑后定）**：① `last_hash` 是 NOT NULL，历史回填不传 hash 就抛 `sqlite3.IntegrityError: NOT NULL constraint failed: watermarks.last_hash`，而且**是在数据已入库之后才炸**，整轮日志看着像全失败、实际数据已经进去了 —— 传 None 时必须沿用库里已有值，绝不写 NULL；② **水位线只前进不后退**，历史回填会把很久以前的 ts 交进来，不判方向的话一次回填就能把水位线拉回过去，后续采样重复扫一大片旧区。

## 修复/实现要点

- 导航像素校验闭环（2203x1340 客户区）：折叠判定 px(129,258) max<50；群行 y=258+84*row；「聊天」按钮绿 px(1334,818) g>120 且 g>r+40,g>b+40；会话已开=右下发送按钮 px(2163,1295) r>90 且 r>g+30,r>b+20（实测 r≈116，阈值 120 会误判）。
- 只追加 messages 表 + UNIQUE(group_id,sender,ts,content_hash) 去重；ts_precision 作为 INSERT 列而非事后 UPDATE（保住只追加红线）。
- 空闲门控：GetLastInputInfo <5s 只抓 opportunistic 底视图，不抢前台。

## 验证命令/操作

- `python -X utf8 collector\sweep.py` → manifest `opened:true` 双群、pages/bottom 有消息内容（2026-11-26 18:48 实测）。
- `python -X utf8 collector\stats.py` → 群01 37 条 / 群02 38 条（含 exact 9）。
- 启动链验证：kill 全部 douyinim 后按第 2 条顺序起，8 进程+主窗出现（仅 guard 健康时成立，见第 9 条）。
- 覆盖重装验证：19:22 重装后 8 进程+主窗 hwnd 新建+PrintWindow 有内容+会话列表登录态保留（main_1924.png）。
- 诚实门控验证：`backfill.py 0 g1 150 6` 滚 47 页后用户回来 → manifest reason=user_active、top_reached=false（不假报到顶）。
- OCR 提取验证（第 12 条，2026-11-27）：`python -X utf8 collector\extract.py --glob "sweep_1127_1306_*"` → 群01 309 行（exact 18）；`roundtrip.py --no-sweep --dry-run` → `parsed=398 ai=69 exact=51 day=347`。
- 去重幂等验证（第 14 条）：同一批 rows 重跑 → `new 0`、`norm_hash is null` 计数 0。
- 群导航验证（第 13 条）：`ocr.group_ok('屎山研发团队01(500)','屎山研发团队02')` 必须 False；sweep 双群 `opened:true` 且两份 bottom 截图内容不同。
- 启动链验证（第 11 条，2026-11-26 22:04）：`persistent_mode_enabled=true` + `explorer.exe ...\douyinim.exe` → 8 个 douyinim 进程 + 主窗 `Chrome_WidgetWin_1 [抖音聊天]` + PrintWindow 抓图非全黑。

- 指纹空间一致性验证（第 16 条，2026-11-27）：同一屏分别以 2203 宽与 1400 宽存盘，`sweep.crop_fp()` 必须返回同一值（实测均为 `892f882a374cfbe1`）。
- 模糊去重验证（第 15 条，2026-11-27）：8 条用例全过（鸡骑猫三版两两=True、银龙带引用/不带=False、卡布图片/卡片=False、系统两条加入=False、紫云长文重复=True）；`dedupe_fuzzy.py --dry-run` 应只剩已知遗留项。

- 发送者归一验证（第 18 条，2026-11-27）：`senders_norm.py` 报告 27 个变体/92 行 → `--apply` 后变体计数归 0；随后按群分组把整库 rows 重放一遍，`new` 必须为 0（实测两群均 0）。
- 水位线验证（第 19 条）：`set_watermark` 三场景单测 —— 首次写入 True、传 None hash 且时间更晚 True（hash 沿用旧值）、传更早 epoch False（水位线不动）。

## 适用范围

抖音聊天 PC v1.1.35（2026-11 版）；版本升级后坐标/启动链需复测。模拟器/协议逆向路线因封号风险被用户硬约束否决，不适用本条。

### 20. 接缝判据：精确哈希必然失效，要用内容级判定（verified 2026-11-27）

**症状**：回填（backfill）翻了几十页，`reason` 从来不是 `overlap`，全是 `max_pages` 或 `scroll_dead`。

**根因**：两次采集的滚动步长不同 —— `sweep.py` 每页 `gui.wheel(hwnd, 10, cx, cy)`，
`backfill.py` 每页 `gui.wheel(hwnd, notches=6, cx, cy)`。页边界永远对不齐，
任何「页面像素指纹命中旧指纹就停」的判据都不可能命中。实测 `g1C` 40 页 + 1 底视图，
41 个指纹页页都与此前不同，一次没命中。

**最优解**：改成**内容级**接缝 —— `extract.page_known_ratio(png, group, date_str, captured_epoch)`
返回 `(known, total, ratio)`，一页里的消息若已基本在库里（实测阈值 `total>=4 且 ratio>=0.9`），
就判定已接上历史。与滚动步长无关，实测 g1C 全部 40 页 ratio 均 1.00。

**方向性限制（必须记住）**：内容级接缝只在「从最新往上补水位线缺口」这个方向成立
（起点在已采区）。若要往**更老**的历史推进，必须 `BACKFILL_DEEP=1` 跳过该判据，
否则会在底视图就立刻停住，一条历史都补不到。

**另一条同源教训**：指纹框必须先把图归一到同一宽度再裁（`sweep._fp_norm()` 统一 1400 宽），
否则 2203 宽与 1400 宽的同一屏会算出不同 hash。实测归一后两种宽度均 `892f882a374cfbe1`。

### 21. 左栏可能是通讯录面板，别再盲目点通讯录图标（verified 2026-11-27）

**症状**：`open_group` 返回 False 打出 `open failed`，但截图上群名清清楚楚。

**根因**：左栏有两种形态 —— 会话列表（行**带**时间戳）与通讯录面板（行**不带**时间戳）。
`ocr.rail_rows()` 与 `ocr.find_group_row()` 只认带时间戳的行，在通讯录面板下返回 0/-1；
旧 `open_group` 据此判定「找不到」，于是再点一次通讯录图标 —— 把本来已经展开的面板**关掉**了。

**修法**：在「会话列表定位」之后、点通讯录图标之前，加一步「任意位置按群名定位」
（`ocr.find_row_by_name`，不限时间戳）。找到就直接点该行。实测修复后 `open_group(g1) -> True`。

**验证命令**：
```
python -c "import sys;sys.path.insert(0,r'G:\AIrenwu\02_项目代码\douyin-group-collector\collector');import ocr;print(ocr.find_group_row(PNG,'屎山研发团队01'), ocr.find_row_by_name(PNG,'屎山研发团队01'))"
```
前者 -1、后者 >0 即证明当前是通讯录面板。

### 22. 深挖历史时「时间跑到未来」（verified 2026-11-27）

**症状**：深挖几天前的历史后，库里有几条 `ts_epoch` 比当前时间还晚（实测 3 条：14:55 / 15:17 / 15:38，
而当时是 14:16）；随后采集回合读到水位线 `2026-11-27T15:38` 以为「今天已采到 15:38」，
**之后每轮都停止推进**，新消息全丢。

**根因**：界面上的时刻形如「15:17」，但深挖时那其实是**前几天**的时刻。
解析代码只看 HH:MM、不看是哪天，一律拼成今天 → 时间跑到未来。

**修法（`extract.parse_page`）**：未来时间守卫 —— 拼出的 epoch 若 `> captured_epoch + 120`，
就整天整天回退（最多 8 次）并把精度降为 `day`。消息不可能晚于截图时刻，这是硬约束。
实测 `15:17` + 采集时刻 14:16 → 回退 1 天到 `2026-11-26T15:17`。

**配套**：`fix_future_ts.py` 清理存量；每次改完时间必须把水位线拉回
`select max(ts_epoch) from messages`，否则水位线会卡在假未来值上（`set_watermark` 的"只前进"纪律
会保护它不再回退，但假未来值本身要先手工修掉）。

### 23. OCR 把日文昵称拆成单字假成员（verified 2026-11-27）

**症状**：同一个人的消息挂在「ライト」「卜」「7下」「离下」四个发送者名下，
且内容重叠（「哈基米在顶端正不如另外两家」在 卜 和 ライト 下各存一份）。

**根因**：日文片假名「ライト」笔画碎，OCR 常只认出其中一两个字；
同一个人在不同页被认成不同残片，形成平行记录。

**修法**：在 `senders_norm.VARIANTS` 里登记人工确认的多对一映射（`'卜'/'7下'/'离下' → 'ライト'`）。
判断同一人的依据是**内容重叠**（同一句话在多个名下出现），不是字形相似。
`--apply` 后 ライト 合并为 25 条。

### 24. 卡片里的价格文字被当发送者（verified 2026-11-27）

**症状**：群里出现发送者叫 `US$1.99`、`US$1.99,` 的消息，正文是「这个是啥活动」「有人知道？」。

**根因**：用户贴的是 Google One 订阅页截图，卡片里的价格文字也是灰色（与发送者名同亮度），
被 `chat_rows` 判成了新发送者。实测上下文：骂我伤害反弹 问「这个是啥活动」「有人知道？」。

**修法**：这类名字也走 `VARIANTS`（归到实际发图人），并**从 `SUSPECT` 里移除** ——
`canonical()` 对 SUSPECT 名原样返回，两者会打架（实测加了 VARIANTS 仍不生效）。
**教训**：任何要改名的人，必须同时确认它不在 `SUSPECT` 里。

### 25. 同一条消息因发送者名 OCR 变体入库两次（verified 2026-11-27）

**症状**：一句话在不同成员名下各存一份，人数统计虚高、消息量虚高。

**实测规模**：全库 75 组「同群同日同内容、sender 不同」，其中 14 组是 >=15 字长消息
（如「总算见到有人用gemini做动画了」挂在 Aa / Fable5.2 / ble5.2 三个名下）。

**根因**：`find_similar` 只在 **同 sender** 范围内找相似，sender 一变成另一个写法就绕过去。

**修法**（两件都要做）：
1. `senders_norm.VARIANTS` 登记人工确认变体；判定依据是**同一条长消息同时挂在两个名下**，
   不是字形相似（字形相似会把两个真人并成一个，比误分更糟）。
2. `db.find_similar_cross(con, group_id, ts, content)`：同群同日 **跨 sender** 查**完全相同**
   且 `norm_text` 后 >=15 字的消息。**只查长消息** —— 短句（「真的假的」「哈哈」）本来就
   会被不同的人各说一遍，跨 sender 去重会删真消息。

一次性存量清理：`collector/cleanup_cross_dup.py [--dry-run]`，保留该群内出现次数最多的
发送者，每个删除写进 `cross_dup_report.json` 可回溯。

### 26. `SCHEMA` 与 `INSERT` 列不一致，重建库才炸（verified 2026-11-27）

**症状**：老库里一切正常，`sqlite3.connect(':memory:')` + `executescript(db.SCHEMA)` 建新库
再插入就抛 `sqlite3.OperationalError: table messages has no column named norm_hash`。

**根因**：`norm_hash`、`pin` 两列是**事后 ALTER 加的**，加在了真实库上，却忘了同步到
`db.SCHEMA`。真实库有列所以不报，新建库没有就炸。

**教训**：加列时必须同时改三处 —— `SCHEMA`、`INSERT` 列清单、迁移脚本；
否则测试用内存库跑不起来，或换机重建库时直接崩。`ux_messages_norm` 唯一索引用
`WHERE norm_hash IS NOT NULL` 的部分索引，否则旧行的 NULL/空串会互相冲突。

### 27. 同一产品名的 OCR 抖动会切碎话题（verified 2026-11-27）

**症状**：「芯镜」被 OCR 成「芯镇」「芯镜」，同一个产品名在库里两套写法，检索时漏一半。
实测「芯镜」5 条 / 「芯镇」2 条，全是小黄在讨论同一件事。

**修法**：文本级变体也放进 `senders_norm.VARIANTS`？**不行** —— VARIANTS 只作用在
sender 上。目前是**记录在 `senders.md` 的人工对照表里，检索时两种写法都查**。

**结论**：正文里的产品名抖动是已知局限（OCR 无法保证），统计「某个产品被提几次」时
必须用「所有已知写法 in (...)` 的 OR 查询，不能只查一个写法。

### 28. 无时间提示的行不能用「采集当天」当日期（2026-11-27 实测，verified）

- 现象：库里 873 条消息 `ts` 以 `T12:00:00` 结尾（`ts_precision=day`），日期全被算成「截图当天」。
- 根因：`extract.day_ts()` 对页面**完全没有时间提示**的消息统一填「采集当天 12:00」。实时采集时这没错，
  但**深挖旧区**时截图拍的是几天前的画面 → 整屏日期错，且 `norm_hash` 键含 `ts[:10]`，
  同一条消息在「当时采集」和「后来深挖」两轮被猜成两个日期 → 存两份（实测 110 组跨天重复）。
- 修法：`extract.parse_page(..., carry='YYYY-MM-DD')` —— 加参数把上一页已知日期传进来，
  本页无时间提示时用它兜底，仍标 `day`（不假装精确）。回填是**向上滚**（越滚越老），
  故取本页**最上面一行**的日期当下一页的 carry。调用点三处已全改：`roundtrip.py`、`backfill_ocr.py`、
  `rebuild_ocr.py`（批次内 carry 传递）。
- 清理存量：`collector/cleanup_placeholder_day.py` —— 同群同发送者同正文、日期不同且**恰好一侧是
  `12:00:00` 占位**时，删占位那份（日期是猜的）。实测删 84 条；剩 4 组两侧都不是占位，**保留不动**（无法从数据判断谁对）。

### 29. 水位线只能用 exact 精度推动（2026-11-27 实测，verified）

- 现象：群02 水位线卡在 `2026-11-27T12:00:00` 不动，之后真实采集的上午消息被当成旧消息。
- 根因：深挖旧区整屏无时间提示时，所有行都是 day 精度 + `12:00` 占位（猜的日期），
  `roundtrip.py` 用 `max(ts_epoch)` 推水位线，就被这条猜出来的时间推到了 12:00。
- 修法：推水位线时**只取 `ts_precision=='exact'` 的行**（`roundtrip.py`、`backfill_ocr.py` 两处），
  一层都没有就回退全量。day 精度的日期只能用来展示，不能当作进度锚点。

### 30. 反复深挖旧区会持续制造跨天重复，判据要带日期可信度（2026-11-27 实测，verified）

- 现象：一轮采集 155 条，其中 76 组是同群同发送者同正文、只是日期不同的重复。
- 根因：深挖每轮都扫同一批旧屏，日期每轮猜成不同天，而 `norm_hash` 的键含 `ts[:10]`。
  旧修法 `find_across_days` 只拦 >=15 字长消息，短句照样重复；且它无条件拦，
  会把「更可信的 exact 读数」也挡掉。
- 修法：`db.find_dup_by_content()` 用**日期可信度**判断 —— `_day_trust()` 给
  「12:00:00 + 非 exact」= 0、exact = 1、其它 day = 2；新来的可信度**不高于**库里已有那份
  才当重复丢掉，更可信则放进来（入库函数不删数据，守只追加，旧行交给清理脚本）。
  5 条单测全过（长消息/短句 × 新旧可信度组合）。

### 31. day 精度的兜底值要分实时/深挖两种情况（2026-11-27 实测，verified）

- 现象：实时采集一轮 60 条新消息里 38 条时间落在「今天 12:00」，群里明明 17:03 才聊的。
- 根因：`extract` 对「页面只有一块消息、没有任何时间提示」的行，兜底统一填当天 12:00。
  12:00 这个值在**深挖旧区**时是合理的（只知道日期、不知道时刻，取日中不偏），
  但在**实时采集**时很不合理 —— 这些就是刚才发生的消息，截图时刻跟它差不到一分钟。
- 修法：`parse_page` 兜底按三种情况分：`cur_ts` 有值 → 用它；`carry` 有值（深挖）→ 该日 12:00；
  两者都没有（实时）→ **截图时刻**。三种情况都标 `day`（不假装 exact），只是取值不同。
- 验证：同一张实时截图 `carry=None` 得 17:20、`carry='2026-11-26'` 得 2026-11-26；
  存量 38 条中午占位已按截图时刻修正。

### 32. carry 必须是「更早的日期」才走深挖分支（2026-11-27 实测，verified）

- 现象：17:20 修好实时/深挖分档后，18:00 轮又有 64/85 条被压到「今天 12:00」。
- 根因：`roundtrip` 每页都把**本页最上面那一行**的日期当 carry 传给下一页。实时采集时
  这一行日期就是今天，`extract` 里 `elif carry:` 一律命中深挖分支 → 整轮被压到 12:00。
- 修法：条件改成 `elif carry and carry != date_str:` —— 只有 carry 是**更早日期**才说明真的在
  翻旧屏、才走「记该日 12:00」；carry 等于采集当天则落到实时分支，用截图时刻当兜底。
- 验证：同一批 253 行重新解析，中午占位 **64 → 0**；`carry='2026-11-26'` 对照仍得 `2026-11-26`（深挖未被破坏）。
- 通用教训：跨页/跨块传递「上下文」时，等于当前上下文的值不能触发「历史分支」，
  否则每一轮正常数据都会被当成历史。

### 33. 撞秒顺延只保顺序，不能当真实秒级时间（verified 2026-11-30）

**症状**：`select ts from messages` 出现 `10:30:00`、`10:30:01`、`10:30:02`… 逐秒递增的一长串，
看起来像「这一分钟里有人每秒发一条」。

**根因**：`extract.parse_page()` 新增 `used_ts` 字典防撞 UNIQUE 键 —— 同一页多行算出同一个 `ts`
（同锚点、无时间提示）时，第 2 条起 `ts += dup` 顺延 1 秒。这是**为保插入顺序**而加的，
不是时间证据。

**判定方法**：

```sql
-- 有多少个「分钟」被推挤到 >=20 条（正常一分钟不会这么多）
select substr(ts,1,16) m, count(*) n from messages group by 1 having n>=20 order by n desc;
```

实测 2026-11-28 群01 有 **99 个分钟**命中（`10:3` 536 条、`10:1` 528 条、`10:2` 475 条）。

**纪律**：写日志/做统计时**只用 `substr(ts,1,13)`（小时）或更粗粒度**，
不要用秒级排序、不要用「首条/末条时间」推断群内活跃时段。顺延本身不改精度
（仍标 `day`），所以 `ts_precision` 是可信的，只有秒位不可信。

### 34. 深挖追积压必须设止损线，否则拿用户开机时间换垃圾（verified 2026-11-30）

**症状**：群01 连续多轮 `gap=true`，`deep_boost` 页数按 25→50→100→200→400→800 指数加深，
第 33 轮翻 800 页跑了近一小时，才从 11-30 回溯到 11-28 上午，仍然 `overlap=false`。

**根因**：指数加深没有上限约束，而「没接上」往往不是翻得不够深，而是
**那块时间本身就没采到**（翻页只能翻到客户端缓存里还留着的消息，更老的拉不出来）。

**判定「真空洞」的方法**（比 ratio 可靠）：

```sql
select substr(ts,1,10) d, count(*) from messages group by d  -- 看某天是否只有零星几条
select substr(ts,1,13) h, count(*) from messages where ts like '2026-11-28%' group by h
```

实测 2026-11-28 群01 只有 `10 时 2047`、`11 时 172`、`23 时 22`，12:00–22:59 全空，
而 11-27 / 11-29 都是 800~3700 条 → 中间 11 小时是**真实采集空洞**，不是没翻够。
再验证「是不是旧内容被重新归日」：该日 2241 行的去重正文与相邻四天交集只有 0.2%~9.1%，
内容是新的 → 确认是空洞而非重复。

**修法**：`config.json` 加 `deep_boost_max_streak: 3`；`sweep.py` 里连续 gap 超过该轮数就
不再加深，回常规页数做增量，并在 manifest 写 `gap_exhausted: [群名]`。
**读 manifest 的正确姿势**：`gap_risk` 还在 ≠ 没去抓，要看
`groups[].known.ratio`（内容级接缝）、`gap_streak`（连续失败轮数）、`gap_exhausted`（已尽力）。

**通用教训**：任何「自动加深/自动重试」的机制都必须有止损线，并且要把
「已尽力但做不到」和「还在努力」写成两个不同的状态字段，否则读状态的人会一直以为能补回来。

### 35. 「全删截图」不能字面执行，必须留接入期证据（verified 2026-11-30）

**症状**：用户要求「数据处理完直接总结成每日日志，其他没用的全删了」。
按字面执行会把 `install_*.png`、`login_1.png`、`main_*.png`、`pw_probe.png`、`qr_for_user.png`
一起删掉。

**为什么不能**：这批图是**接入期一次性证据** —— 记录着启动链验证、登录后的主窗形态、
PrintWindow 全黑对照。换机、重装、客户端升级后要复现这条路，靠的就是它们。
总共 18 张 1.5 MB，留着不占地方。

**修法**：`prune_shots.py` 的 `NEVER_DELETE` 白名单（`install_`/`login_`/`qr_for_user`/
`main_`/`pw_probe` 前缀）在**任何模式下都不删**；新增 `--all` 模式绕过「时间 + 前缀」判据
（只删采集截图），但白名单仍然优先。

**顺带教训**：老的 `--days N` 判据永远删不掉早期调试图（`g1_p*.png` / `d1.png` / `za.png`
不在采集前缀里），实测 `--days 0` 之后还残留 39 张 5.1 MB —— **白名单与「全删」之间必须有
第三个模式**，否则「已清理」是假象。

### 36. state_dir 必须是平的，子目录一律算垃圾（verified 2026-11-30）

**症状**：`D:\AI-Tool-State\douyin-group-collector\` 积了 15 个子目录共 **70 MB**：
`_bf3c0`(5.4MB)、`_up`(13.8MB)、`bf_snapshot_g1`(8.7MB)、`crop`+`crop2`(15.9MB)、
`dbcopy`（内含 copy 出来的 `aweme_im_*` 加密库）等。

**根因**：调试期习惯性在 state_dir 下开临时目录，清理脚本只扫文件不扫目录。

**修法**：`prune_workspace.py` 新增 `scan_dirs()`（`os.walk` 统计）+ apply 分支 `shutil.rmtree`，
`KEEP_DIRS = set()` 空集合 —— 设计上 state_dir 只允许平放「库 + 日志 + 状态 json」，
出现子目录就是需要回收的施工痕迹。**改动时注意补 `import shutil`**，否则 dry-run 正常、
一 `--apply` 就 `NameError`（实测踩过）。
