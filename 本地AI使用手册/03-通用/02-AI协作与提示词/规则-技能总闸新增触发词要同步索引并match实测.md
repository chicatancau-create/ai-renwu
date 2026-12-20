---
title: "技能总闸新增触发词后要 router.py sync 并 match 实测"
date: 2026-12-19
domain: common
category: 03-通用/02-AI协作与提示词
status: verified
severity: medium
stack: [skill-router, Python]
tags: [技能路由, skill-router, 触发词, xd-authoring, 口语别名]
---

# 规则：让用户口语说法命中技能，改 TRIGGERS 后必须 sync 并用原话 match 实测

## 一句话结论

用户不记技能名、只用口语指代软件时（如把 XD 说成「XP 这个软件」），在 `D:\Skills\skill-router\router.py` 的 `TRIGGERS` 给对应技能加**短语**触发词，同步 `skill-router/SKILL.md` 与技能自身 description，再跑 `router.py sync` 重建 `catalog.json`/`CATALOG.md`，最后用用户原话的多种写法跑 `router.py match` 确认该技能排第一。

## 触发条件与影响

- 项目或功能：skill-router 技能总闸；`xd-authoring` 技能
- 环境与版本：本机 `D:\Skills\skill-router\router.py`（62 个技能，纯标准库）
- 触发条件：2026-12-19 用户原话「我不记得这个技能的名字……以后我只说让你用 XP 这个软件去做这个东西，你就通过那个技能总闸去启用这个技能」
- 影响范围：不加触发词时 `router.py match "用 XP 这个软件去做这个东西"` 无候选，Agent 不会想到启用 `xd-authoring`

## 复现步骤

1. 前置条件：`skill-router` 默认常驻；其余技能由总闸判定后直接读 `D:\Skills\<目录>\SKILL.md`
2. 操作或命令：
   - 在 `TRIGGERS["xd-authoring"]` 加 `用 xp`、`xp 这个软件`、`xp软件`、`用 xd`、`xd 这个软件`、`xd成品`、`xd 文件`、`做xd`、`改xd` 等短语
   - `python router.py sync`
   - `python router.py match "<用户原话>"`
3. 预期结果：`xd-authoring` 排第一并列出命中词
4. 实际结果：5 条测试句全部命中 `xd-authoring` 第一，得分 10.4 / 9.5 / 15.4 / 8.5 / 13.5

## 证据

- `router.py` 打分逻辑：任务原文 `norm`（NFKC + 小写）后，触发词按**子串**命中得 `3.0 + min(len,6)*0.3` 分，技能名命中 +6，token 重合 +0.35；噪声闸要求 ≥2 分且有触发词命中（或 ≥3 分）
- 修改后 `router.py sync` 输出 `synced 62 skills -> D:\Skills\skill-router\catalog.json / CATALOG.md`
- 实测命中：`用 XP 这个软件去做这个东西`（命中 `用 xp, xp 这个软件`）、`用XP软件帮我把这个改成成品`、`用 XD 这个软件做一个课件`、`帮我做个xd成品`、`把这个xd文件改成交互原型`
- 同步改动：`D:\Skills\skill-router\SKILL.md` 索引行写明「用户说用 XD / XP 这个软件做…时启用本技能」；`D:\Skills\xd-authoring\SKILL.md` 的 description 补同样说明

## 根因分析

- 已确认的根因：原触发词只有 `xd`、`adobe xd`、`原型`、`画板`、`交互跳转`、`课件xd`，用户口语的 XP 写法不在其中；触发词表改后不 `sync` 则 `catalog.json` 仍是旧内容
- 排除过的假设：不需要改匹配算法，也不需要常驻加载该技能
- 问题归属：配置缺口，非代码缺陷

## 最小修复

只改触发词与说明文字，不动匹配逻辑。刻意不加裸 `xp` 触发词——子串匹配会误命中 `export`、`expert`、`expense` 等英文词；改用 `用 xp`、`xp 这个软件`、`xp软件` 等短语。用户口语别名同时写进 `xd-authoring/SKILL.md` description，保证读到技能说明的 Agent 也知道 XP = XD。

## 验证记录

- [x] `router.py sync`：成功重建 `catalog.json` 与 `CATALOG.md`（62 skills）
- [x] `router.py match`：5 条用户原话变体全部把 `xd-authoring` 排第一
- [x] 未改匹配算法与常驻名单，其他技能触发词未动

## 可复用规则

1. 触发词是「任务原话归一化后的子串」，不是分词；中文口语短语整串写进去即可命中，带空格与不带空格两种写法都加。
2. 别加过短的裸英文 token（如 `xp`），会被英文单词子串误命中；用短语限定。
3. 改完 `TRIGGERS` 必须跑 `router.py sync`，否则 `catalog.json` / `CATALOG.md` 还是旧的。
4. 用用户原话的多种变体跑 `router.py match`，看排第一和「命中」列表，不要只看代码。
5. 同时更新 `skill-router/SKILL.md` 的精简索引行和技能自己的 description，覆盖没有 shell、只能读索引的 Agent。

## 适用范围与不适用范围

- 适用：本机 `D:\Skills\skill-router` 路由的技能触发词增改
- 不适用：其他路由系统；需要改打分权重或新增技能目录时按 `mode-creator` / `skill-creator` 流程

## 剩余风险

- 真实会话中 Agent 读到「用 XP 这个软件做…」后是否主动走总闸启用 `xd-authoring` 属模型行为，本次只实测了 `router.py match` 脚本命中，未做真实会话回归
- 用户口语「XP」若被识别成其他词（如 Windows XP），需靠上下文判断；短语触发词已覆盖常见「用 XP …」「XP 这个软件」说法

## 关联

- 相关记录：`规则-本机技能默认只开两个由总路由按需读取.md`
- 相关分类：02-AI协作与提示词
- 相关代码、命令或文档：`D:\Skills\skill-router\router.py`、`D:\Skills\skill-router\SKILL.md`、`D:\Skills\xd-authoring\SKILL.md`；`G:\AIrenwu\01_任务归档\2026-12-19_XD目录归类与技能路由\01_报告\2026-12-19_XD目录归类与技能路由.md`
