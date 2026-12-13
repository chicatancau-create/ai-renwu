---
title: "Vue3 重置版菜单是前端硬编码：补菜单改 layout+router，与 sys_menu 无关"
date: 2026-12-12
domain: frontend
category: "框架与组件"
status: verified
severity: low
stack: [vue3, vue-router, element-plus, ruoyi]
tags: [ruoyi, menu, hardcoded, sys_menu]
---

# 问题：改了数据库 sys_menu 菜单没反应，Vue3 版侧边栏缺一堆官方菜单

> `verified`：双碳教学三套 Vue3 工程（Vue3 重置版）实测——改 `sys_menu` 无效，改前端两文件后菜单与官方一致且全页面可用。

## 一句话结论

若依官方 Vue2 版菜单走后端 `getRouters` 动态下发（读 `sys_menu`）；而这个项目的 Vue3 重置版把侧边栏**硬编码**在 `src\layout\index.vue`、路由硬编码在 `src\router\index.js`，根本不调 `getRouters`——所以「菜单少了/改了没反应」时先判架构：硬编码版改数据库是无效功，直接改前端两个文件。

## 触发条件与影响

- 项目或功能：双碳管理系统 Vue3 重置工程（02 完成版/03 初始版/04 冲刺版）
- 环境与版本：Vue 3.4 + vue-router 4 + element-plus 2.8；后端仍是若依 Spring Boot
- 触发条件：用户对照官方截图发现菜单缺项（系统管理/系统工具/系统监控），或期望改 `sys_menu` 加菜单
- 影响范围：菜单与路由全部走前端文件；数据库菜单记录（`carbon.sql:2469`，115=表单构建/116=代码生成/117=系统接口等）一直在，只是没人读

## 复现步骤

1. 前置条件：登录 Vue3 版管理端
2. 操作或命令：往 `sys_menu` 插入/修改菜单记录，刷新页面
3. 预期结果（Vue2 版行为）：侧边栏变化
4. 实际结果：毫无反应；侧边栏只有 `layout/index.vue` 里写死的那几项

## 证据

- `src\layout\index.vue` 的 `el-sub-menu` 全部手写；`src\router\index.js` 的 `children` 全部手写懒加载；全工程无 `getRouters` 调用。
- 按 `carbon.sql:2469` 的 `sys_menu` INSERT 解析菜单树补齐前端后，三套菜单与官方层级一致，04 工程（8088）17 个页面浏览器实测全部渲染。
- 证据归档：`G:\AIrenwu\01_任务归档\2026-12-12_双碳Vue3系统菜单复刻\01_报告\2026-12-12_双碳Vue3系统菜单复刻.md`。

## 根因分析

- 已确认的根因：重置版有意简化（教学工程），砍掉了动态路由/权限体系，菜单走前端硬编码。
- 排除过的假设：不是菜单 SQL 缺记录（SQL 里全在）、不是权限没配（admin 全权限）。
- 问题归属：修改前已有（工程架构设计如此）。

## 最小修复

以 `carbon.sql` 的 `sys_menu` INSERT 为唯一真源解析层级，改两个文件：

1. `src\layout\index.vue`：按层级补 `el-sub-menu` / `el-menu-item`（`index` 填完整路由 path）；
2. `src\router\index.js`：在 layout 的 `children` 里补对应懒加载路由（`meta.title` 与菜单名一致；带参数路由写成 `path: 'xxx/:jobId(\\d+)?'`）。

不碰数据库、不碰后端。

## 验证记录

- [x] 启动或手动回归：04 工程（8088/9090）浏览器实测——菜单层级与官方截图一致；系统管理 9 页、系统工具 3 页、系统监控 6 页全部 200 且数据真实（用户 12 条/字典 72 条/操作日志 4392 条等）
- [x] 构建：三套 `npm run build` 通过
- [ ] 单元、集成或端到端测试：不适用

## 可复用规则

遇到「菜单缺项/改库没反应」先一行判定：`grep -rn "getRouters" 前端src/`——**有**=动态菜单（改 `sys_menu` 或后端）；**无**=硬编码菜单（只改 `layout/index.vue` + `router/index.js`）（适用条件：该项目自有的前端工程；不适用：标准若依 Vue2/未阉割版）。

## 适用范围与不适用范围

- 适用：本项目三套 Vue3 重置工程及其衍生副本。
- 不适用：官方 Vue2 原版（01 竞赛版走动态菜单）；其他独立接了 `getRouters` 的若依工程。

## 剩余风险

硬编码菜单无权限过滤（admin 视角写死），若后续做多角色需补 `v-permission` 或接回动态路由；菜单层级以当前 `carbon.sql` 为准，官方改库不会自动同步到前端。

## 关联

- 相关记录：[[01-前端/04-框架与组件/踩坑-Vue2迁Vue3隐藏雷清单-slot语法与消失的实例API|Vue2→Vue3 隐藏雷清单]]
- 相关分类：[[01-前端/08-构建与工程化/README|构建与工程化]]
- 相关代码、命令或文档：`G:\AIrenwu\01_任务归档\2026-12-12_双碳Vue3系统菜单复刻\01_报告\2026-12-12_双碳Vue3系统菜单复刻.md`；`G:\工程师教学方案\01-总览\04-踩坑清单.md` 坑 28/31
