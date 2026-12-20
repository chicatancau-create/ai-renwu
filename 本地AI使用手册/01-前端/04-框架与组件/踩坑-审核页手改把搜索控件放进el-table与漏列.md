---
title: "审核页手改三坑：搜索控件放进 el-table、漏姓名列、取消文案"
date: 2026-12-19
domain: frontend
category: 框架与组件
status: needs-review
severity: medium
stack: [Vue3, Element Plus, 若依, 代码生成器]
tags: [审核页, el-table, el-form-item, 手改, 双碳, 综合题]
---

# 踩坑：审核页手改三坑（el-form-item 进 el-table、漏姓名列、取消文案）

> `needs-review`：三处已修且管理端 `npm run build:prod` 通过；运行时浏览器回归因本机 9090 后端超时未完成，待补一次页面验收后改 `verified`。

## 一句话结论

用生成器直出页改审核页时，把「申请人/审核人」的 `<el-form-item>` 直接插进 `<el-table>` 的列中间会导致表格结构错误/控件不显示；同时只把 `applicantId/approvedId` 改成姓名时容易漏掉 `applicantName/approvedName` 列。`el-table` 里只能放 `<el-table-column>`，搜索控件必须留在上方 `el-form`。

## 触发条件与影响

- 项目或功能：双碳新比赛包管理端 供应商审核页（`views\purchase\supplierAudit\index.vue`，综合 2 / T32）。
- 环境与版本：Vue3 + Element Plus 2.4.3 + Vite5 + 若依前端；生成器直出页。
- 触发条件：生成器字段配置时把申请人/审核人显示类型设为下拉框，但生成器模板没有对应 `el-select` 时，手工补控件。
- 影响范围：该页搜索区、表格列渲染；同类审核页手改都可能复现。

## 复现步骤

1. 前置条件：生成器直出 `supplierAudit\index.vue`，表格已有 `applicantId`、`approvedId` 两列。
2. 操作：在表格列之间插入：
   ```html
   <el-table-column label="联系电话" ... />
   <el-form-item label="申请人" prop="applicantId">...</el-form-item>
   <el-table-column label="申请时间" ... />
   ```
   并只把 `prop="applicantId"` 改成 `applicantName`，未补列。
3. 预期结果：搜索区出现申请人/审核人下拉；表格 13 列显示姓名。
4. 实际结果：申请人/审核人下拉不在搜索区、表格结构异常；表格没有申请人/审核人姓名列；取消按钮显示「取 消」。

## 证据

- 页面模板第 41–45、56–60 行存在夹在 `<el-table>` 内的 `<el-form-item>`（修复前）。
- 表格列只有 `applicantId`/`approvedId` 改成姓名后缺少 `applicantName`/`approvedName` 列。
- 修复后 `npm run build:prod` 通过（2622 模块）。

## 根因分析

- 已确认的根因：`<el-table>` 只接受 `<el-table-column>` 子节点；搜索控件必须放在上方 `<el-form>`。生成器只输出 id 字段列，姓名 join 列需手补。
- 排除过的假设：不是后端接口字段缺失（`/scm/supplier/list` 已返回 `applicantName/approvedName`）。
- 问题归属：本次手改引入。

## 最小修复

1. 把两个 `<el-form-item>` 从 `<el-table>` 内移到搜索表单：申请人在「联系人」后，审核人在「审核时间」前。
2. 在表格「联系电话」后补 `<el-table-column label="申请人" align="center" prop="applicantName" />`；在「审核时间」前补 `<el-table-column label="审核人" align="center" prop="approvedName" />`。
3. 弹窗取消按钮文案「取 消」改「取消」。

## 验证记录

- [x] 格式化或静态检查：模板结构回读确认搜索项在 `el-form`、表格列为 13 列
- [x] 类型检查或编译：`npm run build:prod` 通过（2622 模块）
- [ ] 单元、集成或端到端测试：未执行
- [x] 构建：管理端构建通过
- [ ] 启动或手动回归：后端 9090 请求超时，页面运行时验收未完成

## 可复用规则

- 审核页手改顺序：先改搜索区 `el-form`，再改表格列，最后改弹窗/按钮；不要在 `el-table` 内塞 `el-form-item`。
- 生成器输出 id 列时，列表要显示姓名必须同时补 `<el-table-column prop="xxxName">`；只改 prop 不补列不会显示。
- 每次手改生成器页面后跑一次 `npm run build:prod`，能抓到模板结构/导入/共享 API 缺失问题。

## 适用范围与不适用范围

- 适用：若依 Vue3 + Element Plus 生成器直出页的手工改造（审核页/列表页）。
- 不适用：后端多表查询 SQL（另见 MyBatis 多表查询记录）。

## 剩余风险

- 页面运行时（列表、通过/驳回写库）未在浏览器复测；需在后端恢复后补一次验收。
- 同批发现 `api\mes` 目录缺失与 `api\scm\supplier.js` 缺 `listUser` 会导致其他页构建失败，已从参考答案恢复共享 API（`maintenance.js` 保留空文件供综合 5 初始版）。

## 关联

- 相关记录：[[01-前端/04-框架与组件/经验-Vue3单表审核列表页带练模板与六个高频坑]]
- 相关分类：[[01-前端/04-框架与组件/README|框架与组件]]
- 相关代码：`G:\工程师教学方案\练习工程\作业冲刺\双碳管理系统\carbon-ui\src\views\purchase\supplierAudit\index.vue`
- 归档：`01_任务归档\2026-12-18_双碳新包前端替换与综合题\01_报告\2026-12-18_双碳新包前端替换与综合题.md`
