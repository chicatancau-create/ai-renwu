---
title: "Vue2→Vue3（Element Plus）迁移隐藏雷清单：编译不报错但运行白屏"
date: 2026-12-12
domain: frontend
category: "框架与组件"
status: verified
severity: medium
stack: [vue3, element-plus, vite, ruoyi]
tags: [vue3, vue2迁移, element-plus, options-api, slot]
---

# 问题：Vue2→Vue3 迁移的隐藏雷（编译不报错、运行时白屏或报错）

> `verified`：全部条目在双碳教学 Vue3 重置工程（Vue 3.4 + element-plus 2.8 + vite 4）迁移 17 个 system/monitor 页面时逐条撞过，且三套 `npm run build` 通过 + 04 工程浏览器实测通过。

## 一句话结论

Vue2（element-ui + webpack）页面迁 Vue3（element-plus + vite）时，模板编译往往能过、运行时才炸——最大的两类雷是 **slot 语法残留**（slot= / slot-scope= / .sync / .native / slot 上的 v-if）和 **实例 API 消失**（$set/$listeners/$modal/$prompt/$store/$tab/$prompt），另有一批 vite 环境差异（process.env、目录导入不补 index.vue、util 模块）。

## 触发条件与影响

- 项目或功能：若依（RuoYi）系 Vue2 管理端 → Vue3 重置版迁移
- 环境与版本：Vue 3.4.38、element-plus 2.8.4、vite 4.5.3、Node 16/26
- 触发条件：把 Vue2 页面/组件复制进 Vue3 工程后 `npm run dev` 或 `npm run build`
- 影响范围：整页白屏（created/render 抛错）、表格不渲染、对话框不弹、控制台 ElementPlusError 告警

## 逐条清单（现象→改法）

| Vue2 写法 | 不改的后果 | Vue3 改法 |
|---|---|---|
| `slot="header"` / `slot="append"` / `slot="footer"` | 插槽内容不渲染或编译错 | `<template #header>` / `#append` / `#footer` |
| `slot-scope="scope"` | 同上 | `<template #default="scope">` |
| `<template #default="scope" v-if="...">` | **Vue3 禁止 slot template 上写 v-if**，整表渲染失败 | 包一层 `<div v-if="...">...</div>` |
| `:visible.sync="open"` | 对话框不弹 | `v-model="open"`（或组件自定义 `v-model:visible`） |
| `:page.sync` / `:limit.sync` / `:showSearch.sync` | 分页/工具栏失灵 | `v-model:page` / `v-model:limit` / `v-model:showSearch` |
| `@keyup.enter.native` | `.native` 修饰符已删除 | `@keyup.enter` |
| `this.$set(obj, k, v)` | `$set is not a function` | `obj[k] = v` |
| `this.$listeners` | 取到 undefined，事件全断 | 子组件 `emits:[...]` + 父组件 `@xxx` |
| `this.$modal.confirm/loading/msgSuccess/closeLoading` | `$modal is undefined` | `ElMessageBox.confirm` / `ElLoading.service`（返回实例 `.close()`）/ `ElMessage.success` |
| `this.$confirm` / `this.$prompt` / `this.$alert` | 未注册即报错 | `ElMessageBox.confirm` / `.prompt` / `.alert` |
| `this.$store.dispatch('dict/...')` | pinia 工程无 vuex | 删；字典改 `useDict()` 每次拉取 |
| `this.$tab.closePage / closeOpenPage` | 无 tags-view 插件 | `this.$router.back()` / `this.$router.push(path)` |
| `v-hasPermi="['...']"` | 指令未注册告警 | 删（或自实现指令） |
| `size="mini"` / `size="medium"` | element-plus 无此档 | `size="small"` / `size="default"` |
| `type="text"` 按钮 | 文字按钮废弃 | `link` 属性 |
| `el-radio :label="x"` 作选中值 | 3.0 将弃用告警 | `:value="x"` |
| `el-icon-xxx` 字体图标类 | element-plus 无字体图标 | `@element-plus/icons-vue` 组件，`<el-icon><Xxx/></el-icon>` 或 `:icon="Xxx"` |
| `process.env.VUE_APP_BASE_API` | vite 无 process，`process is not defined` | `import.meta.env.PROD ? '/prod-api' : '/dev-api'` |
| `import { isArray } from 'util'` | 浏览器无 Node util | `const isArray = Array.isArray` |
| `this.$options.propsData.check` | Vue3 已删 propsData | `props: ['check']` + `this.check` |
| `import store from '@/store'` | pinia 无默认导出，编译报 `default is not exported` | `import { useUserStore } from '@/store/user'` + `const store = useUserStore()` |
| `import Xxx from '@/components/Xxx'` | vite 不自动解析目录 | 补 `@/components/Xxx/index.vue` |
| `import Xxx from './Xxx'` | vite 不自动补 .vue 后缀 | 补 `./Xxx.vue` |
| `render(h)` + JSX | vite 无 jsx 插件编译失败 | 纯 `h()` 函数重写 |
| `vuedraggable` 默认 slot | Vue3 版列表空白 | `item-key="xxx"` + `<template #item="{ element }">` |
| `dicts: ['sys_xxx']` + `dict.type.sys_xxx` | Vue3 版无该混入 | data 里 `dict: useDict('sys_xxx')`，模板 `dict.sys_xxx` |
| `Treeselect`（@riophae/vue-treeselect） | Vue3 不兼容 | element-plus 原生 `el-tree-select`（`:options` 改 `:data`，配 `node-key`） |
| Options API 里 import 的工具函数在模板用 | `Property "parseTime" was accessed during render but is not defined` | 挂进 `methods: { parseTime, ... }` 或 setup 返回 |
| import 的函数写成 `this.getConfigKey(...)` | `this.getConfigKey is not a function`，created 白屏 | 直接 `getConfigKey(...)` |
| `yyyy-MM-dd`（value-format） | element-plus 用 dayjs，格式错 | `YYYY-MM-DD` / `HH:mm:ss` |

## 复现步骤

1. 前置条件：Vue2 若依页面（如 `views/system/user/index.vue`）复制进 Vue3+vite 工程
2. 操作或命令：`npm run dev` 打开页面；或 `npm run build`
3. 预期结果：页面正常渲染
4. 实际结果：白屏、表格空、控制台 `Unhandled error during execution of created hook` / `$xxx is not a function` / `Property "scope" ... not defined on instance`

## 证据

- 全量排查残留：`grep -rn "\$set\|\$prompt\|\$alert\|slot-scope\|process\.env\|this\.\$modal\|this\.\$tab" views/system views/monitor` 清零后页面恢复渲染。
- 04 工程（8088/9090）实测：用户 12 条、角色 12 条、菜单 10 条、部门 10 条、岗位 4 条、字典 72 条、参数 6 条全部正常显示（含 dict-tag 与分页）。
- 证据归档：`G:\AIrenwu\01_任务归档\2026-12-12_双碳Vue3系统菜单复刻\01_报告\2026-12-12_双碳Vue3系统菜单复刻.md`。

## 根因分析

- 已确认的根因：Vue3 移除 `$set/$listeners/propsData/.native/.sync`，element-plus 改插槽 API 与图标体系，vite 替代 webpack 后失去 `process.env`、require.context、目录/后缀自动解析。
- 排除过的假设：不是构建配置问题（build 通过仍白屏），不是后端问题（接口 200）。
- 问题归属：Vue2→Vue3 生态迁移固有差异，非业务代码引入。

## 最小修复

不引第三方"兼容层"，逐条按上表机械替换；批量改写用 Python 正则（slot-scope→#default、$modal→ElMessage 系、.sync→v-model、.native 删除、mini→small），改完 `grep` 残留清零再验证。

## 验证记录

- [x] 格式化或静态检查：`grep` 残留清零
- [x] 类型检查或编译：不适用
- [x] 单元、集成或端到端测试：04 工程 17 个页面浏览器实测（含数据渲染、分页、字典标签）
- [x] 构建：02/03/04 三套 `npm run build` 通过
- [x] 启动或手动回归：登录、菜单展开、页面跳转、对话框、分页全过

## 可复用规则

迁移一个 Vue2 若依页面到 Vue3 时，按顺序做四步（适用条件：element-ui+webpack → element-plus+vite 的 Options API 页面；不适用：已用 `<script setup>` 的页面）：

1. 先 `grep` 五类残留：`slot=`/`slot-scope=`/`.sync`/`.native`/`$set`，全改掉；
2. 再查 `$modal/$confirm/$prompt/$alert/$store/$tab/$message/$notify` 换 element-plus 对应 API，import 齐全；
3. `process.env.VUE_APP_*` → `import.meta.env.PROD` 分流；`util` 包与目录导入补后缀；
4. Options API 里模板用到的 import 函数全部挂 `methods`；改完先 build 再浏览器过一遍页面。

## 适用范围与不适用范围

- 适用：RuoYi/若依系或同类 element-ui 2.x 管理端迁 element-plus 2.8+；vite 工程。
- 不适用：React/Angular； Composition API 全新编写（无迁移问题）；uni-app（另有单独记录）。

## 剩余风险

`el-radio label` 在 element-plus 2.8 仍兼容但打告警，升级 3.0 前需全量改 `value`；表单构建（拖拽设计器）的级联/上传等高级控件仅静态验证，未逐一交互回归。

## 关联

- 相关记录：[[01-前端/04-框架与组件/经验-Vue3单表审核列表页带练模板与六个高频坑|Vue3 单表审核页带练模板]]
- 相关分类：[[01-前端/08-构建与工程化/README|构建与工程化]]（esbuild/terser 见同日另一条）
- 相关代码、命令或文档：`G:\AIrenwu\01_任务归档\2026-12-12_双碳Vue3系统菜单复刻\01_报告\2026-12-12_双碳Vue3系统菜单复刻.md`；`G:\工程师教学方案\01-总览\04-踩坑清单.md` 坑 30/32
