# 03_备份 · 备份清单

> 本目录是各类**原件 / 配置 / 数据库 / 代码快照备份**，当前 **29** 套（2026-12-24 新增 cc-haha-memory_20261224；2026-12-16 新增 dsh-profile-历史备份-20261216；2026-12-13 迁出 dsh-better-sidebar、Folia低功耗两套到 H 盘并删 Folia 官方档案的浏览器缓存；2026-12-13 新增 headroom-remove、headroom-upstream-to-magpie、wire-guard-refactor）。
> 备份内部内容**不改写、不搬运**。
> 命名惯例：`<对象>-原件备份-<日期>`、`<对象>_<版本或日期>`；一次性废弃脚本归 `_已废弃脚本归档_<日期>`。
> **去重原则（2026-11-30 起）**：同一对象的连续快照若确认是「严格子集」关系（后者包含前者全部文件），只留最新一套，更旧的压成一个 zip 留档，不再平铺成 N 个目录。
> **迁出（2026-12-13）**：`dsh-better-sidebar_0.32.1_2026-11-30`、`Folia低功耗交接修复前_20261202` 两套已迁 `H:\_归档\AIrenwu-备份\20261213_整理迁出\02_备份件\`，见本目录 `已移出说明.md`；`Folia官方用户档案_20261202` 的浏览器缓存子目录（Cache/GPUCache/Code Cache 等约 130MB）已删，运行时自动重建。

## 🔴 最高危警告（递归删除前必看）

- **`archived-cleanup-20261115\node_modules` 是一个 Junction，指向活体 `D:\DevCache\.dsh\profiles\desktop\node_modules`。**
  对本备份目录做「递归删除/清空」会**穿透 Junction 删掉正在使用的 DSH profile 依赖**。
  如需清理该备份，必须先单独移除 Junction（`rmdir` 只删链接不删目标），绝不能 `Remove-Item -Recurse` 整目录。
- 同理：`Get-ChildItem -Recurse` 统计本目录体积时会跟随 Junction 卡住（实测超 2 分钟），统计时请对该目录手工跳过。

## ⚠ 禁跑

- **`_已废弃脚本归档_20261115`** 内脚本含硬编码删除路径，曾致 WorkBuddy 79% 会话零字节事故。**不要再运行其中任何脚本。**
  详见其 `README_为什么归档.md`。活体替代：`D:\DSH-Guard\migrate_dir.py` + `migrate_guard.py`（计划任务 DoubaoMigrateGuard）。

## 备份清单（按体积降序）

| 备份套 | 文件数 | 体积 | 内容 | 用途 / 回滚 |
|---|---|---|---|---|
| dsh-better-sidebar_0.32.1_2026-11-30 | 545 | 19.96MB | 插件 0.32.1 完整快照 + package.json + pnpm-lock.yaml.bak | **2026-12-13 已迁 H 盘** `H:\_归档\AIrenwu-备份\20261213_整理迁出\02_备份件\`；DSH 侧边栏插件升级前回滚点 |
| _backup | 56 | 13.35MB | cc-switch 库快照 `cc-switch-db-20261115-004737.db`(13.2MB) + headroom-wire\claude/codex 配置 + router-recovery\router-before-022606.py + script-pathfix\20261115-020344 三脚本 | 2026-11-15 环境修复期配置/库恢复点 |
| archived-cleanup-20261115 | 8 + Junction | 洞穿风险 | 清理归档 7 文件 + 🔴 node_modules Junction（指向活体 DSH profile） | 清理留档；删除须先拆 Junction |
| douyin-group-collector_2026-11-29-opt2 | 36 | 0.28MB | 抖音群采集管道**最终快照**（含 AUDIT-2026-11-29.md） | 该管道唯一保留的活快照 |
| douyin-group-collector_2026-12-01 | 2 | 0.05MB | `sweep.py`（空闲门控翻页取证 + 抓图）与 `wait_unlock_then_collect.py`（锁屏等解锁后自动采集的临时看门狗）改前/改中副本 | 2026-12-01 采集会话的单文件回滚点；**可能仍有并行会话在写**，勿动（2026-12-01 补登记） |
| douyin-group-collector_历史快照_2026-11-28至29-opt.zip | 129 条目 | 0.42MB | 2026-11-28 / 11-29 / 11-29-audit / 11-29-opt **四套已被后续快照完全包含**的中间态 | 2026-11-30 去重归档，解压可还原任一中间态 |
| _已废弃脚本归档_20261115 | 41 | 0.17MB | 一次性 C 盘缓存迁移脚本（migrate/cleanup/revert/move 等）+ _脚本源码.zip | **禁跑**；见 README_为什么归档.md |
| dsh-profile-desktop-20261122-203944 / dsh-profile-desktop-20261122-2112 | 各 5 | 各 0.14MB | cordis.yml / cordis.patch.yml / package.json / pnpm-lock.yaml / pnpm-workspace.yaml 两个时点 | DSH desktop profile 配置演进留档 |
| dsh-profile-desktop-20261122-2303 | 3 | 0.14MB | 同上三件（配置收敛后） | 同上 |
| DeskBox-原件备份-20261003 | 57 | 0.09MB | 15 分类快捷方式 .lnk + 重建清单.md + 待确认-5项.md | DeskBox 快捷方式重建基线 |
| dsh-profile-desktop-20261122-2130 | 5 | 0.09MB | cordis.patch.before-conductor.yml / handbook-before-append.md / memsearch-client.js.bak / sync.mjs 等 | conductor 改造前快照 |
| pluginfix-2026-11-30 | 2 | 0.07MB | agent-teams-web-routes.js、memsearch-index.js 修前原件 | 插件热修回滚点 |
| dsh-post-upgrade-repatch-20261123 | 7 | 0.06MB | Repatch-DshProfile.ps1 / Run-Repatch.vbs / Watch-Repatch.ps1 / logs / README | DSH 升级后重打补丁工具链 |
| 本地AI使用手册-原件备份-20261115 | 7 | 0.04MB | 回滚说明.txt + 6 文件快照 | 改手册前快照；回滚说明已注明 #RRGGBB 改名不建议回滚（Obsidian 死链）、Motrix 记录降级收件箱 |
| DeskBox-原件备份-20261106 | 1 | 0.02MB | VPN\fix-network.v2.0.bat | DeskBox 网络修复脚本原件 |
| 配置备份_20261126 | 2 | 0.01MB | env-backup-20261126_232727.json、headroom-manifest-backup-20261126_234559.json（原在根目录 `_tmp\`，2026-11-30 归位） | 环境变量与 headroom 清单一次性快照 |
| dsh-profile-desktop-20261122-2334 | 1 | 0.01MB | conductor-roles.js.bak | conductor 角色配置改前原件 |
| dsh-profile-desktop-20261122-2317 | 1 | 0.01MB | model-selection-settings.js.bak | 模型选择设置改前原件 |
| dsh-headless-package-20261123 | 1 | <0.01MB | package.json.bak | headless 包描述改前原件 |
| dsh-launch-chain-20261123 | 3 | <0.01MB | DSH-Repatch.lnk.bak、start_dsh_silent.vbs.bak、start_dsh.bat.bak | DSH 启动链改前原件 |
| AI每日签到快捷方式_20261201 | 1 | <0.01MB | `E:\DeskBox\编程工具\AI每日签到.lnk` 改前原件（指向旧 `ai-daily-checkin\一键签到.bat`，图标 shell32.dll,258） | 快捷方式改指新平台 launcher.pyw 前的回滚点：拷回原位即还原 |
| Folia设置_20261202 | 4 | <0.01MB | Folia 0.7.18 升级与调优前的 `config.json`、`Preferences`、`Local State`、`localstorage.json` | 升级 0.8.2 或调整设置前的回滚点 |
| Folia低功耗交接修复前_20261202 | 1 | 63.1MB | 交接链 5 个源码/测试文件＋修复前候选 `app.asar` 的 ZIP | **2026-12-13 已迁 H 盘** `H:\_归档\AIrenwu-备份\20261213_整理迁出\02_备份件\`；切歌交接低功耗修复前的回滚点；ZIP SHA256 `c9b4cb536052f0dec8cf9d8554ccc6842d6ca325485af2588dadae66061744a5` |
| Folia官方用户档案_20261202 | 4112 | ~119MB | 官方 Folia 0.8.2 用户档案副本（2026-12-13 已删浏览器缓存子目录约 130MB） | 候选版档案继承前的官方原件回滚点；树哈希原为 `7aa58d45...`（删缓存后已变，不再校验整树） |
| cs2_调优_20261206_201517 | 4 | 0.02MB | 电源计划_原值.txt、cs2_machine_convars.vcfg、cs2_user_convars_0_slot0.vcfg、cs2_video.txt | CS2 帧率与视频设置调优前的回滚点：拷回原路径即还原 convar 与视频配置，电源方案原值可供 powercfg 回退 |
| 注册表备份 | 1 + README | <0.01MB | `HKCU_Run_backup_20261206.reg`（用户自启项完整备份） | 回滚电源/自启调优用（2026-12-06）；2026-12-11 补登记入表 |
| headroom-remove-20261213 | 3 | <0.01MB | ensure-headroom.ps1 / headroom-autostart.vbs / manifest.json 改前原件 | 移除 headroom 相关自启/清单时的回滚点；拷回原路径即还原 |
| headroom-upstream-to-magpie-20261213 | 3 | <0.01MB | manifest.json / ensure-headroom.ps1 / providers.json 改前原件 | headroom 上游 15721(cc-switch)→3425(magpie)、客户端 provider 3425→8787 的回滚点；拷回原路径即还原 |
| wire-guard-refactor-20261213 | 2 | <0.01MB | wire_guard.py / SKILL.md 改前原件 | wire_guard 重构（删 cc-switch headroom 守卫、保留技能库镜像/git备份/proxy看门狗三职责）的回滚点 |
| hosts_20261215_before_jetbrains.bak | 1 | <0.01MB | `C:\Windows\System32\drivers\etc\hosts` 改前原件（未含 JetBrains 钉 IP 两行） | IDEA 插件市场 hosts 钉 IP 的回滚点；拷回原路径即还原 |
| dsh-profile-历史备份-20261216 | 38 | 0.63MB | DSH profile 历史残留：`local-patches`（memsearch 源码补丁）、`repatch-backups`、`super-agent-sync`（含 sync.mjs/zh.json/log）、`_backup_before_pnpm_install_20261112`、`_backup_before_super-agent`、`_backup_dsh-preset-unlock_nm`、`_bak-archive`、`_backup_retrypolicy_20261129`、`sync-memsearch-patches.ps1` | 2026-12-16 清理 DSH 补丁与删 dsh-super-agent 时从 profile 移出的历史件；源码补丁已还原官方原版，此套仅作回滚参考（无 Junction） |
| cc-haha-memory_20261221 | 18 | 0.05MB | `E:\cc-haha\projects\g--airenwu\memory\` 的 18 个 md 快照（含 MEMORY.md） | 记忆归类整理前的回滚点；拷回原路径即还原 |
| graphify-out-临时残留_20261222 | 3 项 | 31MB | `graph.json.degraded-1453`（误跑 `--code-only` 的降级图）、`merged-view\`（聚类工作目录）、`archive-increment\`（探测残留） | 2026-12-22 清理 graphify-out 临时残留前的回滚点；均为可重建件 |
| cc-haha-memory_20261222 | 22 | 0.06MB | `E:\cc-haha\projects\g--airenwu\memory\` 的 22 个 md 快照（含 MEMORY.md） | 2026-12-22 记忆纠偏前的回滚点；拷回原路径即还原 |
| cc-haha-memory_20261223 | 27 | 0.07MB | `E:\cc-haha\projects\g--airenwu\memory\` 的 27 个 md 快照（含 MEMORY.md） | 2026-12-23 归档前备份（桌面黑闪与DeskBox全黑排查）；拷回原路径即还原 |
| cc-haha-memory_20261224 | 29 | 0.07MB | `E:\cc-haha\projects\g--airenwu\memory\` 的 29 个 md 快照（含 MEMORY.md） | 2026-12-24 归档前备份（归档整理性能优化与入口统一）；拷回原路径即还原 |

## 备注

- 手册现用实体在 `G:\AIrenwu\本地AI使用手册`（2026-11-16 从 E 盘迁入）；本目录的手册备份是**迁入前**的旧快照，仅作回滚参考，不是活体。
- 体积大头：`Folia官方用户档案_20261202` ~119MB（已删缓存）、`_backup` 13.35MB；其余多数 < 0.5MB。`dsh-better-sidebar`、`Folia低功耗交接修复前` 两套已迁 H 盘。因 `archived-cleanup-20261115\node_modules` 是 Junction，统计全目录体积会穿透活体依赖，**不再给单一总量**。
- 2026-12-02 续作：新增 `Folia低功耗交接修复前_20261202`（63.1MB）与 `Folia官方用户档案_20261202`（248.9MB，4112 文件）；后者是候选版档案继承前的官方原件回滚点。
- 2026-11-30 整理动作：抖音 4 套严格子集快照压成 1 个 zip 并删原目录（`03_备份` 由 25 项减到 21 项）；根目录 `_tmp\` 两个配置备份并入 `配置备份_20261126\`。
- 2026-12-06 新增：`注册表备份\HKCU_Run_backup_20261206.reg`（用户自启项完整备份，回滚电源/自启调优用）、`WallpaperEngine_config_20261206.json`（壁纸画质调整前的原配置，复制回 `F:\SteamLibrary\steamapps\common\wallpaper_engine\config.json` 即还原）。
