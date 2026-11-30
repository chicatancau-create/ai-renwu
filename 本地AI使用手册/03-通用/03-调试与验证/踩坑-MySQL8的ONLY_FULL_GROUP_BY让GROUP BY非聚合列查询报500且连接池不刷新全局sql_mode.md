---
title: "踩坑-MySQL8的ONLY_FULL_GROUP_BY让GROUP BY非聚合列查询报500且连接池不刷新全局sql_mode"
date: 2026-11-28
domain: backend
category: 03-通用/03-调试与验证
status: verified
severity: medium
stack: ["MySQL 8.0.45", "Spring Boot 2.2.12", "Druid 连接池", "MyBatis", "Windows 11"]
tags: ["ONLY_FULL_GROUP_BY", "sql_mode", "GROUP BY", "MySQL8", "SQLSyntaxErrorException", "连接池", "my.ini", "RuoYi"]
---

# 踩坑：MySQL 8 的 ONLY_FULL_GROUP_BY 让 GROUP BY 非聚合列查询直接 500，且改全局 sql_mode 对已建连接池无效

> `verified`：2026-11-28 定位、修复、复核通过。修复前两个报表接口必报 500，修复后同一批请求返回 200 且数据正确。

## 一句话结论

接口 500 且错误里有 `Expression #N of SELECT list is not in GROUP BY clause ... which is not functionally dependent on columns in GROUP BY clause; this is incompatible with sql_mode=only_full_group_by` 时，**根因是 MySQL 8 默认开 `ONLY_FULL_GROUP_BY`，而 SQL 写了 `SELECT a,b,c,... FROM t GROUP BY a`（SELECT 带大量非聚合列）**。工作量大头不在改 SQL 而在**改法选择**：`SET GLOBAL sql_mode=...` 只能影响**之后新建**的会话，Druid 连接池里已有的连接不会刷新，接口照样报错；**真正生效要改 `my.ini` 的 `sql-mode` 后重启 MySQL 服务**，让池里连接全部重建。

## 触发条件与影响

- 项目或功能：RuoYi 风格 Spring Boot 后台，报表查询（`v_*` 视图 + MyBatis `GROUP BY` 按物料/设备聚合）
- 环境与版本：MySQL 8.0.45（Windows 服务 `MySQL80`）、Spring Boot 2.2.12、Druid `initialSize:5 minIdle:10 maxActive:20`、MyBatis XML 映射
- 触发条件：MySQL 8 默认 `sql_mode` 含 `ONLY_FULL_GROUP_BY`，且 Mapper XML 里写了聚合但 SELECT 列出未聚合字段
- 影响范围：只有走该 SQL 的接口 500（本例 `/carbonReport/productPowerReport/list`、`/carbonReport/equipmentPowerReport/list`），其余接口完全正常——很容易误判成「某个模块坏了」而不是「数据库模式设置」

## 复现步骤

1. 前置条件：MySQL 8 默认安装（未改过 `my.ini`），`select @@sql_mode` 含 `ONLY_FULL_GROUP_BY`
2. 操作或命令：Mapper XML 里写 `select plan_id, material_id, material_name, ... FROM v_mes_product_power_detail GROUP BY material_id`（20+ 非聚合列），调用对应接口
3. 预期结果：返回分页数据
4. 实际结果：HTTP 200 但响应体 `{"code":500,"msg":"..."}`，日志里
   `### Error querying database. Cause: java.sql.SQLSyntaxErrorException: Expression #1 of SELECT list is not in GROUP BY clause and contains nonaggregated column 'carbon.v_mes_product_power_detail.plan_id' which is not functionally dependent on columns in GROUP BY clause; this is incompatible with sql_mode=only_full_group_by`

## 证据

- `select @@sql_mode;` 原始值：
  `ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION`
- 出错映射文件：`carbon\neu-carbon-mapper\target\classes\mapper\carbonReport\VMesProductPowerDetailMapper.xml`
- 失败尝试的证据链：`SET GLOBAL sql_mode='STRICT_TRANS_TABLES,...'`（去掉 `ONLY_FULL_GROUP_BY`）后，**新开的 mysql 会话里 `@@sql_mode` 已无该项，但后端接口仍报同样的错**；`information_schema.processlist` 里能看到 5 条 `zhoumo@localhost` / `db=carbon` / `Command=Sleep` 的连接还没释放；`KILL` 掉这 5 条后仍报错——因为连接池立刻重建，且被 KILL 的旧会话其 `sql_mode` 仍是会话创建时的快照
- 修复后：`/carbonReport/productPowerReport/list?pageNum=1&pageSize=5` → `code=200, total=31`；`/carbonReport/equipmentPowerReport/list` → `code=200, total=33`

## 根因分析

- 已确认的根因：`sql_mode` 里的 `ONLY_FULL_GROUP_BY` 是 **会话级快照**：连接建立时从全局值复制一份，之后 `SET GLOBAL` 改的只是「以后新建连接的默认值」，池里的长连接（Druid `initialSize:5`、`minIdle:10`）到超时前一直带着旧值。所以「改全局 + 不重启」= 无效
- 排除过的假设：
  - 「SQL 写法本身有问题」——不是。该 SQL 在 MySQL 5.7 语义下能跑（`ONLY_FULL_GROUP_BY` 是 5.7 起默认开启、8.0 更严格）。同一份代码在关掉该项后立刻返回正确数据，证明数据与索引没问题
  - 「改了但没生效」——不是没生效，`SELECT @@global.sql_mode` 确实变了；是**连接池不跟着变**
  - 「KILL 掉旧连接就够」——不够，池会立刻重建新连接，而如果全局值已改，新连接本该是对的……本例中 `KILL` 后仍报错，说明当时改的 `SET GLOBAL` 与实际新建连接使用的值仍有偏差（另一种常见情形：应用连的不是同一个 `my.ini` 实例 / 多个 MySQL 实例抢 3306）
- 问题归属：环境或依赖（MySQL 8 默认值与 MySQL 5.7 时代的代码不匹配），非本次修改引入

## 最小修复

改配置文件 + 重启服务（**不要只 `SET GLOBAL`**）：

1. 备份：`C:\ProgramData\MySQL\MySQL Server 8.0\my.ini` → `my.ini.bak-20261128`
2. 编辑 `my.ini` 第 113 行，把
   `sql-mode="ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION"`
   改为
   `sql-mode="STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION"`
   （**只去掉 `ONLY_FULL_GROUP_BY`，其余保留**）
3. 重启服务：`Restart-Service MySQL80 -Force`
   - 坑：非提权会话执行会报 `Restart-Service: Service 'MySQL80 (MySQL80)' cannot be stopped due to the following error: Cannot open 'MySQL80' service on computer '.'`，**但服务其实已经重启成功了**。别被这行吓住，用 `Get-Service MySQL80` + `SELECT @@global.sql_mode` 复核
   - 坑：`C:\ProgramData\MySQL\...\my.ini` 直接写会 `permission denied`，需提权写（`Start-Process powershell -Verb RunAs -Wait`）

影响面：只改数据库模式设置，不动表结构、不动 SQL、不动接口。

替代方案（更干净的长期解，但工作量大）：把 SQL 改成符合 `ONLY_FULL_GROUP_BY` 的写法——`GROUP BY` 列出所有非聚合列，或先用 `MAX()/ANY_VALUE()` 包住非聚合列，或改成子查询取每组代表行。**如果这份 SQL 属于参赛/交付的第三方框架代码不该动，就改库配置**。

## 验证记录

- [x] 格式化或静态检查：`my.ini` 写入后用 `type` 复核该行内容
- [x] 类型检查或编译：不涉及
- [x] 单元、集成或端到端测试：两个原本 500 的接口均返回 200，`total=31` / `total=33`
- [x] 构建：不涉及
- [x] 启动或手动回归：重启后 `Get-Service MySQL80` = `Running`；`SELECT @@global.sql_mode` 已无 `ONLY_FULL_GROUP_BY`；其余接口（登录、列表、报表）全部回归 200

## 可复用规则

1. **看到 `only_full_group_by` 报错，先判断改 SQL 还是改库**：SQL 是自家代码 → 改 SQL（`ANY_VALUE()` 或补齐 GROUP BY）；SQL 是交付/考题里的既有框架 → 改库配置（去掉该项），别动人家源码。
2. **改 `sql_mode` 只有重启服务才可靠**：`SET GLOBAL` 只对新建会话生效，长连接池（Druid/HikariCP）里的连接不刷新。`KILL` 连接也不保证成功（池会重建，且重建时机不受你控制）。
3. **`Restart-Service` 报 "Cannot open ... on computer '.'" 不等于没重启**：非提权会话常见，必须用 `Get-Service` + 查实际生效值二次确认，别据此判断失败再重复折腾。
4. **`my.ini` 在 ProgramData 下，写它要提权**：普通会话 edit/write 会 `permission denied`，改用提权 PowerShell 写。
5. **动手前备份 `my.ini`**（带日期后缀），改完重启才能回滚。
6. **端口 3306 上可能有多个 MySQL 实例**（本机除 MySQL80 还有 phpStudy 的 5.7）：确认改的是**真正在服务那个实例**的 `my.ini`，否则改了别的实例白忙。

## 适用范围与不适用范围

- 适用：MySQL 5.7/8.x 上任何「接口 500 + 日志含 `only_full_group_by`」的场景；尤其适合接手旧代码（5.x 早期写法）跑在新版 MySQL 上的迁移/比赛环境
- 不适用：报错是 `Expression #N of ORDER BY ...` 等其他 `sql_mode` 项引起的；或 SQL 里确实有语法错误（本例第一次排查时也遇到过另一处 `left join` 缺右表导致的 `SQLSyntaxErrorException near ') tmp_count'`，与 `sql_mode` 无关）

## 剩余风险

- 去掉 `ONLY_FULL_GROUP_BY` 会让「GROUP BY 后取到的非聚合列值来自哪一行」变成不确定行为（MySQL 实际取该组第一行，通常稳定但无保证）。若业务依赖「取最新那条」，这个方案会静默给出旧数据，需要额外验证或改 SQL
- 比赛/交付机若是**全新安装 MySQL**，默认必定含 `ONLY_FULL_GROUP_BY`，同一个坑会重踩——交付说明里要写一句「初始化数据库后需确认 `sql_mode`」，或干脆把 SQL 改成合规写法
- 多实例共存时，重启的实例与实际被连接的实例可能不一致，需按端口核对

## 关联

- 相关记录：[[踩坑-MySQL8重启后JDBC首连报PublicKeyRetrievalNotAllowed须allowPublicKeyRetrieval]]（同属 MySQL 8 默认值与旧代码不匹配这一类）
- 相关分类：`02-后端`、`03-通用/03-调试与验证`
- 相关代码、命令或文档：
  - 映射文件 `carbon\neu-carbon-mapper\src\main\resources\mapper\carbonReport\VMesProductPowerDetailMapper.xml`
  - 控制器 `carbon\neu-carbon-report\src\main\java\com\neu\carbon\report\controller\VMesProductPowerDetailController.java`
  - 连接池配置 `carbon\neu-admin\src\main\resources\application-druid.yml`
  - 配置文件 `C:\ProgramData\MySQL\MySQL Server 8.0\my.ini`（第 113 行）
