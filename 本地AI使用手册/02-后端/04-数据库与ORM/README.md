# 数据库与 ORM

适合记录表结构、索引、迁移、事务、锁、查询、ORM 映射和数据一致性问题。

## 记录

- [踩坑-代码注释里的表名不可信唯一真源是建表脚本](踩坑-代码注释里的表名不可信唯一真源是建表脚本.md) —— `verified` / high。代码生成器写进 Java 注释与 Mapper 注释里的表名与 `carbon.sql` 不一致（`scm_purchase_*`→`scm_purchasing_*`、`pm_*`→`procurement_*`、`wms_inventory_details`→`wms_material_inventory_details` 等 15 组），照抄必报 `Table doesn't exist`。给出「建表脚本才是唯一真源」的核对口径与批量纠错时的踩坑说明拦截规则。
- [踩坑-普通账号导入带DEFINER的SQL令视图降级为select1占位假身](踩坑-普通账号导入带DEFINER的SQL令视图降级为select1占位假身.md) —— `verified` / high。用无 SUPER/SET_USER_ID 的普通账号导入带 `DEFINER=root@localhost` 的官方 `carbon.sql`，视图段报 `Access denied`，14 视图里 13 个被静默建成 `select 1` 占位假身，走视图的大屏/报表接口全空。判据＝`view_definition LIKE 'select 1%'` 计数须为 0；修法＝用 root 导入，或导入后跑 `_rebuild_views.sql` 重建。
