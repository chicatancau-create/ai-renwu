---
title: "Number(null) === 0：可空枚举字段在模板里被误判成枚举值 0"
date: 2026-12-15
domain: frontend
category: "JavaScript与TypeScript"
status: verified
severity: medium
stack: [Vue3, Element Plus, JavaScript]
tags: [Number, null, 类型转换, 枚举, 空值判断, Element Plus, el-tag]
---

# 问题：`Number(row.auditStatus) === 0` 把数据库 NULL 显示成「驳回」

> `verified`：新增记录 `audit_status` 为 NULL 时列表误显示「驳回」→ 模板加判空 → 显示「—」、已有 0/1 记录仍正常。

## 一句话结论

JavaScript 里 `Number(null) === 0`、`Number('') === 0` 都为真，`Number(undefined)` 才是 `NaN`；模板用 `Number(row.x) === 0` 判断枚举时，可空字段的空值会被当成枚举值 0。比较前必须先判 `row.x != null && row.x !== ''`。

## 触发条件与影响

- 项目或功能：Vue3 + Element Plus 销售合同列表页「审核状态」列（`audit_status` 可为 NULL）。
- 环境与版本：Vue 3 + Element Plus 2.8，后端返回的 `auditStatus` 为 `null`（Jackson 序列化 `NULL`）。
- 触发条件：模板写成 `v-if="Number(row.auditStatus) === 1"` / `v-else-if="Number(row.auditStatus) === 0"`。
- 影响范围：新建未提交/未审核的记录在列表里显示「驳回」，与数据库事实不符。

## 复现步骤

1. 前置条件：数据库中 `scm_sale_contract.audit_status` 为 NULL 的新记录。
2. 操作或命令：打开列表页；或在浏览器控制台执行 `Number(null) === 0`。
3. 预期结果：审核状态列为空或显示「—」。
4. 实际结果：审核状态列显示红色「驳回」标签；`Number(null) === 0` 返回 `true`。

## 证据

- 数据库：新记录 `audit_status = NULL`；列表页却显示「驳回」。
- 模板原代码：`<el-tag v-if="Number(row.auditStatus) === 1" type="success">通过</el-tag>`、`<el-tag v-else-if="Number(row.auditStatus) === 0" type="danger">驳回</el-tag>`。
- 修复后：NULL 记录显示「—」；`audit_status = 0` 的仍显示「驳回」，`= 1` 的仍显示「通过」。

## 根因分析

- 已确认的根因：`Number(null)` 按 ECMAScript 规则先 ToNumber(null) 得 0；`Number('')` 同样得 0；`Number(undefined)` 得 NaN。因此 `=== 0` 把空值当成了枚举值 0。
- 排除过的假设：不是后端把 NULL 转成了 0（数据库和接口返回均为 NULL），不是组件缓存。
- 问题归属：本次修改引入（模板条件写得不严）。

## 最小修复

在模板比较前加空值判断：

```html
<el-tag v-if="row.auditStatus != null && row.auditStatus !== '' && Number(row.auditStatus) === 1" type="success">通过</el-tag>
<el-tag v-else-if="row.auditStatus != null && row.auditStatus !== '' && Number(row.auditStatus) === 0" type="danger">驳回</el-tag>
```

或封装 `toNumOrNull(v)` 统一处理。不改接口与数据。

## 验证记录

- [x] 格式化或静态检查：不涉及
- [x] 类型检查或编译：不涉及
- [x] 单元、集成或端到端测试：不涉及
- [x] 构建：02 管理端 `npm run build` 通过
- [x] 启动或手动回归：新记录显示「—」；0/1 记录显示正常

## 可复用规则

后端 tinyint 可空列在 JSON 里是 `null`；前端模板做枚举比较时，先判 `row.x != null && row.x !== ''` 再 `Number(...)`，或直接用 `row.x === 0`（严格相等，不触发数字转换，但字符串 `"0"` 时仍会漏，按接口实际类型决定）。看到「空记录显示成了某个枚举值」先怀疑 `Number(null)` / 宽松相等 `==`。

## 适用范围与不适用范围

- 适用：Vue / React 模板或 JS 中对可空枚举字段做 `Number(x) === n`、`x == n` 比较的场景。
- 不适用：数据库侧 SQL 的 `IS NULL` 判断；接口已保证非空且返回数字类型的字段无需额外判空。

## 剩余风险

若后端把枚举改成字符串 `"0"/"1"`，`Number('0') === 0` 仍成立，但 `===` 直接比较会不相等；本次接口返回数字或 null，未涉及。

## 关联

- 相关记录：[[踩坑-Vue3迁移Options页methods挂未import工具函数致子页白屏]]
- 相关分类：[[01-前端/03-JavaScript与TypeScript/README]]
- 相关代码、命令或文档：`06-练习工程\00-四套工程\02-Vue3重置-完成版\双碳管理系统\carbon-ui\src\views\scm\contract\index.vue`；`05-学员练习区\第5套-生成器冲刺\T04-销售合同.md`
