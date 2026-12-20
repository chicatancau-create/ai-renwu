---
title: "批量路径替换 token 前界未排除连字符，误伤 validation-tools 类外部路径"
date: 2026-12-16
domain: common
category: "工程规范与安全"
status: verified
severity: medium
stack: [Python, PowerShell, Windows]
tags: [路径替换, 批量替换, 正则边界, 回归检查]
---

# 问题：批量路径替换 token 前界未排除连字符，误伤 validation-tools 类外部路径

## 一句话结论

批量改目录名时，替换规则的前界必须同时排除 `-`（以及 `.`、字母数字、下划线等），否则 `C:/carbon/validation-tools/...`、`tools/nginx-access.log` 这类带连字符的外部路径会被当成 `tools/` 顶层路径误改；同时不能只靠旧 token 扫描验收，必须做路径存在性回归。

## 触发条件与影响

- 项目或功能：`G:\工程师教学方案` 顶层目录改名后的全量文本引用同步
- 环境与版本：Windows 11，Python 3 替换脚本，PowerShell `Rename-Item`
- 触发条件：用正则 `(?<![A-Za-z0-9_])tools/` 之类前界做 token 替换
- 影响范围：`工具脚本/验证/{nginx.conf,configure_t37.py,validate_audit.py,mysql.ini}` 共 9 处外部路径被改坏；另外 4 个审计脚本因 `BASE`/`ROOT` 末尾无斜杠、`gen_sets.py` 等用分开字符串参数而漏替换。

## 复现步骤

1. 前置条件：文本中出现 `C:/carbon/validation-tools/nginx-access.log`
2. 操作：用前界只排除 `[A-Za-z0-9_]` 的规则把 `tools/` 替换为 `工具脚本/`
3. 预期：外部路径 `validation-tools/...` 保持不变
4. 实际：得到 `C:/carbon/validation-工具脚本/部署-access.log`（`tools/nginx` 也被二次命中）

## 证据

- `工具脚本/验证/nginx.conf:6-7,10,20,28` 与 `configure_t37.py`、`validate_audit.py`、`mysql.ini` 被误改的路径；修复后恢复为 `C:/carbon/validation-tools/...` 与 `nginx-access.log`/`nginx-error.log`。
- `工具脚本/脚本/gen_sets.py:15-17` 的 `os.path.join(BASE, "tools", "task-data")`、`ROOT / 'learn' / 'set-05'`、`BASE = r'...\projects'`（无尾斜杠）均未被 token 规则命中。
- 修复后扫描：活跃文本约 5805 文件旧顶层 token 0 处；绝对路径 589 查 9 条、相对 1819 查 83 条、md 链接 1045 查 6 条，剩余均为说明性/占位/新建文件等非断链。

## 根因分析

- 已确认的根因：替换正则前界未排除 `-`，导致 `validation-tools/` 里的 `tools/`、`tools/nginx-access.log` 里的 `tools/nginx` 被命中；另批量替换只覆盖连续路径字符串，覆盖不了拆成多个字符串字面量或省略分隔符的路径。
- 排除过的假设：不是文件编码问题；不是替换顺序导致（单独验证前界即复现）。
- 问题归属：本次修改引入。

## 最小修复

修正替换规则前界（排除 `-`、`.` 等）并恢复被误改的 4 个验证配置文件；逐个修正 `gen_sets.py`、`fix_set5_aliases.py`、`audit_structure.py`、`_audit_deep.py`、`_audit_static.py`、`_audit_static_34.py` 等脚本常量；`gen_sets.py` 导入实测 `WORK/CARD/OUT` 均存在。未改业务逻辑。

## 验证记录

- [x] 格式化或静态检查：Python `py_compile` 活跃 `.py` 0 错误
- [ ] 类型检查或编译：不适用（脚本项目）
- [ ] 单元、集成或端到端测试：无自动化测试
- [x] 构建：不适用（仅改脚本/配置/文档）
- [x] 启动或手动回归：`gen_sets` 路径常量存在性检查通过；全量路径存在性扫描通过（见证据）

## 可复用规则

- 批量改路径时，token 前界用 `(?<![A-Za-z0-9_.\-])` 或等价集合，别漏掉 `-`；长路径优先，避免短规则二次命中新串尾部（如 `教学资料/教学/03-教学资料/教学/03-教学资料/...`）。
- 目录改名后至少做四件套回归：①旧 token 扫描（含引号内独立字符串 `"tools"`、`'course'` 等）；②绝对/根相对路径存在性扫描（归一化双反斜杠、去 `:行号`、跳过占位符）；③Markdown 相对链接检查；④`py_compile`。
- 不能只看“旧 token 清零”；被误改的新路径同样要跑存在性检查。

## 适用范围与不适用范围

- 适用：批量目录改名/搬迁后的文本引用同步、脚本常量修正。
- 不适用：历史证据/归档正文中明确记录当时路径的引用（不应改写）；二进制文件内部路径。

## 剩余风险

未发现已知剩余风险；历史报告中的已删除文档/提案名等说明性引用有意保留。

## 关联

- 相关记录：[[规则-批量搬迁先patch引用后搬与证据快照排除]]、[[踩坑-Bash内联Python中文正则多层转义漏匹配且反斜杠加中文被吃成BEL]]
- 相关分类：[[03-通用/04-工程规范与安全/README|工程规范与安全]]
- 相关代码、命令或文档：`G:\工程师教学方案\工具脚本\验证\`、`G:\工程师教学方案\工具脚本\脚本\gen_sets.py`、`G:\AIrenwu\01_任务归档\2026-12-16_双碳教学工程架构迁移与视觉对齐\01_报告\2026-12-16_双碳教学工程架构迁移与视觉对齐.md` 第 6–7 节
