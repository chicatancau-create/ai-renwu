---
title: "PowerShell里直接粘贴SQL不执行须走mysql客户端"
date: 2026-12-21
domain: backend
category: 数据库与ORM
status: verified
severity: medium
stack: [MySQL 8.0, Windows PowerShell 7, Node.js mysql2]
tags: [mysql, sql, powershell, 客户端, 授权, 归档提示词]
---

# 问题：PowerShell 里直接粘贴 SQL 不执行，MySQL 建库授权必须走 mysql 客户端

> `verified`：复现、定位、修复与验证均已在音乐平台服务端作业（2026-12-20~21）完成。

## 一句话结论

`CREATE DATABASE`、`GRANT` 这类 SQL 直接粘进 PowerShell 会被当 PowerShell 命令解析而报错；必须经本机 `mysql.exe`（或 Node 驱动）交给 MySQL 执行，且应用初始化脚本应校验数据库可写权限而不是假定账号具备建库权。

## 触发条件与影响

- 项目或功能：音乐平台服务端作业（Node.js + Fastify + MySQL，`npm run db:setup` 初始化空库）。
- 环境与版本：Windows 11 + PowerShell 7；MySQL 8.0.45（`C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe`）；Node v26。
- 触发条件：把给用户的多行 SQL（`CREATE DATABASE ...; GRANT ...;`）直接粘贴到 PowerShell 提示符执行。
- 影响范围：数据库初始化被阻塞；用户端看到大量 `not recognized` / `ParserError` 报错，误以为数据库损坏。

## 复现步骤

1. 前置条件：本机 MySQL 运行中，PowerShell 会话已打开。
2. 操作或命令：直接粘贴 `CREATE DATABASE IF NOT EXISTS music_app ...` 多行 SQL。
3. 预期结果：数据库被创建并授权。
4. 实际结果：`CREATE: The term 'CREATE' is not recognized...`、`ParserError: No characters are allowed after a here-string header...`，SQL 未执行。

## 证据

- PowerShell 报错截图（用户回传）：`CHARACTER`、`CREATE` 均报 `not recognized`；`GRANT ... TO 'xxx'@'localhost';` 报 here-string `ParserError`。
- 同一轮改用 `& 'C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe' -u <管理员账号> -p -e "...SQL..."` 执行后成功。
- 应用侧连接证据：`mysql2` 连接报 `ER_DBACCESS_DENIED_ERROR (1044) Access denied ... to database 'music_app'`；`SHOW GRANTS FOR CURRENT_USER()` 仅见 `USAGE ON *.*` 与既有业务库 `ALL PRIVILEGES`，确认是权限问题而非客户端问题。凭据已脱敏。
- 关联归档：`G:\AIrenwu\01_任务归档\2026-12-20_音乐平台服务端作业\01_报告\2026-12-20_音乐平台服务端作业.md`。

## 根因分析

- 已确认的根因：两个独立问题叠加——① PowerShell 是 shell，不解析 SQL；含单引号 `'@'` 的 `GRANT` 还会触发 here-string 解析错误。② 应用使用的 MySQL 账号只有既有业务库权限，无 `music_app` 建库权，`CREATE DATABASE IF NOT EXISTS` 也被拒。
- 排除过的假设：不是 mysql.exe 不存在（Glob 定位成功）；不是密码错误（同账号连既有库成功）；不是 SQL 语法错（同一 SQL 经 mysql.exe 执行成功）。
- 问题归属：环境或依赖（工具边界）＋ 交付物假设过强（初始化脚本默认账号可建库）。

## 最小修复

1. 对用户：给出单行 `mysql.exe -u <管理员> -p -e "SQL1; SQL2; ..."` 让 SQL 全部交给 MySQL 执行（交互输密码，不落聊天记录）。
2. 对脚本：`scripts/setup-database.js` 失败时报错原文保留（`ER_DBACCESS_DENIED_ERROR`），引导用管理员建库授权后再跑，不在脚本里静默重试或换凭据。

## 验证记录

- [x] 格式化或静态检查：不适用（无代码改动，命令级修复）。
- [x] 类型检查或编译：不适用。
- [x] 单元、集成或端到端测试：授权后 `npm run db:setup` 成功——`music_app`、`music_app_test` 各建 10 张表。
- [x] 构建：不适用。
- [x] 启动或手动回归：`RUN_MYSQL_TESTS=1 npm run test:coverage` 97/97 通过；真实服务 `/ready` ready。

## 可复用规则

- 下次要给用户一段 SQL 时，**默认同时给出可复制的一行 `mysql.exe -u <账号> -p -e "<SQL>"` 调用**，而不是只给 SQL 正文；提示密码交互输入。适用条件：Windows 本机、用户可直接打开终端；例外：用户已明确在 MySQL 客户端/图形工具内操作时只给 SQL 即可。
- 初始化脚本执行前，先判断「账号能否建库/写库」：连接失败为权限类错误（1044/1045）时，**停止并输出需要管理员执行的最小授权 SQL**，不要尝试其他项目凭据或静默降级。
- 判断「SQL 没执行」还是「SQL 执行了但被拒」：PowerShell 解析错误是语法层（`not recognized`/`ParserError`），MySQL 错误带 `ER_` 错误码与 `sqlMessage`；两类报错不要混为同一问题。

## 适用范围与不适用范围

- 适用：Windows PowerShell/CMD 里执行 MySQL DDL/DCL；Node/Python 应用初始化数据库的权限校验与报错引导。
- 不适用：已在 mysql 交互客户端、MySQL Workbench、phpMyAdmin 内执行 SQL 的场景；Linux bash（bash 里单引号规则不同，但「shell 不解析 SQL」同理）。

## 剩余风险

- `mysql.exe` 路径随安装方式不同而变化（本机为 `C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe`），规则只约束「走客户端」，不写死路径。

## 关联

- 相关记录：[[02-后端/04-数据库与ORM/踩坑-普通账号导入带DEFINER的SQL令视图降级为select1占位假身|普通账号导入带 DEFINER 的 SQL 令视图降级]]（同为「账号权限决定导入行为」）、[[02-后端/10-部署与运维/经验-双碳GZ031竞赛端口口径与Nginx三站部署速查|双碳部署速查]]（竞赛 root 固定弱密码口径背景，本报告不记录具体值）。
- 相关分类：[[02-后端/04-数据库与ORM/README|数据库与 ORM]]、[[03-通用/04-工程规范与安全/README|工程规范与安全]]。
- 相关代码、命令或文档：`G:\fullstack-code\全栈项目工程\music-server\scripts\setup-database.js`、`database\音乐软件数据库.sql`、归档报告 `01_报告\2026-12-20_音乐平台服务端作业.md`。
