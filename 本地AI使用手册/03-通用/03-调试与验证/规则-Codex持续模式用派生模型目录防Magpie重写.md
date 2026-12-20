---
title: "Codex 持续模式写在「派生模型目录」里才不被 Magpie 重写覆盖"
date: 2026-12-14
domain: common
category: 03-通用/03-调试与验证
status: verified
severity: medium
stack: [Codex CLI 0.177.4, Magpie, Python, Windows 计划任务]
tags: [Codex, persistent, Fast, 模型目录, 派生目录, 生成物]
---

# 问题：给 Codex 补的 Persistent（∞）/Fast 档位，一重启 / 一切模型 / 一改分组就消失

## 一句话结论

**别往 Magpie 的生成物里改档位。** `magpie-models.json` 归 Magpie 所有，它启动、刷新模型列表、增删分组、切换模型时整份重写；
把 Persistent / Fast 写进去，等于把用户偏好寄存在别人的临时产物上。
正解是新建派生目录（本文用 `CODEX_HOME/persistent-mode/models.json`），
让 `config.toml` 的 `model_catalog_json` 指过去，每次改完分组按源目录**全量重建**派生目录。
派生目录不是「一次性脚本产物」，它必须配上同步入口或常驻检查，否则照样会落后于源目录。

## 触发条件与影响

- 环境与版本：Windows 11 + `codex-cli 0.177.4`；`CODEX_HOME` 被改到非默认盘；
  Magpie 本地网关在环回端口提供模型，Codex 通过 `model_catalog_json` 读它生成的目录。
- 触发条件：模型目录由上游工具（Magpie）生成，而用户想让每个模型默认带非原生档位（Persistent / Fast）。
- 影响范围：新建会话默认档位丢失、推理模板与时间预算缺失；表现为「设置过又没了」，且每次消失都要人工再补一次。

## 复现步骤

1. 前置条件：源目录 `magpie-models.json` 存在，`config.toml` 里 `model_catalog_json = "magpie-models.json"`。
2. 操作：直接在该文件里给每个模型补 `supported_reasoning_levels` 的 persistent 档与 `model_messages.persistent_*`。
3. 预期结果：重启 Codex 后档位仍在。
4. 实际结果：Magpie 启动 / 刷新模型 / 增删分组 / 切模型后文件被整份重写，补的字段全部消失。

## 证据

- 源目录实测：163,538 字节 / 4 个模型，**没有任何一个**模型带 persistent；
  档位分布为 `group/...`（聚合分组）`low/high/max/ultra` 4 档，三条直连模型 `low/medium/high/xhigh/max/ultra` 6 档。
- 官方模板来源：`codex debug models --bundled` 输出 1,006,697 字节 / 15 个模型，
  其中**只有 `gpt-6.3-astra` 原生带 persistent**（`persistent_instructions` 5,472 字符、
  `persistent_turn_budget` 的 `budget_seconds=86400` / `refresh_interval_seconds=43200`），
  且它自己的 `default_reasoning_level` 是 `low` —— 说明「有 persistent 档」不等于「默认就是 persistent」，两者要分别补。
- 派生目录实测：190,170 字节 / 4 个模型，4/4 带 persistent，`default_reasoning_level=persistent`，
  `default_service_tier=priority`、`service_tiers` 含 `priority`（聚合分组另有 `ultrafast` 被原样保留）、`additional_speed_tiers` 含 `fast`。
- Codex 侧实读：`codex debug models` 读到 4/4 带 persistent，原有 low~ultra 档位与额外字段全部保留。
- config 净改动只有 2 行：`model_catalog_json`（指派生目录）+ `model_reasoning_effort`（persistent）；
  其余模型线路、base_url、上下文长度、压缩阈值、`[desktop] enabled-reasoning-efforts` 均未动。
- 隔离验收：沙箱副本 14/14（新增 1 个分组 / 连增到 8 个 / 删 1 个 / 改名 / 删空后重新添加 /
  整目录重排 / config 被覆盖后还原 / Codex 实读 / 原有档位保留 / API 零差异 / Fast 默认开启）；
  真实环境自检 18/18，退出码 0。

## 根因分析

- 已确认的根因：**文件所有权冲突**。`magpie-models.json` 是 Magpie 的生成物，
  生命周期由 Magpie 的启动、刷新、增删分组、切模型驱动，每次整份重写；
  而 Persistent / Fast 是用户的长期偏好。把偏好写进生成物，写入方每次都会把它抹掉。
- 排除过的假设：
  - 不是 Codex 不认这些字段（`codex debug models` 能从派生目录正确读出 4/4）；
  - 不是「Magpie 不提供某些分组导致模板缺失」（官方模板只来自 bundled 目录，与分组无关）；
  - 不是档位被 UI 覆盖（那是另一条：`model_reasoning_effort` 行被桌面端回写，见剩余风险）。
- 问题归属：环境/工具设计（第三方生成物不可作长期存储），非本次修改引入。

## 最小修复

1. 不动源文件；新建 `CODEX_HOME/persistent-mode/models.json`。
2. `config.toml` 只改两行：`model_catalog_json = "persistent-mode/models.json"`、`model_reasoning_effort = "persistent"`；
   改前备份 config 与源目录，并把原值记进安装清单供还原。
3. 每次同步都**全量重建**：模型集合、顺序、显示名完全跟随源目录；只对缺失项补字段，已有档位/字段一律不覆盖：
   - Persistent：补 `effort=persistent` 到 `supported_reasoning_levels` + `model_messages.persistent_instructions`
     + `model_messages.persistent_turn_budget`（预算/刷新间隔/模板）+ `default_reasoning_level=persistent`；
   - Fast：补 `service_tiers` 的 `{"id":"priority","name":"Fast"}`（自带描述保留）+ `additional_speed_tiers` 含 `fast`
     + `default_service_tier=priority`。
4. 模板从 `codex debug models --bundled` 里挑**原生带 persistent** 的模型现取现用并缓存，
   不写死模型名；缓存过期或取不到时退回本地兜底模板。
5. 「源目录为空」必须双判（合法 JSON + 空状态稳定若干秒）才认定用户真删光，
   否则会把「Magpie 正在写」误判成删除，把派生目录一起清空。
6. 原子写：临时文件 + 替换；文件被占用/正在写入时等待重试；记录运行状态与上次错误。

## 验证记录

- [x] 静态/格式：派生目录 4/4 条目结构合法，Codex 与 Python 两种解析器均通过。
- [x] 端到端（沙箱）：14/14，覆盖新增分组、连续新增、删除、改名、删空后重建、整目录重排、config 被覆盖、Fast 断言。
- [x] 端到端（真实环境）：`验收.ps1` 18/18，退出码 0。
- [x] 应用侧实读：`codex debug models` 读到 4/4 persistent + Fast。
- [x] 还原性：删掉派生目录后同步能按源目录重建；`uninstall` 能把 config 两行还原成安装前原值。
- [ ] 上游真实支持：**未验证**。本地只能证明「Codex 会按这个档位发请求」，上游是否真的执行 24 小时预算/加速档属另一回事。

## 可复用规则

**凡「上游工具会整份重写的生成物」，都不作为长期配置的落点。**
判据只有一句：问这个文件是谁写的、什么时候写。答案不是「我」就另建派生层，让配置指向派生层，并给派生层配一个同步入口。
同步规则固定为「以源目录为准全量重建 + 只补缺不改有」，这样增删改名/整目录重排都能自动跟随，也不必写死任何分组名、模型名或数量。
删空后要不要恢复，靠「合法 JSON + 空状态稳定 N 秒」双判，不能只看文件大小或条目数。

## 适用范围与不适用范围

- 适用：Codex + Magpie（或任何会重写 `model_catalog_json` 所指向文件的网关/客户端组合）；同类「生成物 vs 用户偏好」冲突。
- 不适用：模型目录由用户自己维护且无人重写；上游确实不认 `persistent` / `priority` 字段（补了也只是本地一份声明）。

## 剩余风险

- **桌面端会回写 config**：实测安装后 `model_reasoning_effort` 曾被改回 `high`（config 写盘时间与 Codex 桌面端启动时间接近，
  具体写入者未确证，应用内也不存在 persistent 相关设置项）。若采用「只在登录时修一次」的轻模式，
  这条漂移要等下次登录或手动同步才修；自检工具的 `integrity_issues` 会报 `config_effort`。
- 上游能力差异：`Fast`/`persistent` 在部分线路上可能被忽略或另计费用，本机未调真实上游验证。
- 官方模板字段若随 Codex 版本改名，缓存与补齐逻辑需重新核对（本次 0.177.4 有效）。

## 2026-12-15 更新：Magpie 新版原生带 persistent，派生目录可退场

- Magpie 0.1.6465 源码 `internal/provider/persistent.go` 的 `withPersistent` 会对「GPT-6.3 Astra 及以后家族 + 走 Responses」的模型自己追加 `persistent` 档（`internal/codexcat/codexcat.go` 另加 `clock` 工具；main 分支已补 `persistent_turn_budget`）。分组模型继承成员档位。
- 实测 Magpie 重写后的 `magpie-models.json`（8 模型）里 `group/gpt-command-execute`、`jinitaimei/gpt-6.3-astra` 自带 `persistent`（`model_messages` 为空）。所以 Magpie 重写目录/Codex 回写 config 后，∞ 仍会在——不再依赖派生目录。
- 因此本机已退场旧增强：注销计划任务 `CodexPersistentModeGuard`，备份并删除 `D:\DevCache\.codex\persistent-mode\`，config 保持 Magpie 原样（`magpie-models.json` + `high`），零后台零维护。程序仍在 `D:\AI任务\Codex持续模式\`，想要 8/8 全模型 + 完整预算可重跑 `install.ps1 -Light`。
- 代价：只有 astra 家族模型/含它的分组有 ∞，其余模型没有；没有 24h 持续指令/预算。

## 关联

- 相关记录：[[踩坑-PS5.1读UTF8无BOM大JSON误报文件损坏]]（同一套工具的自检脚本踩的坑）、
  [[踩坑-计划任务RestartCount对被强杀进程无效需重复触发器]]（同一套工具的守护进程自启动）
- 相关分类：[[03-通用/03-调试与验证/README|调试与验证]]
- 相关代码、命令或文档：`codex debug models --bundled`、`model_catalog_json`、`model_messages.persistent_turn_budget`、
  `service_tiers` / `additional_speed_tiers` / `default_service_tier`
