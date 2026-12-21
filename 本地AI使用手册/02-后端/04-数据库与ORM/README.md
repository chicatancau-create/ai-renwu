# 数据库与 ORM

适合记录表结构、索引、迁移、事务、锁、查询、ORM 映射和数据一致性问题。

## 记录

- [踩坑-代码注释里的表名不可信唯一真源是建表脚本](踩坑-代码注释里的表名不可信唯一真源是建表脚本.md) —— `verified` / high。代码生成器写进 Java 注释与 Mapper 注释里的表名与 `carbon.sql` 不一致（`scm_purchase_*`→`scm_purchasing_*`、`pm_*`→`procurement_*`、`wms_inventory_details`→`wms_material_inventory_details` 等 15 组），照抄必报 `Table doesn't exist`。给出「建表脚本才是唯一真源」的核对口径与批量纠错时的踩坑说明拦截规则。
- [踩坑-普通账号导入带DEFINER的SQL令视图降级为select1占位假身](踩坑-普通账号导入带DEFINER的SQL令视图降级为select1占位假身.md) —— `verified` / high。用无 SUPER/SET_USER_ID 的普通账号导入带 `DEFINER=root@localhost` 的官方 `carbon.sql`，视图段报 `Access denied`，14 视图里 13 个被静默建成 `select 1` 占位假身，走视图的大屏/报表接口全空。判据＝`view_definition LIKE 'select 1%'` 计数须为 0；修法＝用 root 导入，或导入后跑 `_rebuild_views.sql` 重建。
- [经验-MyBatis多表查询四件套与加一列四步-双碳若依](经验-MyBatis多表查询四件套与加一列四步-双碳若依.md) —— `needs-review` / low。本项目关了驼峰自动转换（`mapUnderscoreToCamelCase` 被注释），多表查询必须「SQL 出列 `as` → `resultMap` 声明 → Vo 有字段 → 前端有列」四件套齐全，缺一环即接口 200、字段全空、不报错。含 `left join` 保左表、同表两次 join 换别名、子表 `sub_` 前缀 + `<collection notNullColumn>` 三条硬点与"加一列"四步。2026-12-19 静态核对，未做运行时 A/B。
- [踩坑-PowerShell里直接粘贴SQL不执行须走mysql客户端](踩坑-PowerShell里直接粘贴SQL不执行须走mysql客户端.md) —— `verified` / medium。`CREATE DATABASE`/`GRANT` 粘进 PowerShell 报 `not recognized`/`ParserError`（shell 不解析 SQL，`'@'` 还触发 here-string 错误）；给用户 SQL 时要同时给一行 `mysql.exe -u <管理员> -p -e "<SQL>"` 调用。另记应用初始化脚本遇 `ER_DBACCESS_DENIED_ERROR 1044` 应停下并输出最小授权 SQL，不静默重试不换凭据。2026-12-21 音乐平台作业实测。
