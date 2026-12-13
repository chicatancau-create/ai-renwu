---
title: "Vue3 + Element Plus 单表审核列表页带练模板与六个高频坑"
date: 2026-12-11
domain: frontend
category: 框架与组件
status: verified
severity: medium
stack: [Vue3, Element Plus, Vite, axios, Spring Boot, MyBatis]
tags: [列表页, 审核, 带练, 七层全链路, prop-template, params-data]
---

# 经验：Vue3 单表审核列表页带练模板与六个高频坑

> `verified`：本项目 8090 作业工程实测跑通（表格/分页/14 列/搜索区），教师侧三重证据（curl + MySQL + 浏览器）齐。学员侧审核弹窗未做，见「剩余风险」。

## 一句话结论

Vue3 + Element Plus 做「单表审核列表页」（查询 + 分页 + 14 列 + 审核弹窗）有固定七层套路；教新手时按「先跑通数据流再加料」分步带练，能避开 6 个反复出现的理解坑。

## 触发条件与影响

- 项目或功能：双碳竞赛项目二 / 模块二 管理端列表页（入库审核、补货审核等单表审核题型）。
- 环境与版本：Vue3 + Element Plus + Vite4；后端 Spring Boot + MyBatis（若依系）；JDK8 / Node16 / MySQL8。
- 触发条件：题目注「选手自行编写管理前台界面」→ B 类，只写前端，后端现成。
- 影响范围：所有「列表 + 搜索 + 分页 + 审核弹窗」题型（任务1/2 同型）。

## 复现步骤（带练顺序）

1. 前置条件：作业工程独立（学员工程 8090 代理到独立后端，教师完成版 8088 不动），保证「独立实现」不被污染。
2. 操作：
   - 第1步 建 api 文件（list/get/approve + 下拉）；
   - 第2步 最小骨架（el-table 两列 + el-pagination + getList + onMounted），先验证「数据从库流到页面」；
   - 第3步 填 14 列（先 9 普通列 prop，再 5 字典列 template + dictLabel + el-tag）；
   - 第4步 搜索区（v-model + handleQuery 重置页码 + resetQuery 清空）；
   - 第5步 审核弹窗（handleDetail 回填 + handleApprove 传 approvedStatus 写库）。
3. 预期结果：每步刷新页面即可见可验证的变化（骨架→44 条；14 列→字典翻译；搜索→过滤生效）。
4. 实际结果：本项目按此顺序，学员在前 4 步均跑通。

## 证据

- curl：`GET /wms/warehousingApplication/list` → total=44；`PUT /approve` 驳回 id=50 → `approved_status` 1→0 落库，随后按主键复位。
- 浏览器（8090）：12 项搜索渲染、14 列表头齐全、首行 id=50 各字段正确、分页「共 44 条」5 页、详细弹窗回显单号。
- 关联归档：`01_任务归档\2026-12-11_双碳任务1入库审核带练\01_报告\2026-12-11_双碳任务1入库审核带练.md`。

## 根因分析（六个高频坑）

1. **prop 与 template 的真实区别**：不是「要不要颜色」，而是**原样显示用 `prop`；要加工（翻译/变色/加按钮）用 `<template #default="{ row }">`**。
2. **dictLabel 找不到字典值时返回原值**：`return hit ? hit.label : value` → 字典里没有 `99` 就显示 `99`，让异常值可见，不返回 undefined/空白。
3. **GET 用 `params`、POST/PUT 用 `data`**：GET 塞 data 后端从 URL 读不到参数，不报错但搜索/分页静默失效。
4. **`res.rows` vs `res.data`**：分页 `/list` 取 `res.rows`+`res.total`；下拉/不分页（如 `supplierList`）取 `res.data`。取错→下拉空/报错。
5. **搜索必须把 `pageNum` 重置为 1**：否则在第 N 页搜小结果集会显示空页，误以为无结果。
6. **ref 要 `.value`、reactive 对象不要**：`list.value = res.rows` 对；`queryParams.documentNo = null` 对（reactive 不加 .value）。

## 最小修复

按上列 6 条逐条对齐即可。骨架模板见下「可复用规则」。

## 验证记录

- [x] 格式化或静态检查：Vite 编译通过
- [x] 类型检查或编译：组件编译通过
- [x] 单元、集成或端到端测试：教师侧 curl/MySQL/浏览器三重证据
- [ ] 构建：dev server 验证，未做生产 build
- [x] 启动或手动回归：8090 登录→入库审核页，列表/分页/搜索实测

## 可复用规则

单表审核列表页最小骨架（先跑通数据流再加料）：

```vue
<script setup>
import { ref, reactive, onMounted } from 'vue'
import { listXxx } from '@/api/模块/xxx'

const loading = ref(true)
const total = ref(0)
const list = ref([])
const queryParams = reactive({ pageNum: 1, pageSize: 10 })

function getList() {
  loading.value = true
  listXxx(queryParams).then((res) => {
    list.value = res.rows
    total.value = res.total
    loading.value = false
  }).catch(() => { loading.value = false })
}
onMounted(() => { getList() })

function handleQuery() { queryParams.pageNum = 1; getList() }
function resetQuery() {
  queryParams.documentNo = null
  queryParams.applicationStatus = null
  handleQuery()
}
</script>
```

api 约定：查询用 `method:'get' + params`；提交/审核用 `method:'put' + data`；审核接口靠入参 `approvedStatus`（1通过/0驳回）决定结果，后端不可写死。

适用条件：若依系 `{code,msg,rows,total}` / `{code,msg,data}` 两种返回结构；管理端 Vue3 + Element Plus。

## 适用范围与不适用范围

- 适用：单表列表 + 搜索 + 分页 + 审核弹窗；主从表可在明细层套用同思路。
- 不适用：纯静态展示页、大屏（走 echarts/datav，另一套路）；后端需要手写七件套的全栈题（本模板只覆盖前端两层）。

## 剩余风险

- 学员侧审核弹窗与写库未完成，该页学员侧为部分验证。
- 列顺序需按题面调整（业务类型/合同类型/申请类型应在前部），判分看顺序。

## 关联

- 相关记录：[[01-前端/04-框架与组件/DataV-Vue3用datav-vue3做外壳核心图仍用ECharts及三个渲染坑]]
- 相关分类：[[01-前端/06-网络请求与接口联调/README|网络请求与接口联调]]（params/data、rows/data）、[[01-前端/07-表单与交互/README|表单与交互]]（搜索重置、pageNum）
- 相关代码：`06-练习工程\02-作业工程\carbon-ui-vue3-init\src\views\mytask\warehousingApplication\index.vue`
