---
title: "MyBatis 多表查询四件套（left join / resultMap / where-if / collection）与「加一列」四步"
date: 2026-12-19
domain: backend
category: 数据库与ORM
status: needs-review
severity: low
stack: [Spring Boot, MyBatis, MySQL8, 若依, 双碳]
tags: [多表查询, resultMap, left-join, collection, 驼峰映射, 加一列, 教学带练]
---

# 经验：MyBatis 多表查询四件套与「加一列」四步

> `needs-review`：结论来自 2026-12-19 对工程的**静态核对**——配置文件逐项读、两份 Mapper XML 逐段读、Vo/实体字段逐个对；并已验证 `练习工程\作业冲刺\carbon` 与 `工具脚本\验证\四类攻略_自测\carbon` 的 `mybatis-config.xml`、`ScmSaleSupplierMapper.xml`、`ScmSaleOrderMapper.xml` 三份 SHA256 完全一致。**运行时 A/B 未做**（没有故意删 resultMap 复现字段为 null，也没有跑接口和浏览器）。补齐一次运行时复现即可转 `verified`。

## 一句话结论

这套工程（`com.zhonghui`，若依系）把 MyBatis 的驼峰自动转换**注释掉了**，所以多表查询必须「SQL 出列（重名列用 `as` 改别名）→ `resultMap` 声明列与 Java 字段的对应 → Vo/实体确实有该字段 → 前端表格确实有该列」四件套齐全。任何一环缺失，表现都是**接口 200、字段全空或页面空白、控制台一个字都不报**。

## 触发条件与影响

- 项目或功能：双碳 GZ031 作业冲刺管理端 `carbon-admin`（后端 `com.zhonghui`）的所有列表/详情多表查询；典型是综合 2 供应商审核、综合 3 销售订单（主从表）。
- 环境与版本：Spring Boot + MyBatis（若依）+ MySQL 8；后端 9090 口径；`mapUnderscoreToCamelCase` 关闭。
- 触发条件：新增或手改列表页要显示**关联表**的字段（申请人名、客户名、物料名），或详情页要带**明细行**。
- 影响范围：所有 join 查询的返回字段。漏映射不报错，所以容易被误判成"前端没渲染"或"数据库没数据"。

## 定位步骤（读代码的最短路径）

1. 前置条件：确认工程用的哪份配置——`carbon-admin\src\main\resources\mybatis\mybatis-config.xml`。
2. 看配置：`<setting name="mapUnderscoreToCamelCase" value="true"/>` 是否在 `<!-- -->` 里（本项目是被注释的）。
3. 看 SQL：`carbon-admin\src\main\resources\mapper\scm\ScmSaleSupplierMapper.xml` 第 39–53 行（两表 join 最小样板）与 `ScmSaleOrderMapper.xml` 第 29–31、47–49、71–81 行（`<sql>` 片段 + 主从 `<collection>`）。
4. 对映射：把 `SELECT` 里的每个 `as` 别名，逐个去 `resultMap` 的 `column` 里找；找不到的那一列，前端一定是空。

## 证据

- `mybatis-config.xml` 原文：`<!-- <setting name="mapUnderscoreToCamelCase" value="true"/> -->` —— 关闭驼峰自动转换。
- `application.yml`：`mybatis.mapperLocations: classpath*:mapper/**/*Mapper.xml`、`typeAliasesPackage: com.zhonghui.**.domain`；XML 放在 `carbon-admin\src\main\resources\mapper\scm\`。
- `ScmSaleSupplierMapper.xml`：`SELECT t1.*, t2.user_name applicant_name, t3.user_name approved_name FROM scm_purchasing_supplier t1 LEFT JOIN sys_user t2 ON t1.applicant_id = t2.user_id LEFT JOIN sys_user t3 ON t1.approved_id = t3.user_id`，后接 `<where>` 内 8 个 `<if>`。
- `ScmSaleOrderMapper.xml`：`<sql id="selectScmSaleOrderVo">` 抽公共 `select ... from scm_sale_order a`；列表再补 3 个 join（client/申请人/审批人）；详情 select 5 个 join（明细、客户、申请人、审批人、物料），明细列统一 `sub_` 前缀，`<collection property="scmSaleOrderItemList" notNullColumn="sub_id" resultMap="ScmSaleOrderItemResult"/>`，并用 `extends="ScmSaleOrderResult"` 复用表头映射。
- `ScmSaleOrderVo` 第 116 行有 `private List<ScmSaleOrderItemVo> scmSaleOrderItemList;`；该类无 Lombok（无 `@Data`），get/set 手写。
- `scm_sale_custom` 有 `address`、`phone_number`、`credit_level` 列，适合做"加一列"练习。

## 根因分析

- 已确认的根因：驼峰转换关闭 → `supplier_name` 不会自动落进 `supplierName`；不写 `resultMap` 就等于没赋值，字段保持 null。这是**配置决定的确定性行为**，不是偶发。
- 已确认的判据：Mapper 绑定错误会在**启动时**抛 `Invalid bound statement (not found)`；因此"启动正常 + 接口 200 + 字段空"可以把绑定层排除，问题必在 SQL 列名/别名或 `resultMap`。
- 排除过的假设：不是数据库没数据（同页其他列有值）、不是前端没渲染（返回 JSON 里该字段就是 null）。
- 推断（通用行为，未在本项目逐条复现）：`left join` 的右表字段如果在 `where` 里加条件，会退化成内连接效果；`startPage()` 只作用于紧跟的第一条查询。
- 问题归属：工程既有设计（关闭驼峰），非缺陷。

## 正确写法（四件套 + 主从表）

**加一列的固定四步**（以"订单列表显示客户地址"为例）：

1. SQL 出列：在 `<sql id="selectScmSaleOrderVo">` 里补 `b.address as custom_address`。
2. 声明映射：`ScmSaleOrderResult` 里加 `<result property="customAddress" column="custom_address"/>`。
3. Java 加字段：`ScmSaleOrderVo` 加 `private String customAddress;` 并手写 get/set（无 Lombok）。
4. 前端加列：`<el-table-column label="客户地址" prop="customAddress"/>`。

**主从表三条硬点**：

- 子表列一律 `as sub_xxx`（两表都有 `id`/`remark`，同名会互相覆盖，`id` 被覆盖后保存会改错行）。
- `<collection property="xxxList" notNullColumn="sub_id" resultMap="子映射"/>`：`property` 必须与 Vo 里的 List 字段**同名**；靠主表 id 相同把多行折成一个对象 + List。
- 同一张表 join 两次必须换别名（`t2`/`t3`）并 `as` 改列名，否则同名列互相覆盖、`resultMap` 分不清。

## 验证记录

- [x] 静态核对：上述 3 个配置文件 + 6 个 Java 源文件逐项对照；两份工程副本 SHA256 一致。
- [ ] 运行时 A/B：删掉一条 `<result>` 复现字段为 null（未执行）。
- [ ] 接口/浏览器回归：加一列后在 `/scm/sale/order` 实际看到新列有值（未执行）。

## 可复用规则

1. 页面"某列全空、接口 200、无报错"→ 先按 `as` 别名去 `resultMap` 找 `column`，再查 Vo 是否有该字段，最后才怀疑前端。
2. 新增显示列固定走"SQL → resultMap → Java 字段+get/set → 前端列"四步，少一步就是"没这列"或"这列全空"。
3. 主表数据不能因为关联表缺失而消失 → 一律 `left join`；一旦对右表字段加 `where` 条件，等于把 `left` 降级成 `inner`，列表会莫名少数据。
4. 同表多次 join 必须换别名 + `as` 改名；子表列统一 `sub_` 前缀。
5. 教纯新手（Java/MySQL 都不熟）时，先建"订单表只存 `custom_id=3`，客户名在客户表，所以必须去换名字"的外键直觉，再讲 `left join`，最后讲映射与折行；不要先摆语法清单。

## 适用范围与不适用范围

- 适用：本项目及同类"关闭驼峰"的若依系工程；手写 Mapper XML 的 MyBatis 多表查询。
- 不适用：开启 `mapUnderscoreToCamelCase` 的工程（普通列可省 `resultMap`，但 join 重名列仍需别名）；MyBatis-Plus 条件构造器；JPA/MyBatis 注解式 `@Results`。

## 剩余风险

- 未做运行时验证，"5 个常见坑"中 left join 退化、分页失效两条属通用 SQL/MyBatis 行为，本项目未实测。
- 该工程存在多份副本（`练习工程\作业冲刺\`、`工具脚本\验证\四类攻略_自测\`），本次只核对了两份的 3 个关键文件一致，其他模块未逐份比对。

## 关联

- 相关记录：`01-前端/04-框架与组件/经验-Vue3单表审核列表页带练模板与六个高频坑.md`、`01-前端/04-框架与组件/踩坑-审核页手改把搜索控件放进el-table与漏列.md`、`01-前端/04-框架与组件/踩坑-若依Vue3生成器改审核页-业务名驼峰与title冒号白屏.md`、`02-后端/04-数据库与ORM/踩坑-代码注释里的表名不可信唯一真源是建表脚本.md`
- 相关分类：`02-后端/04-数据库与ORM`；`01-前端/04-框架与组件`
- 相关代码：`G:\工程师教学方案\练习工程\作业冲刺\carbon\carbon-admin\src\main\resources\mybatis\mybatis-config.xml`、`...\mapper\scm\ScmSaleSupplierMapper.xml`、`...\mapper\scm\ScmSaleOrderMapper.xml`
- 归档出处：`G:\AIrenwu\01_任务归档\2026-12-18_双碳新包前端替换与综合题\01_报告\2026-12-18_双碳新包前端替换与综合题.md` 第 7 条
