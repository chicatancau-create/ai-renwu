# Codex 持续模式与Fast

> 开工日期：2026-12-14　｜　最后更新：2026-12-15（续聊：Magpie 新版原生带 persistent，旧增强机制退场；清理旧程序与 CodexFast 副本；确认用量监视器为随 Codex 启停的轻量模式）
> 标签：`Codex` `模型目录` `持续模式` `Fast档位` `计划任务` `轻模式` `PowerShell` `MSIX` `界面补丁` `Magpie` `清理`
> 验证状态：轻模式同步【已验证】；重启后桌面回写【已复现】；Fast 账户门禁【已定位】；D 盘修改版启动与闪电显示【未验证】（副本已删除）；Magpie 原生 persistent【已验证】；旧增强退场与清理【已验证】；用量监视器运行状态【已验证】
> 一句话总结：Persistent/Fast 的派生模型目录仍有效，但轻模式无法阻止桌面端回写默认档位；Fast 闪电另有 ChatGPT/Bedrock 账户门禁，已制作并应用到 D 盘 Codex 副本，原 Store 包未改，修改版尚未启动验收。2026-12-15：Magpie 新版对 astra 家族原生带 persistent，旧增强机制退场并清理；CodexFast 副本与补丁、旧程序目录均已删除；用量监视器为随 Codex 启停的轻量模式。

## 一、目标与结论

**目标（用户原话归纳）**：持续模式必须全局开启并覆盖当前与未来所有 Magpie 产出的模型及分组；关机重启、Codex/Magpie 重启、增删改分组与模型、换中转站或 API、导入导出配置、自动刷新上游、切换自动路由/聚合分组、软件更新、配置文件被覆盖、断网重连、后台程序异常退出（共 14 类场景）之后都要能自动恢复。禁止写死分组名、模型名、供应商名、分组数量与模型数量。随后追加：**Fast 也要一并强行开启**。

**结论**：

1. 已落地「独立增强目录」方案：不碰 Magpie 生成的 `magpie-models.json`，而是每次按它重建 `CODEX_HOME\persistent-mode\models.json`，并把 `config.toml` 的 `model_catalog_json` 指过去。增删改分组/模型、整目录重生成、配置被覆盖，均按最新源目录全量跟随。
2. 当前实测覆盖 **4 个条目 / 4 个模型**（1 个自动路由聚合分组 + 3 条直连线路），全部具备 `persistent` 档位 + 持续工作指令 + 24 小时时间预算，默认档位 `persistent`；同时全部 `default_service_tier = "priority"`（Fast 默认开着）。
3. 运行形态按用户要求改为**轻模式**：不开常驻守护，登录时修一轮即退出，改完分组双击 `同步持续模式.lnk`。代价是「改完到双击之间」档位是丢的，且 Magpie 重写模型目录后不会自愈。
4. 本地只能保证 Codex 按持续/Fast 档位发请求；**上游是否支持、是否按 24 小时预算连续工作，本地判断不了**，且按要求未调用任何收费上游做验证。

## 二、核心方案与决策

**2.1 为什么改独立目录，而不是直接改 Magpie 的文件**

Magpie 启动、刷新、增删分组、切换模型时都会重写 `magpie-models.json`，直接改它必然被覆盖——这正是原问题本身。改为「源目录只读 + 派生目录」后，源文件怎么重写都不影响派生结果的正确性。

**2.2 持续模式模板来源**

用 `codex debug models --bundled` 读本机 Codex 官方内置目录（`codex-cli 0.177.4`，约 1 MB），取其中原生带 Persistent 的 `gpt-6.3-astra` 作为模板，提取：

- `supported_reasoning_levels` 里的 `persistent` 档位条目；
- `model_messages.persistent_instructions`（约 5472 字符的持续工作指令）；
- `model_messages.persistent_turn_budget`（`budget_seconds=86400`、`refresh_interval_seconds=43200`、`deadline_template`、`instructions`）；
- `default_reasoning_level = "persistent"`。

补齐时**只补缺失项**，原有 low/medium/high/xhigh/max/ultra 档位与顺序一律不动；模板缓存 24 小时，到期自动重新提取（应对 Codex 更新）。

**2.3 Fast 官方写法**

官方内置目录里 Fast 的表示是：`service_tiers` 含 `{"id":"priority","name":"Fast"}`，`additional_speed_tiers` 含 `fast`，并用 `default_service_tier = "priority"` 表示「默认就开着」。程序对每个模型：保留原有条目（含 `ultrafast`、保留 Magpie 自带描述），缺失才补；`default_service_tier` 统一写 `priority`，由 `settings.json` 的 `force_default_fast` 控制。

**2.4 配置只动两行**

`config.toml` 与安装前备份的差异仅两条：`model_catalog_json`（`magpie-models.json` → `persistent-mode/models.json`）、`model_reasoning_effort`（`high` → `persistent`）。`[desktop] enabled-reasoning-efforts` 原本已含 `persistent`，未新增档位；`model`、`model_provider`、`model_context_window`、`async_compact_threshold`、`service_tier = "fast"`、供应商节点与密钥全部保持原样。

**2.5 两种运行形态**

| | 常驻模式（首轮交付） | 轻模式（当前） |
|---|---|---|
| 后台 | `pythonw pm_daemon.py` 常驻 | 无常驻进程 |
| 触发 | 登录 + 每分钟重复触发器 | 仅登录 |
| 巡检 | 5 秒 stat 指纹、30 秒完整校验 | 登录时一轮 `--once` |
| 自愈 | 变化即修 | 需登录或手动同步 |

常驻形态的关键实现：原子写（临时文件 + `os.replace`）、写入中重试（10 次 × 1 秒）、空目录双判（合法 JSON 且 `models: []` 稳定 10 秒才认定「用户真的删光」）、命名互斥体单实例、任务 `MultipleInstances=IgnoreNew`。

**2.6 决策记录**

- 用户先要求「彻底解决 + 长期自动维护」，据此做出常驻守护并完成全套验收；
- 交付后用户提出「后台常驻一个软件在监控」这件事多余，**明确选择更轻的方案**，遂改为轻模式；
- 用户追加「Fast 也强行打开，它是支持的」，按官方字段补齐并默认开启；
- 用户曾困惑「这模式在哪里找、没有按钮」——澄清：持续模式不是独立开关，而是推理档位（∞）里的一项，入口在 Codex 会话的档位选择器；能否出现由 `desktop.enabled-reasoning-efforts` 决定，能否选中由模型目录里有没有该档位决定；Magpie 界面里不存在这个按钮。

## 三、验证记录

| 检查 | 结果 | 状态 |
|---|---|---|
| 沙箱隔离验收（增 1/连增到 8/删 1 剩 7/改名/删空后恢复 4/整目录改缩进重排/config 覆盖还原/Codex 实读/档位全保留/API 零差异） | 首轮 13/13；本轮新增 Fast 用例后 14/14 | 【已验证】（隔离副本，不碰真实分组） |
| 真实环境自检（`验收.ps1`） | 首轮 17/17（含 `-CrashTest`）；轻模式 + Fast 后 18/18 | 【已验证】 |
| 强杀恢复（常驻期） | 强杀后 10 / 52 / 56 秒被重复触发器拉起 | 【已验证】当时实测；切轻模式后该项已不适用 |
| Codex 实际加载 | `codex debug models` 读到 4 个模型，全部含 `persistent`、`default_service_tier=priority` | 【已验证】 |
| 增强目录被删后重建 | 手动同步后恢复 190,047 字节，内容一致 | 【已验证】 |
| 极简模型（无任何档位）补齐 | 自动补出 `persistent` 档 + Fast 三字段，默认档位全开 | 【已验证】 |
| 已有 Fast + ultrafast 的模型 | 原有条目与描述原样保留，仅默认档位写 priority | 【已验证】 |
| 后台占用（轻模式） | `pm_daemon` 进程 0；程序目录 1.4 MB / 39 文件；运行数据 199 KB；日志 5 KB | 【已验证】 |
| 持续指令与时间预算「实际生效」 | 只验证到 Codex 成功解析并加载这些字段，未发真实请求 | 【部分验证】缺口：无付费上游实测 |
| 上游是否真按 Fast / 24h 预算执行 | 未做 | 【未验证】 |

## 四、踩坑记录

1. **普通用户注册计划任务**：带 `-Principal`（Interactive）或 `AtLogOn` 不写用户（等于「任何用户」）都被拒绝访问；必须 `-AtLogOn -User $env:USERNAME` 且不传 `-Principal`。
2. **任务自带「失败重启」对强杀无效**：`RestartCount/RestartInterval` 对被 `Stop-Process` 强杀的进程不生效，实测任务停在 Ready、`LastTaskResult=4294967295`，107 秒不恢复；解法是加一个每分钟触发的 `-Once -RepetitionInterval 1min` 触发器（把 Repetition 塞给 AtLogOn 能注册但不带 StartBoundary，不可靠）。
3. **`TimeSpan::MaxValue` 做重复时长**：序列化成 `P99999999DT23H59M59S` 属非法，注册失败；`-RepetitionInterval` 不传 duration 即「无限重复」。
4. **注销后立刻注册**：`Unregister-ScheduledTask` 紧接着 `Register` 会撞上「任务仍在删除」状态而偶发失败；需轮询等任务真正消失（最多 10 秒）并加重试。
5. **PowerShell 5.1 解析大 JSON 误报**：`Get-Content -Raw | ConvertFrom-Json` 对 UTF-8 **无 BOM** 的 190 KB 目录按 ANSI 解码，中文变乱码、反斜杠破坏转义，抛 `Invalid object passed in, ':' or '}' expected`，使自检把完好目录误判「不存在或损坏」（表现为 10/14）。改为显式 `[IO.File]::ReadAllBytes` + UTF8 解码后恢复正常。
6. **中文路径 + 编码混用**：`.cmd` 按 workspace 规范存 GBK，但在 UTF-8 控制台下被调用时把中文路径读成乱码（`Errno 2 No such file or directory`），还顺手写出一个名字乱码的散件。入口改为「`.lnk` 快捷方式 → UTF-8 BOM 的 `.ps1`」，双击即可、不依赖代码页。
7. **PowerShell 单引号 here-string 不解析 `\n`**：用脚本批量替换 Python 文件时把字面 `\n` 写进源码，导致 `SyntaxError: unexpected character after line continuation character`；改用 Python 读取-替换-编译校验修复。
8. **首轮两处判定坑**：`ConvertFrom-Json` 会把 `supported_reasoning_levels` 元素当对象拼接，误判成空串（须按 `.effort` 字段判定）；npm 安装的 `codex` 是 `.cmd/.ps1` 垫片，subprocess 里不能直接执行，须用 vendored 真 `codex.exe`。
9. **直写源目录的方案不成立**：写进 `magpie-models.json` 的档位会被 Magpie 下次重写覆盖，这正是必须做派生目录的原因。

## 五、可复用内容

**程序与命令**（目录 `D:\AI任务\Codex持续模式\`）：

```powershell
# 安装（默认常驻） / 轻模式
powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1 -Light
# 手动同步（等价双击 同步持续模式.lnk）
powershell -NoProfile -ExecutionPolicy Bypass -File 同步持续模式.ps1
# 状态 / 手动同步 / 沙箱验收 / 还原
python pm_admin.py status | sync | verify | restore
# 真实环境自检
powershell -NoProfile -ExecutionPolicy Bypass -File 验收.ps1 [-CrashTest]
# 卸载（还原 config 并停任务）
powershell -NoProfile -ExecutionPolicy Bypass -File uninstall.ps1 [-PurgeData]
```

**可调参数**（`CODEX_HOME\persistent-mode\settings.json`）：`check_interval_seconds=5`、`full_check_seconds=30`、`max_read_retries=10`、`read_retry_seconds=1.0`、`empty_confirm_seconds=10`、`template_max_age_hours=24`、`force_default_persistent=true`、`force_default_fast=true`、`catalog_path_style=relative`、`source_catalog`（Magpie 换目录时改这里）。

**设计要点（可移植）**：源目录只读 + 派生目录 + 跟随顺序与显示名（删分组不复活、改名自动跟随）；只补缺失字段、不覆盖既有；模板缓存 + 到期重提取；原子写 + 写中重试 + 空目录稳定判定；单实例互斥体。

## 六、交付物与关联路径

- 程序目录（工作区外，D 盘）：`D:\AI任务\Codex持续模式\` — `pm_core.py`（约 36 KB）、`pm_daemon.py`（约 4.9 KB）、`pm_admin.py`（约 18.6 KB）、`install.ps1`、`uninstall.ps1`、`验收.ps1`、`同步持续模式.ps1`、`同步持续模式.lnk`、`README.md`、`验收报告.md`、`template-fallback.json`、`install-manifest.json`。
- 运行数据：`<CODEX_HOME>\persistent-mode\` — `models.json`（190,047 B）、`template.json`、`settings.json`、`state.json`、`logs\pm-daemon.log`。本机 `CODEX_HOME` 为 `D:\DevCache\.codex`（与 `C:\Users\<用户>\.codex` 同 fileid）。
- 安装前备份：`D:\AI任务\Codex持续模式\备份\20261214-125636\`（`config.toml` + `magpie-models.json`）。
- 计划任务：`CodexPersistentModeGuard`（绑定当前 Windows 用户 `<当前用户>` 的登录触发器）。
- 沙箱证据：`D:\AI任务\Codex持续模式\sandbox\verify-*\验收结果.json`。

## 七、风险与下一步

1. **轻模式的代价**：改完分组到双击之间、以及 Magpie 重写目录后，档位是丢的；要「改完就自动生效」需重跑不带 `-Light` 的 `install.ps1` 切回常驻。
2. **Fast 是强行开启**：在 Codex 界面手动关 Fast 只影响当次运行，下次同步会写回；不想强开把 `force_default_fast` 改 `false`。
3. **上游支持未知**：某个中转若不支持 priority/Fast，该档请求可能被拒或额外计费；本地无法判断，且未做付费验证。原 `service_tier = "fast"` 未被改动。
4. **Codex 需重启**才热读新目录；删光全部分组时增强目录会为空（忠于真实状态），重新加回即恢复。
5. **环境绑定**：任务绑定当前用户登录；`pythonw` 取自 `D:\PyCharm\Python`，该 Python 被移动/卸载需重跑安装。Magpie 彻底改名或换目录时，程序按「配置指向 → `CODEX_HOME\magpie-models.json`」回退探测，都不中则改 `source_catalog`。
6. **是否建议回写手册**：是。建议三条：①「Magpie 重写模型目录导致档位丢失」的派生目录解法；②「PS 5.1 读 UTF-8 无 BOM 大 JSON 误报」；③「计划任务自带失败重启对被强杀进程无效，需重复触发器」。此前受限归档未执行手册回写。

## 八、2026-12-14 续聊：轻模式复发与 Fast 闪电门禁

### 8.1 本次实际发生了什么

1. 用户再次发现 Codex 的 ∞ 消失。只读检查确认增强目录没有丢：`D:\DevCache\.codex\persistent-mode\models.json` 仍有 4/4 模型带 Persistent 与 Fast；真正漂移的是 `config.toml` 重新指向 `magpie-models.json`，且 `model_reasoning_effort` 被桌面端按界面状态改回普通档位。
2. 当时计划任务 `CodexPersistentModeGuard` 为仅登录触发，最近一次成功运行于 14:17；Magpie 18:17 重写源目录、Codex 同期重写配置，轻模式不会即时修复。`pm_daemon` 常驻进程为 0 是轻模式设计，不是崩溃；Magpie 主进程仍在运行。
3. 用户先说恢复自动守护，随后更正为**保持轻模式**，不要改成「高」档，也不要后台常驻；后续不主动切推理档位。据此运行 `install.ps1 -Light`，配置恢复增强目录和 `persistent`，4/4 完整，`integrity_issues=[]`，常驻进程复核为 0，任务仍仅登录触发。
4. 用户重启后再次检查：`model_catalog_json` 仍正确，但 `model_reasoning_effort` 又被桌面回写为 `high`。说明「只修 config 默认值 + 轻模式」不能防止桌面启动回写，不能宣称重启后持续模式默认档已稳定。
5. Fast 目录字段经 `codex debug models` 实读确认完整：当前 4 模型均含 `default_service_tier="priority"`、Fast `service_tiers` 与 `additional_speed_tiers=["fast"]`。缺闪电不是这些字段缺失。

### 8.2 Fast 闪电不显示的已定位原因

只读解析当前 Store 版 Codex 的 `resources\app.asar`，在 `/.vite/build/app-server-host-240-bac09b5c385af3c9.js` 找到 `readServiceTier()`：读取 Fast 目录前，只有账户类型为 `chatgpt` 或 `amazonBedrock` 才返回允许；第三方供应商直接得到 `null`。因此 Magpie 即使模型目录声明 Fast，界面也会屏蔽真实 Fast 控件。不是贴一个闪电图片就能解决，也不是继续补 `default_service_tier` 能绕过。

当前包：`OpenAI.Codex_26.1209.5187.0_x64__2p2nqsd0c76g0`，`SignatureKind=Store`；前端版本 `26.1209.41427`，构建号 `40556`。目标账户判断原文为：

```js
return r.account?.type==="chatgpt"||r.account?.type==="amazonBedrock"
```

### 8.3 用户选择与当前交付状态

- 用户明确选择「本地补丁显示 Fast」，知悉它只能解除客户端限制，不能证明中转真实加速。
- 初次方案是备份后提权修改 Store 的 `app.asar`，但实际 `Permission denied`；仅授予 resources 管理员 Modify、临时取得所有权后仍拒绝写入。未通过关闭安全功能或破坏包签名绕过。
- 随后用户选择「改为 D 盘修改版」。已把应用复制到 `D:\Tools\CodexFast\`，2886 文件 / 1,780,554,228 字节与源目录一致；在该副本 `resources\app.asar` 应用等长账户门禁补丁并更新 asar integrity。
- **尚未完全关闭并启动 D 盘修改版**：因用户转入归档调用而停止，闪电是否实际出现、修改版能否正常运行均为【未验证】，不能交付成「已强开成功」。原 Store 版仍保留，未卸载，启动入口也尚未切换。

### 8.4 补丁工具与校验

工具目录：`D:\AI任务\CodexFast界面补丁\`。

- `patch_fast_icon.py`：解析 asar、检查包身份/目标匹配/SHA256、Node `--check` 语法验证、等长替换账户门禁、重算目标 SHA256 与分块 integrity；支持对指定副本 install/restore。
- 原始包备份：`备份\26.1209.41427\app.asar`；哈希清单在同目录 `manifest.json`。
- 原包 SHA256：`36acca2d6950ab55fdd3bc3ece373d034cc931fb5ec219c0e454a41a9d9a1c27`。
- 补丁包 SHA256：`bbe967bf8e5dd14f7fc04759e2d71b63f9c934ca8919555751ca247ddb8d3418`。
- D 盘副本安装后回读：`patched=true`、`integrity_ok=true`；原 Store 包回读仍为 `patched=false`、`integrity_ok=true`，原哈希未变。
- `应用Fast闪电补丁.ps1` 是针对 Store 路径的失败尝试，含临时授权/所有权逻辑，**不要当作当前可用安装入口**。D 盘副本的还原/启动入口尚待统一整理，目前只能按补丁脚本参数化功能与备份恢复。

### 8.5 原任务遗留与下一步

1. **启动验证未完成**：需用户完全退出 Codex（含托盘）后，再启动 `D:\Tools\CodexFast\Codex.exe`，确认窗口、模型列表和真实 Fast 开关；若失败回退原 Store 版。未进行这一步前，不能称闪电已出现。
2. **Store 权限残留**：临时授权后额外 ACL 已移除，但 resources 所有者最后回读仍为 `BUILTIN\Administrators`，未恢复 TrustedInstaller；恢复所有者命令退出码 1。此项属原任务未收尾，归档只记录，不继续修。
3. **轻模式边界**：桌面端会回写默认档位。用户选择不恢复常驻时，复发后需双击 `同步持续模式.lnk` 并重启；「不要动右下角滑块」是使用提醒，不是技术保证。
4. **更新边界**：D 盘修改版不随 Store 自动更新；Codex 更新后不得把当前哈希/目标文件名/门禁代码强行套到新版，应重新定位与验证。
5. **能力边界**：Fast 闪电只代表客户端允许选择 Fast；此前记录的上游完成响应为标准档，实际加速仍未证明。Persistent 的 24 小时预算同样未做付费上游实测。
6. **是否建议回写手册**：是。建议补充「Codex 桌面 Fast 控件有账户类型门禁，模型目录字段正确不等于第三方供应商显示闪电」及「Store WindowsApps 修改遇 ACL 后仍拒写时，不要继续放宽权限；D 盘副本需单独验证与维护」。本轮受限归档不执行手册回写。

## 九、2026-12-15 续记：Magpie 新版原生带 persistent，旧增强机制退场

- **现象**：用户在 Magpie 里换过模型（14:56 Magpie applied codex model=group/gpt-command-execute、effort=max；14:57 Codex 重启并把 config 写回 `model_catalog_json = "magpie-models.json"`、`model_reasoning_effort = "high"`），按旧经验以为持续模式会被冲掉，但 Codex 里 ∞ 仍在。
- **原因**：Magpie 0.1.6465 源码 `internal/provider/persistent.go` 的 `withPersistent` 对「GPT-6.3 Astra 及以后家族、走 Responses API」的模型自己追加 `persistent` 档；`internal/codexcat/codexcat.go` 还给它加 `clock` 工具（main 分支已补 `persistent_turn_budget`，本机版本还没有）。分组模型继承成员档位。14:56 重写后的 `magpie-models.json`（8 模型）里 `group/gpt-command-execute`、`jinitaimei/gpt-6.3-astra` 自带 `persistent`（`model_messages` 为空）。所以 ∞ 不再依赖我们的派生目录，Magpie 每次重写都会自带。
- **现状**：派生目录 `D:\DevCache\.codex\persistent-mode\` 停在 12-14 的 4 模型（`catalog_out_of_sync`），config 已指回 Magpie 源目录；轻模式任务 `CodexPersistentModeGuard` 下次登录还会把它翻回去 → 来回抢。
- **处理（一次改好、零后台）**：
  1. `Unregister-ScheduledTask -TaskName CodexPersistentModeGuard -Confirm:$false`（不跑 uninstall 的 restore，避免还原旧 config 值）。
  2. 备份 `persistent-mode` 到 `D:\AI任务\Codex持续模式\备份\persistent-mode-20261215\` 后删除；`D:\AI任务\Codex持续模式\` 程序与备份当时保留（同日清理时已整体删除，见第十节）。
  3. 不动 `config.toml`（保持 `magpie-models.json` + `high`）；确认无 `pm_daemon` 进程。
- **验证**：任务已不存在、pm_daemon 0；config 仍指 `magpie-models.json`；`magpie-models.json` 中仅 `group/gpt-command-execute`、`jinitaimei/gpt-6.3-astra` 含 `persistent`。
- **边界**：其余 6 个模型没有 ∞；无 24h 持续指令/预算（等 Magpie 更新）。想要 8/8 全模型 + 完整预算，原本可重跑 `install.ps1 -Light`（登录时同步）或 `install.ps1`（常驻）；该程序目录同日已删（见第十节），此路已不可用。

## 十、2026-12-15 续记二：清理退场产物与确认用量监视器

- **用户要求**：「本次没用的东西清掉」「把有用的东西留下，没用的东西再清掉」。按用户确认后删除（不可恢复，未进回收站）：
  - `D:\AI任务\Codex持续模式\`（1.7MB）：已退场的持续模式旧程序 `pm_core.py` / `pm_daemon.py` / `pm_admin.py`、`install.ps1` / `uninstall.ps1` / `验收.ps1` / `同步持续模式.ps1` / `同步持续模式.lnk`、`README.md` / `验收报告.md`、`sandbox\`、`备份\`（含 `20261214-125636` 与 `persistent-mode-20261215`）。
  - `D:\DevCache\.codex\persistent-mode\`（200KB，已过期派生目录，前一轮已删）。
  - `D:\Tools\CodexFast\`（1.7GB，2886 个文件）：Store 版 Codex `26.1209.5187.0` 的整份 D 盘副本，`resources\app.asar` 已打 Fast 闪电界面补丁（SHA256 前缀 `bbe967bf…`，与 `manifest.json` 的 patched 哈希一致）；12-14 19:10 启动过一次（首次运行生成插件/技能目录），之后未再运行，无桌面/开始菜单快捷方式。
  - `D:\AI任务\CodexFast界面补丁\`（53MB）：`patch_fast_icon.py`、`app.asar.patched`（27MB）、`备份\26.1209.41427\app.asar` + `manifest.json`、`应用Fast闪电补丁.ps1` / `还原Fast闪电补丁.ps1`（当时因 Store 目录 `Permission denied` 失败已作废）、`应用结果.json`、`ACL恢复结果.txt`、`系统写保护检查.txt`、`README.md`。仅适用于 `26.1209.5187.0`（前端 `26.1209.41427`）。
  - 9 个 `D:\DevCache\.codex\..codex-global-state*.tmp-*`（336KB，8–10 月旧临时备份）。
  - `E:\cc-haha\settings.json.bak.goalhook-20261215`、`D:\AI-Tool-State\goal-mode\state.json.bak.20261215`（2KB）。
- **删除依据**：Store 版 Codex 当天已更新到 `26.1212.2500.0`，旧版 `26.1209.5187.0` 的 Store 目录已不存在，补丁脚本的 Store 路径失效；D 盘副本是旧版独立副本、无进程无快捷方式，补丁后闪电是否出现从未验证（【未验证】，随删除作废）。
- **Codex Usage Monitor 1.3 仍保留并在运行**（用户询问）：
  - 程序 `D:\Tools\CodexUsageMonitor\1.3\`；数据 `%LOCALAPPDATA%\CodexUsageMonitor\`（`state.json`、`ui-settings.json` 主题 `olive`）。
  - `state.json`：`startupPhase: ready`、`injectorPid: 13656`、`port: 9335`、`startedAt: 2026-12-15T14:56:56+08:00`；进程 `node injector.mjs --watch --port 9335 --monitor-only`。
  - **模式：轻量（随 Codex 启停），非常驻**：从「Codex Usage Monitor」图标启动 Codex（带 CDP 9335）时拉起注入器；Codex 退出后端点消失，持续 3 分钟（`TARGET_ABSENCE_EXIT_MS = 180000`）探不到就自动退出；无计划任务、无开机自启。直接启动 Codex（不带调试端口）则无统计面板，会提示先退出 Codex 再从图标启动。
- **关联**：同会话的 Stop 钩子修复另立任务夹 `2026-12-15_修复goal-mode的Stop钩子在bash下报错`（见其报告）。
