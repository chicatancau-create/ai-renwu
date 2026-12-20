---
title: "若依 Vue3 代码生成器改审核页的六类错：业务名驼峰、字典选串、title 冒号白屏、删列丢壳标签、api 拷成目录"
date: 2026-12-17
domain: frontend
category: 框架与组件
status: verified
severity: medium
stack: [Vue3, Element Plus, Vite, 若依代码生成器, Spring Boot, MyBatis]
tags: [代码生成器, 审核页, 白屏, ElementPlus, Vue3, 驼峰, EISDIR, 教学带练]
---

# 踩坑：若依 Vue3 代码生成器生成审核页后的六类错

> `verified`：双碳 GZ031 第 5 套模块二 T37 补货申请审核、T33 入库申请审核两题实测——Vite 编译 200、后端分页接口、Chrome 翻页实测均通过；T37/T33 的端到端审核（通过/驳回）未在本轮验收，见「剩余风险」。

## 一句话结论

生成器给的是「增删改查页」，按题面改成审核页时按顺序踩六类错：① **生成业务名必须与后端 `@RequestMapping` 逐字**（多数驼峰、T32 是 `supplier` 小写），否则 404；② 字典中文名选串、日期/状态「查询方式」填反、审核意见显示类型要文本域；③ 生成器 api 只有 list/get/add/update/del 5 个函数，**没有 approve**，要在生成器 api 文件末尾补一个函数；④ 白屏多由 `<el-dialog :title="中文">` 带冒号、import 名与 api 导出不一致、`:rules="rules"` 残留造成；⑤ 整块替换表格列时连 `<el-table>`/`</el-table>`/`</div>` 一起删掉 → `[plugin:vite:vue] Element is missing end tag`；⑥ api 文件被拷成同名目录 → Vite `EISDIR: illegal operation on a directory`。

## 触发条件与影响

- 项目或功能：双碳 GZ031 第 5 套模块二 · 管理端「我的任务」审核页（T37 补货申请审核 8 分、T33 入库申请审核 7 分）。
- 环境与版本：Vue 3.4 + Element Plus 2.8 + Vite（管理端 8088），后端 9090（context-path `/`）。
- 触发条件：用「系统工具 → 代码生成」导入表 → 填三页签 → 生成 zip → 只取 `vue/index.vue` 与 `vue/api/...js` 落地 → 按题面改审核页。
- 影响范围：所有用代码生成器做的审核页 / 列表页改造；换新比赛包后的落点见 [[01-前端/04-框架与组件/经验-双碳新包前端viewAlias生成器落点与旧路径作废]]。

## 复现步骤

1. 前置条件：生成器配置完成，点【生成代码】下载 zip，解压只取 `vue/index.vue` 与 `vue/api/...js`（`main/**`、`sql/menu.sql` 不拷，后端已有）。
2. 操作：两个文件放到页面目录与 `src/api/...`；按题面删工具栏、删多选列、改操作列按钮、补 join 列、下拉改造、弹窗换「审核XX」。
3. 预期结果：页面打开显示列表，可搜索、翻页、点【详情/详细】开审核弹窗。
4. 实际结果（按出现顺序）：业务名/字典错 → 404 或列错；改到一半 → 白屏；整块替换列 → `Element is missing end tag`；api 拷错位置 → `EISDIR`；页面出来点翻页像不动 → 浏览器旧状态。

## 证据

- 生成业务名：填 `replenishmentapplication`（全小写）→ 生成器把业务名直接拼 url → 404；后端 `WmsReplenishmentApplicationController.java:41` `@RequestMapping("/wms/replenishmentApplication")`（大小写敏感）。
- 白屏/编译错误（用户截图原文）：`[plugin:vite:vue] Element is missing end tag`，指向 `index.vue:2:3` 的 `<div class="app-container">`。
- `EISDIR: illegal operation on a directory, read '...\carbon-ui\src\api\wms\replenishmentApplication'`（`index.vue` 被放进了同名目录）。
- 修复后 Vite 编译：`/src/views/mytask/replenishment/index.vue` → 200，66,250 字符，无 error；`/src/views/mytask/warehousingApplication/index.vue` → 200，97,953 字符，无 error。
- 后端分页：`GET /wms/warehousingApplication/list?pageNum=1&pageSize=10` → total=44、首行 id=50；`pageNum=2` → 首行 id=40。
- 浏览器（Chrome 工具）：页面 44 行、分页 1–5；点页码 2 → 激活 2、首行 id=40、请求 `/list?pageNum=2&pageSize=10`；点下一页 → 激活 3、首行 id=30。
- 归档报告：`01_任务归档\2026-12-17_双碳第5套模块二带练与四类题总攻略\01_报告\2026-12-17_双碳第5套模块二带练与四类题总攻略.md`。

## 根因分析

- 已确认的根因（逐条）：
  1. **业务名**：生成器把业务名拼进 url，大小写敏感 → 必须与 `@RequestMapping` 逐字；T39 `purchaseApply`（前缀 `/scm/purchase/apply`）、T33 `warehousingApplication`、T37 `replenishmentApplication`、T04 `saleContract`、T05 `order`、T14 `return`、T22 `information`、T30 `maintenance`，**T32 是 `supplier` 小写**——不能一律驼峰。
  2. **字典选串**：生成器下拉只显示中文名，三个「补货申请-」字典只差后缀；T33 的「入库申请-申请状态」与「我的任务申请状态」长得像。
  3. **查询方式填反**：日期字段（`application_date`/`approved_date`）选 `=`、状态字段选 BETWEEN。正确：日期 **BETWEEN**（生成器才会出 `type="daterange"` 区间 + `params.beginXxx/endXxx` + `resetQuery` 清数组），状态 **`=`**。
  4. **审核意见显示类型**：生成器默认「文本框」→ 改「文本域」。
  5. **api 缺 approve**：生成器只出 CRUD 5 个函数；审核走 `PUT <前缀>/approve`（本机 12 个 Controller 有该端点）。
  6. **`:title="审核补货申请"`**：冒号是 v-bind，把中文当表达式变量解析 → 渲染报错 → 白屏；应为 `title="审核补货申请"`。
  7. **import 名**：`listWarehousingApplication` 等旧名与 api 导出 `listReplenishment/getReplenishment/approveReplenishment` 不一致 → 模块加载失败白屏。
  8. **`:rules="rules"` 残留**：`rules` 已删，模板还引用。
  9. **弹窗按钮调已删函数**：`submitForm` / `cancel` 已删仍被 `@click` 引用。
  10. **重复 `onMounted` + 末尾多写 `getList()`** → 列表请求 2 次。
  11. **删列连壳一起删**：整块替换 `<el-table-column>` 时把 `<el-table v-loading :data>` 开标签、`</el-table>`、`</div>` 一并删掉。
  12. **下拉改造写错**：`el-option` 只能放在 `el-select` 里（塞在 `el-input` 里不生效）；`:ker`→`:key`；字段名是 `supplierName`/`id`（不是 `suppLierName`/`supplierId`）。
  13. **api 拷成目录**：`index.vue` 被放进 `src/api/wms/replenishmentApplication/`。
  14. **「不能翻页」**：实测翻页正常，浏览器旧状态 → Ctrl+F5。
- 排除过的假设：不是后端分页坏了（pageNum=2 返回 10 条且首行 id 变化）；不是 Vite 缓存（硬刷后正常）。
- 问题归属：本次改造引入（模板写法 / 复制路径 / 配置选择）。

## 最小修复

1. 业务名改与 `@RequestMapping` 逐字（如 `replenishmentApplication`），重新生成或直接改生成的 api 文件 url。
2. 字典按中文名逐字选；查询方式：日期 BETWEEN、状态 `=`；审核意见显示类型改文本域。
3. 生成器 api 文件末尾追加：
   ```js
   // 审核（通过 / 驳回）——生成器不生成，手工补
   export function approveXxx(data) {
     return request({ url: '/<真实前缀>/approve', method: 'put', data })
   }
   ```
4. 页面最小修复：`<el-dialog title="审核补货申请" …>`（去冒号）；import 改成与 api 导出一致的函数名；删 `:rules="rules"`；弹窗确定按钮删掉、取消改 `@click="open = false"`；删 `submitForm` 与重复 `onMounted`、末尾多余 `getList()`。
5. 列替换时保留壳：`<el-table v-loading="loading" :data="xxxList">` 开标签与 `</el-table>`、外层 `</div>` 必须成对。
6. 下拉：`<el-select v-model="…"><el-option v-for="u in userList" :key="u.userId" :label="u.userName" :value="u.userId" /></el-select>`；供应商 `:key="s.id" :label="s.supplierName" :value="s.id"`。
7. 误建的目录 `api/wms/replenishmentApplication/` 删掉，放正确的 `api/wms/replenishmentApplication.js`。
8. 改完 Vite 200 但仍「没变化」→ Ctrl+F5。

## 验证记录

- [x] 格式化或静态检查：Vite 编译 `…/replenishment/index.vue` 200（66,250 字符）、`…/warehousingApplication/index.vue` 200（97,953 字符），无 error 文本
- [x] 类型检查或编译：同上
- [x] 单元、集成或端到端测试：后端 `GET /wms/warehousingApplication/list` pageNum=1/2 均返回 10 条、total=44；Chrome 点页码 2 / 下一页，激活页与首行 id 正确
- [ ] 构建：未做生产 build（dev server 验证）
- [ ] 启动或手动回归：T37/T33 的【详情/详细】→ 审核意见 →【通过】/【驳回】端到端未在本轮实测（用户未回传结果）

## 可复用规则

审核页 6 处改造模板（生成器页面 → 审核页）：

1. 删工具栏：整段 `<el-row :gutter="10" class="mb8">…</el-row>`（新增/修改/删除/导出 + right-toolbar）。
2. 删多选列 `<el-table-column type="selection" …/>`，去掉 `@selection-change`。
3. 操作列改 `<el-button … @click="handleDetail(row)">详情</el-button>`；**按钮字按题面**：T32/T33/T34=【详细】，其余 9 张审核卡=【详情】。
4. 补 join 列：`applicantName`/`approvedName`/`supplierName`/`planNo`/`replenishmentNo`/`associationDocumentNo`/`contractNo` 等。
5. 搜索项改下拉：申请人/审核人 `el-select` + `userList`（`/system/user/list`→`res.rows` 或 `/system/user/userList`→`res.data`）；供应商 `/scm/supplier/supplierList`→`res.data`；申请类型写死 0/1 两项。
6. 弹窗：`<el-dialog title="审核XXX" …>`（不带冒号）+ 只读信息 + 审核意见 textarea + 【通过】`handleApprove(1)`/【驳回】`handleApprove(0)`/【取消】`open=false`；`onMounted` 里 `getList()` + 拉下拉。

生成器配置核对顺序：业务名 → 5 个字典中文名 → 日期 BETWEEN / 状态 `=` → 审核意见文本域 → `id` 改 Long → 只勾 `approved_comments` 的编辑 → 必填全不勾 → 外键 id 不勾列表。
白屏排查顺序：`title` 冒号 → import 名 → `:rules` → 模板成对标签（`<el-table>`/`</el-table>`/`</div>`）→ 弹窗按钮函数是否存在 → Vite 200 后 Ctrl+F5。
适用条件：若依系（`{code,msg,rows,total}` / `{code,msg,data}`）Vue3 + Element Plus + Vite 管理端；生成器 `vue/index.vue` 模板。

## 适用范围与不适用范围

- 适用：若依系 Vue3 + Element Plus 代码生成器（vue/index.vue + api js）改审核页/列表页。
- 不适用：非生成器手写页、Vue2 工程、大屏（data-visual 走 ECharts，另一套路）。

## 剩余风险

- T37/T33 端到端审核（通过/驳回 → 列表刷新 → MySQL 回读）未在本轮实测。
- 2026-12-18 换新比赛包后页面路径已变（`views\mytask\...` 作废），落点见 [[01-前端/04-框架与组件/经验-双碳新包前端viewAlias生成器落点与旧路径作废]]。
- 关联 approve 端点：本机 12 个 Controller 有 `PutMapping("/approve")`；考场初始版后端可能缺（scm 0 / mes 2 / wms 3 个 Controller），缺时走补后端路线。

## 关联

- 相关记录：[[01-前端/04-框架与组件/经验-Vue3单表审核列表页带练模板与六个高频坑]]、[[01-前端/04-框架与组件/经验-双碳新包前端viewAlias生成器落点与旧路径作废]]
- 相关分类：[[01-前端/04-框架与组件/README|框架与组件]]
- 相关文档：`学员练习\第5套\T37-补货申请审核.md`、`学员练习\第5套\T33-入库申请审核-傻瓜式生成器教程.md`、`学员练习\第5套\T39-采购申请审核.md`
- 归档：`01_任务归档\2026-12-17_双碳第5套模块二带练与四类题总攻略\01_报告\2026-12-17_双碳第5套模块二带练与四类题总攻略.md`
