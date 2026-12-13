---
title: "代码生成器「勾选了但生成没勾选」：模板缺 isEdit/isRequired 判断，且 IDE 与 jar 用两份生成器"
date: 2026-12-13
domain: backend
category: "部署与运维"
status: verified
severity: high
stack: [carbon-generator, Velocity, element-plus, Vue3, RuoYi]
tags: [代码生成器, isEdit, isRequired, vm模板, Maven仓库, 双份jar]
---

# 问题：字段信息页勾了「编辑/必填」，提交成功、入库成功，但生成的代码里没有

> `verified`：04 交付版（8088/9090）实测复现 + 修复 + 三套构建 + 真实生成器离线渲染验收。

## 一句话结论

不是 `el-checkbox` 坏了，也不是提交丢了——UI 和数据库都正确。**是内嵌 `carbon-generator` 的 Velocity 模板只实现了 `insert/list/query`，漏了 `edit`，还把 `required` 错绑在 `insert` 上**。同一台机器还存在「IDE 读 Maven 仓库那份、`java -jar` 读内嵌那份」的双份生成器陷阱，必须三处一起改。

## 触发条件与影响

- 项目：Vue3 三套（02 完成版 / 03 初始版 / 04 冲刺版）的「系统工具 → 代码生成」。
- 触发：字段信息页勾选「编辑」「必填」→ 提交 → 生成代码/预览。
- 影响：生成的 `index.vue` 表单缺字段、`mapper.xml` 的 insert/update 混入或漏掉列；与页面勾选不一致。

## 复现步骤

1. 登录 8088，进 `/tool/gen-edit/index/1`。
2. 勾选某字段「编辑」和「必填」，点提交（提示操作成功）。
3. 查库 `gen_table_column`：`is_edit='1'`、`is_required='1'`，**已入库**。
4. 调 `GET /dev-api/tool/gen/preview/1`：`vm/vue/index.vue.vm` 的表单项没有该字段，`vm/xml/mapper.xml.vm` 的 insert 里塞满所有列。

## 证据

- 后端 `GenTableColumn.isEdit()/isRequired()` 反编译确认按 `"1".equals(...)` 判断，逻辑没问题。
- 模板原文（内嵌 jar）：`#if($column.insert && !$column.pk)`、`const rules ... #if($column.required && $column.insert ...)`、mapper 的 insert/update foreach 无 `isInsert/isEdit` 过滤。
- 独立 9190 起修复后的 `carbon.jar`（同数据库、不动用户 9090）复测：insert 空、update 只剩勾了编辑的列。

## 根因分析

- 已确认根因：Vue3 重置工程用的是**简化版 Vue3 模板**，只做了 `insert/list/query`，漏 `edit`、错用 `required`；mapper 模板完全不按 `isInsert/isEdit` 过滤。官方 01 的 Vue2 模板同样只判断 `insert`（官方本身不区分 edit），不能照抄。
- 排除过的假设：不是 element-plus 的 `true-label/false-label` 失效（点击、回显、提交都正常，只有弃用告警）；不是 `v-model` 在表格 slot 里失效；不是提交丢字段。
- 双份陷阱：IDE 启动时 classpath 的 `carbon-generator` 来自 `C:\Users\Admin\.m2\repository\com\zhonghui\carbon-generator\1.0.0\`（装的是官方 Vue2 模板）；`java -jar carbon.jar` 用的是 `BOOT-INF/lib/` 内嵌 Vue3 模板。只改一处，换启动方式结果就变。

## 最小修复

1. `vm/vue/index.vue.vm`：表单项 `#if(($column.insert || $column.edit) && !$column.pk)`；校验 `#if($column.required && ($column.insert || $column.edit) && !$column.pk)`。
2. `vm/xml/mapper.xml.vm`：insert 两处 `#if(... && $column.insert)`；update `#if($column.columnName != $pkColumn.columnName && $column.edit)`。
3. `src\views\tool\gen\editTable.vue`（三套）：5 个复选框改显式布尔绑定，规避 `true-label` 弃用和字符串/布尔歧义。
4. 三处同步：`_work\vm_v3_project\index.vue.vm` + `mapper.xml.vm`、三套 `carbon.jar` 的 `BOOT-INF/lib`、Maven 仓库那份。`打包后端.ps1` 的自动补丁脚本已改为同时恢复两个模板。

## 验证记录

- [x] 离线用真实 `com.zhonghui.generator` 类 + Velocity 渲染：仅插入/仅编辑/都不选三种字段，表单项、必填校验、insert/update SQL 全部按各自标志位取舍，输出 `PASS`。
- [x] 独立 9190 起修复 jar：insert 由 14 列变空、update 只剩真正勾编辑的列。
- [x] 三套 `npm run build`（Node16）通过。
- [x] 自动补丁脚本可重复执行，三套内嵌模板散列与源模板一致。

## 可复用规则

- 「勾选没生效」先分层验证：UI 点击 → PUT payload → 数据库 → 生成产物（preview），**四层都验过再改代码**，别一上来动 checkbox。
- 代码生成器的勾选是「模板判断」驱动的：改勾选语义必须改 `vm` 模板，改前端只是改录入。
- 有内嵌 jar 的项目，先确认实际加载的是哪一份（`jps -lv` 看 classpath；`unzip -p jar BOOT-INF/lib/...` 看内嵌）。改模板要覆盖「源 + 内嵌 + Maven 仓库」三处。
- 重新打包后必须跑自动补丁脚本，否则 `mvn clean package` 会把模板打回默认。

## 适用范围与不适用范围

- 适用：本项目三套 Vue3 重置工程的代码生成器；其它内嵌 `carbon-generator` 的 Spring Boot fat jar。
- 不适用：01 官方 Vue2 原版（模板本身只有 insert 语义，且不许改业务代码）；没有自定义生成器模板的项目。

## 剩余风险

- 官方 01 原版模板不含 edit 分支，若拿官方 jar 直接跑，产物仍是旧行为；本修复只覆盖 02/03/04 三套。
- 三套 `carbon.jar` 与 Maven 仓库已同步；若有人绕过 `打包后端.ps1` 裸跑 `mvn clean package`，需再跑一次自动补丁。
- `mapper.xml.vm` 的 insert 现在按 `isInsert` 过滤：若某字段只勾了「编辑」没勾「插入」，新增时该列不会写入（符合语义，但需知晓）。

## 关联

- 相关记录：[[02-后端/10-部署与运维/经验-Maven重新打包后必须自动恢复Vue3代码生成器模板|Maven 重新打包后必须自动恢复 Vue3 生成器模板]]
- 相关分类：[[01-前端/04-框架与组件/README|框架与组件]]、[[01-前端/08-构建与工程化/README|构建与工程化]]
- 相关代码：`06-练习工程\00-四套工程\04-作业冲刺版\双碳管理系统\carbon-ui\src\views\tool\gen\editTable.vue`；`_work\vm_v3_project\index.vue.vm`、`mapper.xml.vm`、`auto_patch_after_package.py`
- 证据备份：`05-学员练习区\_backup_menu_replicate\_generator_2026-12-13\`
- 踩坑清单：`01-总览\04-踩坑清单.md` 坑 33
