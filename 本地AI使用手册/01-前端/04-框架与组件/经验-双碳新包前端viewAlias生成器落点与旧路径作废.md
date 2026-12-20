---
title: "双碳新比赛包前端：viewAlias 落点表、旧路径作废与生成器产出目录对照"
date: 2026-12-18
domain: frontend
category: 框架与组件
status: verified
severity: medium
stack: [Vue3, Element Plus, Vite, 若依, Vue Router]
tags: [双碳, 新比赛包, viewAlias, 生成器落点, 路径作废, 用户端, 大屏]
---

# 经验：双碳新比赛包前端的 viewAlias 落点与旧路径作废

> `verified`（静态核对）：读 `carbon-ui\src\store\modules\permission.js` 的 `viewAlias`、`main.js` 全局注册、用户端 `router\index.js`、`data-visual` router 与 `views` 实际目录；未逐一打开所有页面。换包动作由并行会话完成（归档 `2026-12-18_双碳新包前端替换与综合题`），本记录只固化落点事实。

## 一句话结论

2026-12-18 起 `练习工程\作业冲刺` 三端前端换成新比赛包（后端仍是旧 `com.zhonghui` 全量 9090），`views\` 目录重构为 `baseInfo / purchase / sale / wmsApply / ...`；旧后端 `sys_menu.component`（如 `mytask/warehousingApplication/index`）经 `carbon-ui\src\store\modules\permission.js` 的 **`viewAlias`** 翻译成新路径。**生成器只按「模块/业务名」输出 `views\<模块>\<业务名>\index.vue`，生成后必须按 viewAlias 目标搬**；旧攻略里的 `views\mytask\...`、`views\scm\contract`、`views\visualized`、`/policyList` 全部作废。

## 触发条件与影响

- 项目或功能：双碳 GZ031 教学工程 `练习工程\作业冲刺`（管理端 8088 / 用户端 8081 / 大屏 8080 / 后端 9090）。
- 触发条件：按 2026-12-17 前的教程或攻略找页面路径 / 生成器落地。
- 影响范围：所有管理端页面落点、用户端路由、大屏页路径；生成器产出目录 ≠ 真实页面目录。

## 复现步骤

1. 前置条件：打开 `练习工程\作业冲刺\双碳管理系统\carbon-ui\src\store\modules\permission.js`。
2. 操作：搜 `const viewAlias = {`，对照 `views\` 实际目录。
3. 预期结果：约 90 条 `旧component → 新views路径` 映射。
4. 实际结果：生成器默认输出与 `viewAlias` 目标不一致（见下表）。

## 证据

- `permission.js` 存在 `viewAlias` 映射（约 90 条），例：`'mytask/warehousingApplication/index': 'wmsApply/inWarahouseApplyAudit/index'`、`'scm/contract/index': 'sale/contract/index'`、`'scm/order/index': 'sale/order/index'`、`'scm/return/index': 'sale/return/index'`、`'mytask/procurementApply/index': 'purchase/applyAudit/index'`、`'mytask/supplier/index': 'purchase/supplierAudit/index'`、`'mes/information/index': 'baseInfo/equipmentInfo/index'`、`'mes/maintenance/index': 'baseInfo/projectInfo/index'`。
- `views\` 下无 `mytask`、`visualized` 目录；`scm\` 仅剩 `infosas`；新包目录为 `baseInfo / purchase / sale / saleReport / purchaseReport / wmsApply / wmsReport / warehouse / material / mesModel / mesPlan / mesProduct / mesCheck / transportApply / cfConfig / cfElectric / carbonReport / bid / cms ...`。
- `carbon-ui\src\main.js:53-67` 已注册 `useDict/download/parseTime/resetForm/$echarts/$modal` 等全局方法；`main.js:69` 注册 `DictTag`；`permission.js` 的 `filterAsyncRouter` 已做「父路径非 `/` 时去掉子 path 前导 `/`」。
- 用户端 `procurement_vue\src\router\index.js`：`/policylaw/list`、`/policylaw/detail`（`views\policylaw\list.vue`、`detail.vue`）；`/info/list`、`/info/detail`（`views\information\list.vue`、`detail.vue`）；`/dynamic/list`。
- 大屏 `data-visual\src\router\index.js:35`：`../views/indexs/index.vue`（8 块子组件 `left-top / center-top / right-top / left-center / ...` 同目录）。
- 归档：`01_任务归档\2026-12-17_双碳第5套模块二带练与四类题总攻略\01_报告\2026-12-17_双碳第5套模块二带练与四类题总攻略.md`；桌面《第5套模块二四类题总攻略.md》§2。

## 根因分析

- 已确认的根因：换包只换了三端前端，后端仍是旧 `sys_menu` 数据；新前端 views 目录结构不同，因此在前端 `permission.js` 用 `viewAlias` 做翻译。生成器不知道 viewAlias，只按业务名输出。
- 排除过的假设：不是路由表写错（`viewAlias` 是唯一映射来源）；不是后端菜单数据缺失（`sys_menu` 未改）。
- 问题归属：换包（并行会话）后的新事实，非本次引入。

## 最小修复

生成器生成后按表搬（页 → api → 前缀）：

| 题目 | 生成器默认产出 | 页面实际落点 | API 落点 | 后端前缀 |
|---|---|---|---|---|
| T22 设备信息 | `views/mes/information/index.vue` | `views/baseInfo/equipmentInfo/index.vue` | `api/baseInfo/equipmentInfo.js` | `/mes/information` |
| T30 项目维护 | `views/mes/maintenance/index.vue` | `views/baseInfo/projectInfo/index.vue` | `api/mes/maintenance.js` | `/mes/maintenance` |
| T32 供应商审核 | `views/scm/supplier/index.vue` | `views/purchase/supplierAudit/index.vue` | `api/scm/supplier.js` | `/scm/supplier` |
| T05 销售订单 | `views/scm/order/index.vue` | `views/sale/order/index.vue` | `api/scm/order.js` | `/scm/order` |
| T04 销售合同 | `views/scm/saleContract/index.vue` | `views/sale/contract/index.vue` | `api/scm/saleContract.js` | `/scm/contract` |
| T14 销售退货 | `views/scm/return/index.vue` | `views/sale/return/index.vue` | `api/scm/return.js` | `/scm/return` |
| T39 采购申请审核 | `views/scm/purchaseApply/index.vue` | `views/purchase/applyAudit/index.vue` | `api/scm/purchaseApply.js` | `/scm/purchase/apply` |
| T33 入库申请审核 | `views/wms/warehousingApplication/index.vue` | `views/wmsApply/inWarahouseApplyAudit/index.vue`（审核页）；业务页 `views/wmsApply/inWarahouseApply/index.vue` | `api/wms/warehousing.js` | `/wms/warehousingApplication` |
| T37 补货申请审核 | `views/wms/replenishmentApplication/index.vue` | `views/wmsApply/replenishApplyAudit/index.vue` | `api/wms/replenishment.js` | `/wms/replenishmentApplication` |

- 用户端 T03 政策法规：`procurement_vue\src\views\policylaw\list.vue` + `detail.vue`（路由 `/policylaw/list`、`/policylaw/detail`）；T08 信息公告：`views\information\list.vue` + `detail.vue`（路由 `/info/list`、`/info/detail`）。
- 大屏 T01：`data-visual\src\views\indexs\index.vue`。
- 规则：页面 import 路径 = API 文件真实位置，二者必须一致；其余页面查 `viewAlias`。

## 验证记录

- [x] 格式化或静态检查：`permission.js` 的 viewAlias 文本核对（grep）
- [x] 类型检查或编译：不适用（只读核对）
- [x] 单元、集成或端到端测试：用户端路由、data-visual 路由、`main.js` 全局注册逐行读取核对
- [ ] 构建：未执行（换包由并行会话构建）
- [ ] 启动或手动回归：未逐一打开所有页面

## 可复用规则

- 找页面落点先查 `carbon-ui\src\store\modules\permission.js` 的 `viewAlias`，别按旧攻略路径。
- 生成器产出目录 ≠ 页面目录时，按上表搬并改页面 import 到 API 实际位置。
- 新包 `main.js` 已注册全局方法 + `$modal` → 旧工程「开赛补 main.js 全局方法」坑在本包**不需要**（除非又换了工程）。
- 新包 `permission.js` 已处理子 path 前导 `/` → 菜单 404 不用自己改路由。
- 新包 `/system/user/list` 返回 `rows`、`/system/user/userList` 返回 `data`——用哪个要和 `then()` 里取值的字段一致。

## 适用范围与不适用范围

- 适用：2026-12-18 换包后的 `练习工程\作业冲刺` 前端（新比赛包 + 旧 9090 后端）。
- 不适用：换包前旧结构（备份在 `归档\project-legacy\作业冲刺-替换前备份-20261218\`）；官方原件（只读）。

## 剩余风险

- `viewAlias` 表若后续被改动，以 `permission.js` 现文为准。
- 页面实现状态会随并行会话变化，别背状态，以文件大小与打接口为准。

## 关联

- 相关记录：[[01-前端/04-框架与组件/踩坑-若依Vue3生成器改审核页-业务名驼峰与title冒号白屏]]
- 相关分类：[[01-前端/04-框架与组件/README|框架与组件]]
- 相关文档：桌面《第5套模块二四类题总攻略.md》（用户指定放桌面，未移入教学资料目录）；`学员练习\通用四类攻略\` 系列
- 归档：`01_任务归档\2026-12-18_双碳新包前端替换与综合题\01_报告\`、`01_任务归档\2026-12-17_双碳第5套模块二带练与四类题总攻略\01_报告\2026-12-17_双碳第5套模块二带练与四类题总攻略.md`
