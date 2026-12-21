---
title: "真实数据库测试必须显式加载env并强制隔离test库"
date: 2026-12-21
domain: backend
category: 测试与质量
status: verified
severity: high
stack: [MySQL 8.0, Node.js 26, Vitest 5, mysql2, dotenv]
tags: [集成测试, mysql, vitest, 环境变量, 数据安全, 假库差异]
---

# 问题：真实数据库测试必须显式加载 `.env` 并在代码层强制隔离 `*_test` 库

> `verified`：音乐平台服务端作业集成测试中复现、修复并验证（2026-12-20~21）。

## 一句话结论

集成测试入口必须自己 `import 'dotenv/config'`，并在测试文件顶部强制「测试库名以 `_test` 结尾且不等于业务库」，否则要么测试静默 skip 被误当通过，要么清库脚本可能指向正式库；同时假库单测通过不代表真实 MySQL 行为正确。

## 触发条件与影响

- 项目或功能：音乐平台服务端作业 `tests/integration.test.js`（`RUN_MYSQL_TESTS=1` 门控的真实 MySQL/HTTP 集成测试）。
- 环境与版本：Node v26.13.1、Vitest 5.1.2、mysql2、dotenv；MySQL 8.0.45。
- 触发条件：①测试文件未加载 `.env`，靠 `npm run db:setup` 等其他脚本加载过的进程环境侥幸工作；②用户把 `MYSQL_TEST_DATABASE` 配成正式库名或与业务库同名；③用内存假库做单测判定真实 SQL 行为。
- 影响范围：集成测试全部 skip（`97 项里 2 项跳过`被误读为通过）；或 `TRUNCATE` 误清正式库数据；真实缺陷（如 `ON DUPLICATE KEY UPDATE` 的 `affectedRows` 语义）漏网。

## 复现步骤

1. 前置条件：`.env` 已配置 MySQL 凭据，`RUN_MYSQL_TESTS=1`。
2. 操作或命令：`npm test`。
3. 预期结果：真实 MySQL 集成测试执行并通过。
4. 实际结果：修复前测试文件因 `process.env.MYSQL_PASSWORD` 未定义而整体 `describe.skip`，报告显示「95 通过 / 2 跳过」；另发现重复收藏在真实 MySQL 返回 201（假库单测却通过）。

## 证据

- 修复前 `npm test -- --reporter=verbose`：`tests/integration.test.js > 真实 MySQL 与 HTTP 音频闭环` 两条用例显示为 skip（↓）。
- 修复后首次真实运行捕获两个真缺陷：①重复收藏 `expected 201 to be 200`；②`bytes=0-1,4-5` 多区间旧实现返回 416（RFC 应忽略返回 200）——均只有真实 MySQL/HTTP 才暴露。
- 修复后 `RUN_MYSQL_TESTS=1 npm run test:coverage`：9 文件 97 项全部通过、0 跳过；覆盖率语句 85.65%。
- 关联归档：`G:\AIrenwu\01_任务归档\2026-12-20_音乐平台服务端作业\01_报告\2026-12-20_音乐平台服务端作业.md`。凭据已脱敏。

## 根因分析

- 已确认的根因：①Vitest 每个 worker 独立进程，`npm run db:setup` 进程里加载的 `.env` 不会传给测试 worker，测试文件必须自行加载；②清库保护只写在 README 属于"文档级防护"，代码没有强制；③假库按开发者对 SQL 语义的理解实现，与 MySQL 实际返回不一致。
- 排除过的假设：不是 Vitest 配置问题（`exclude` 正常）；不是权限问题（同凭据 `db:setup` 成功）。
- 问题归属：本次修改引入（测试入口设计）＋ 工具语义差异（`affectedRows`）。

## 最小修复

1. `tests/integration.test.js` 顶部加 `import 'dotenv/config'`，测试代码自行获得数据库凭据。
2. 门控判定处加硬断言：`MYSQL_TEST_DATABASE` 必须以 `_test` 结尾，且不得等于 `MYSQL_DATABASE`，否则 `throw` 拒绝运行（不是 console.warn）。
3. 收藏幂等改 `INSERT IGNORE`，以 `affectedRows === 1` 判定首次创建，与真实 MySQL 语义一致。
4. `scripts/setup-database.js` 同步加「业务库与测试库不得同名」检查，两个入口都拦。

## 验证记录

- [x] 格式化或静态检查：ESLint 通过。
- [x] 类型检查或编译：不适用。
- [x] 单元、集成或端到端测试：真实 MySQL 集成 97/97 通过、0 跳过；假库单测同步更新并通过。
- [x] 构建：不适用。
- [x] 启动或手动回归：真实服务启动冒烟 `/health`、`/ready`、管理员登录 200。

## 可复用规则

- 写"真实数据库集成测试"时，测试文件第一行显式加载项目环境文件（`import 'dotenv/config'`），不要依赖其他 npm script 先跑过；并在 CI/报告里把 skip 数单列，`skip > 0` 不得写成"全部通过"。
- 任何会清库/重建数据的测试，门控处必须代码级断言目标库名匹配 `*_test` 且 ≠ 业务库；README 警告只是给人看的，不拦手滑。
- 假库单测只验证"业务逻辑形状"；凡涉及 SQL 特有语义（`affectedRows`、`ON DUPLICATE KEY`、隐式提交、`GROUP_CONCAT` 截断、隐式类型转换），必须有真实数据库集成用例兜底，两者不可互相替代。

## 适用范围与不适用范围

- 适用：Node/Vitest/Jest 的 MySQL/PostgreSQL 集成测试；任何含 TRUNCATE/重建表操作的测试引导。
- 不适用：纯内存假库单测（本身不连库）；只读查询类测试（不清库，但仍建议显式加载 env）。

## 剩余风险

- 若用户误把 `_test` 后缀库名用于正式用途，代码层防护失效；规则依赖库名约定，极端情况仍需人工确认。

## 关联

- 相关记录：[[02-后端/04-数据库与ORM/踩坑-普通账号导入带DEFINER的SQL令视图降级为select1占位假身|普通账号导入 DEFINER SQL 视图降级]]（同为"真实库行为与假设不一致"）、[[02-后端/08-测试与质量/README|测试与质量]]。
- 相关分类：[[02-后端/08-测试与质量/README|测试与质量]]、[[02-后端/04-数据库与ORM/README|数据库与 ORM]]。
- 相关代码、命令或文档：`G:\fullstack-code\全栈项目工程\music-server\tests\integration.test.js`、`scripts\setup-database.js`、`docs\testing.md`。
