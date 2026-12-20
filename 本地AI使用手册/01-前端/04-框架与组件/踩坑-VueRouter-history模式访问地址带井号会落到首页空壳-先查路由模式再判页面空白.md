---
title: "Vue Router history 模式访问地址带 #/ 会落到首页空壳：先查路由模式再判页面空白"
date: 2026-12-15
domain: frontend
category: "框架与组件"
status: verified
severity: medium
stack: [Vue3, Vue Router, Vite, Element Plus]
tags: [vue-router, history模式, createWebHistory, hash, 空白页, 路由守卫, 页面验收]
---

# 问题：Vue Router history 模式下用 `#/path` 访问，页面显示首页空壳，被误判为「页面空白」

> `verified`：同一地址去掉 `#/` 后列表、详情、附件下载全部正常，已实测确认。

## 一句话结论

当 `src/router/index.js` 用 `createWebHistory()`（history 模式）时，地址里的 `#/xxx` 不参与路由匹配，浏览器实际请求的是 `#` 前面的路径（如 `/index`），路由落到首页或空壳页；排查「页面空白/待实现」前，先看路由模式和当前 `location.pathname`。

## 触发条件与影响

- 项目或功能：双碳第 5 套 `04-作业冲刺版` 用户端 `procurement_vue`（Vue3 + Vite），T03 政策法规列表页。
- 环境与版本：Vue 3 + Vue Router 4（`createWebHistory()`），Vite 4，部署在 Nginx 静态站点（`try_files $uri $uri/ /index.html`）。
- 触发条件：按 hash 模式的习惯访问 `http://<主机>:<端口>/index#/policyList`（把 `#/` 当路由入口）。
- 影响范围：页面显示 `/index` 对应的首页空壳（「待实现」），看起来像参考代码没被打包或构建产物没加载；会误导验收结论。

## 复现步骤

1. 前置条件：用户端工程路由为 `createWebHistory()`，已构建并由 Nginx 托管。
2. 操作或命令：浏览器打开 `http://<主机>:<端口>/index#/policyList`。
3. 预期结果：进入政策法规列表页。
4. 实际结果：显示 `/index` 首页的空壳内容；Network 里没有加载 `policyList` 页面组件。

## 证据

- 改为访问 `http://<主机>:<端口>/policyList` 后：未登录被重定向到 `/login?redirect=/policyList`；登录后回到列表。
- 列表：15 行/页、共 2 页（第 2 页 1 行，合计 16 条），表头「政策法规标题 / 发布时间」，首行有 Document 图标。
- 详情：点行进 `/policyDetails?listId=1`，标题、发布时间、发布者、富文本正文正常。
- 附件：附件区「共 1 个附件」，文件名已去 UUID 前缀，下载 HTTP 200、353 字节、`%PDF-1.4` 开头。
- 路由守卫：未登录访问 `/policyList` 会被重定向到 `/login?redirect=/policyList`，说明路由本身是通的。

## 根因分析

- 已确认的根因：history 模式按 `location.pathname` 匹配路由，`#` 后的部分不参与匹配；`/index#/policyList` 的 pathname 是 `/index`，命中首页/空壳路由。
- 排除过的假设：不是构建产物缺失（磁盘 `dist2` 中有页面组件代码）、不是 Nginx 404（`try_files` 回退到 `index.html`）、不是浏览器缓存（换路径即正常）。
- 问题归属：环境或使用方式（访问地址写法）问题，代码无需修改。

## 最小修复

不改代码。访问时去掉 `#/`，直接写路由路径：`http://<主机>:<端口>/policyList`。只有当项目明确要求 hash 模式时，才把路由从 `createWebHistory()` 改为 `createWebHashHistory()`（本项目按官方口径保持 history，不采用）。

## 验证记录

- [x] 格式化或静态检查：不涉及
- [x] 类型检查或编译：已构建通过
- [x] 单元、集成或端到端测试：不涉及
- [x] 构建：用户端 `dist2` 已构建
- [x] 启动或手动回归：列表、翻页、详情、附件下载实测通过

## 可复用规则

打开前端页面前，先看 `src/router/index.js` 用的是 `createWebHistory()` 还是 `createWebHashHistory()`：history 模式地址不带 `#`，hash 模式才带 `#/`。遇到「页面空白 / 待实现」时，先看当前 `location.pathname` 是否就是目标路由、Network 是否请求了该页面的组件模块，再怀疑构建或缓存。

## 适用范围与不适用范围

- 适用：Vue Router 4 / Vue Router 3 的 history 模式，Vite 或 webpack 构建后由 Nginx/静态服务器托管的前端。
- 不适用：hash 模式路由（`createWebHashHistory` / `mode: 'hash'`），以及服务端渲染或带 `base` 子路径部署时还需核对 `base` 配置的情况。

## 剩余风险

若将来部署到子路径，需要同时设置 Vite `base` 与 Nginx 的 `try_files` 回退路径；本次未涉及。

## 关联

- 相关记录：[[踩坑-Vite下jsencrypt子路径导入报Missing-specifier-新版包有exports字段须从主入口导入]]
- 相关分类：[[01-前端/04-框架与组件/README]]
- 相关代码、命令或文档：`06-练习工程\00-四套工程\04-作业冲刺版\双碳招投标网子系统\procurement_vue\src\router\index.js`；`05-学员练习区\第5套-生成器冲刺\T03-政策法规.md`；`第5套模块二7题-逐页验收表.md`
