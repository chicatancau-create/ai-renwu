---
title: "Vue3 重置工程复刻若依 Vue2 外观：Element Plus 与 Element UI 的 6 条全局样式差异"
date: 2026-12-16
domain: frontend
category: "CSS与视觉"
status: verified
severity: medium
stack: [Vue3, Element-Plus, Element-UI, SCSS, RuoYi]
tags: [element-plus, element-ui, ruoyi, visual-alignment, table, card, font]
---

# 经验：Vue3 重置工程复刻若依 Vue2 外观，要补 6 条全局样式

## 一句话结论

Element Plus 与 Element UI 在**卡片内容区溢出、表格横向滚动、表头底色、单元格内边距、`.cell` 内边距、body 字体族**这 6 处默认行为不同；只改布局和配色不改这 6 条，页面对不上官方 Vue2 基线（会多出横向滚动条、数字被压两行、行高偏矮、数字偏宽）。

## 触发条件与影响

- 项目或功能：双碳 GZ031 教学工程的 Vue3 重置版（`projects/reference` / `workspace` / `starter`）复刻官方若依 Vue2 管理端外观
- 环境与版本：Vue 3.4 + Element Plus 2.8；对照基线为官方若依 Vue2 + Element UI
- 触发条件：业务页面沿用 `el-card` + `el-row :gutter` + `el-table` 的标准若依写法
- 影响范围：首页卡片、所有列表页表格的观感与滚动行为；不改业务逻辑

## 复现步骤

1. 前置条件：Vue3 + Element Plus 工程，页面用 `<el-card><el-row :gutter="80">…</el-row></el-card>` 与 `<el-table>`。
2. 操作：与官方 Vue2 同视口（如 1262×704）并排比对，读取计算样式。
3. 预期结果：卡片无横向滚动条、表格列超宽时横向滚动、表头浅灰底 40px、单元格行高与官方一致、数字宽度一致。
4. 实际结果：卡片内容区出现横向滚动条；表格列宽合计超出容器时 `overflow-x:hidden` 把数字压成两行；表头白底、行高偏矮；数字比官方宽导致长数字被裁。

## 证据

Element Plus 默认计算样式（实测）：

| 元素 | Element Plus 默认 | 官方 Element UI / 若依 |
|---|---|---|
| `.el-card__body` | `overflow: auto` | `visible` |
| `.el-table__body-wrapper` | 列超宽时 `overflow-x: hidden` | 可横向滚动 |
| 表头 `th` | 白底、无固定高度 | `background:#f8f8f9; color:#515a6e; height:40px; font-size:13px` |
| `td.el-table__cell` | `padding: 8px 0` | `padding: 10px 0` |
| `.el-table .cell` | `padding: 0 12px` | `padding: 0 10px` |
| body 字体 | 继承工程默认（常见 `Microsoft YaHei` 打头） | `Helvetica Neue, Helvetica, PingFang SC, Hiragino Sans GB, Microsoft YaHei, Arial, sans-serif` |

行高差：官方行高 67px，Element Plus 默认 63px（单元格 padding 8 vs 10，加 `.cell` 12 vs 10 的差）。

## 根因分析

- 已确认的根因：Element Plus 重写了卡片内容区与表格容器的 overflow 默认值，且表头/单元格内边距、字体族未沿用 Element UI 的若依覆写。
- 排除过的假设：不是 `el-row` 负 gutter 本身的问题（gutter 是若依标准写法，官方同样有负 margin，只是官方卡片 body 为 `visible` 不裁切）。
- 问题归属：环境或依赖（Element Plus 与 Element UI 的默认差异），非业务代码缺陷。

## 最小修复

在全局样式（如 `src/assets/styles/index.css`）追加，只覆盖样式、不动业务逻辑：

```css
/* 1. 卡片内容区不要裁剪，避免 el-row 负 gutter 撑出横向滚动条 */
.el-card__body {
  padding: 15px 20px 20px 20px;
  overflow: visible;
}
.el-card__header {
  padding: 14px 15px 7px;
  min-height: 40px;
}

/* 2. 表格列超宽时可横向滚动，避免数字被压两行 */
.el-table .el-table__body-wrapper {
  overflow-x: auto;
}

/* 3. 表头浅灰底、40px、13px */
.el-table .el-table__header-wrapper th,
.el-table .el-table__fixed-header-wrapper th {
  background-color: #f8f8f9;
  color: #515a6e;
  height: 40px;
  font-size: 13px;
}

/* 4/5. 单元格与 .cell 内边距对齐官方 */
.el-table td.el-table__cell,
.el-table th.el-table__cell { padding: 10px 0; }
.el-table .cell { padding: 0 10px; }

/* 6. body 字体族对齐官方 index.scss */
body {
  font-family: Helvetica Neue, Helvetica, PingFang SC, Hiragino Sans GB, Microsoft YaHei, Arial, sans-serif;
}
```

另有两条容易漏的**非样式**差异（同一次对齐中发现）：
- 首页排行表若传 `pageSize:100` 会全量返回、表格全展开；官方不传分页参数，后端 PageHelper 默认返回 10 条、表格自带滚动。
- 标签页激活色由若依 store 的 `theme` 内联覆盖为 `#409eff`，不是 CSS 里写的 `#42b983`；照 CSS 抄会得到错误颜色。

## 验证记录

- [x] 格式化或静态检查：不适用
- [x] 类型检查或编译：`vite build` 通过（Node 16.20.2，`NODE_OPTIONS=--max-old-space-size=4096`）
- [ ] 单元、集成或端到端测试：无自动化测试，用浏览器计算样式比对代替
- [x] 构建：三套工程（reference/workspace/starter）均构建通过
- [x] 启动或手动回归：reference 8188 与官方 8088 同视口逐元素比对，22 项一致、控制台 0 报错；销售合同 766 行完整页在样式改动后正常渲染

## 可复用规则

- 用 Element Plus 复刻 Element UI/若依外观时，先补上述 6 条全局样式，再调布局与配色；顺序反了会反复返工。
- 判据用**计算样式 + 同视口截图**逐元素比对（`getComputedStyle` 读 padding/height/overflow/background/font-family/rect），不要只凭肉眼。
- 激活标签色等「内联覆盖」项要去 store/主题配置里查实际值，不能只看 CSS。

## 适用范围与不适用范围

- 适用：Vue3 + Element Plus 工程复刻若依 Vue2 管理端外观；用 `el-card`+`el-row :gutter`+`el-table` 的标准列表页与首页。
- 不适用：原生 Element Plus 全新项目（本就该用 Element Plus 默认）；已自定义整套主题变量的项目需按变量覆盖，不要硬贴这 6 条。

## 剩余风险

未发现已知剩余风险。列表页列数/搜索项数属题面取舍差异，不在本记录范围。

## 关联

- 相关记录：[[02-后端/10-部署与运维/经验-双碳GZ031竞赛端口口径与Nginx三站部署速查]]
- 相关分类：[[01-前端/02-CSS与视觉/README]]
- 相关代码、命令或文档：`G:\工程师教学方案\projects\reference\双碳管理系统\carbon-ui\src\assets\styles\index.css`、`...\src\layout\index.vue`、`...\src\App.vue`；验收表第八节 `learn\set-05\99-内部\第5套模块二7题-逐页验收表.md`
