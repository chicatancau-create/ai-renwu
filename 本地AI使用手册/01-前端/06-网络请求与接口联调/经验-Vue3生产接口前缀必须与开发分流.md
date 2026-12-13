---
title: "Vue3 生产环境接口前缀必须与开发环境分流"
date: 2026-12-12
domain: frontend
category: "网络请求与接口联调"
status: verified
severity: high
stack: [Vue3, Vite, Axios, Nginx]
tags: [prod-api, dev-api, 生产部署, 404]
---

# 问题：Vue3 生产环境接口前缀必须与开发环境分流

## 一句话结论

开发用 `/dev-api`（Vite 代理），生产必须用 `/prod-api`（Nginx 反代）。`src/utils/request.js` 写成 `import.meta.env.PROD ? '/prod-api' : '/dev-api'`，导出、附件下载、代码生成页也要同样分流，否则生产环境接口全 404。

## 触发条件与影响

- 项目：双碳管理系统 Vue3 作业版（carbon-ui / procurement_vue / data-visual）。
- 环境：开发 Vite 代理 `/dev-api` → 后端；生产 Nginx 只代理 `/prod-api`。
- 影响：若只改 request.js，导出 Excel、附件下载、代码生成等写死 `/dev-api` 的地方仍会 404。

## 复现步骤

1. 三端 request.js 写死 `baseURL: '/dev-api'`。
2. `mvn clean package` 构建 dist，铺到 Nginx。
3. 打开生产站点，接口全部 404。

## 根因分析

- 开发代理与生产代理前缀不同，代码把开发前缀硬编码进了生产。
- 除 request.js 外，还有 35 处导出/下载/生成页直接写死 `/dev-api`。

## 最小修复

- request.js 改 `baseURL: import.meta.env.PROD ? '/prod-api' : '/dev-api'`。
- 导出、附件下载、代码生成页统一用 `(import.meta.env.PROD ? '/prod-api' : '/dev-api') + '/...'`。

## 验证记录

- [x] 构建：dist1/dist2/dist3 均生成，产物 baseURL=`/prod-api`。
- [x] 生产 Nginx：三站首页 200，`/prod-api/login` 200 并拿 token，补货列表 `total=43` 三站通。
- [x] 导出：`POST /prod-api/dc/prewarning/export` 返回 200 + 有效 xlsx。

## 可复用规则

- 任何 Vue3 + Vite + Nginx 项目：开发/生产前缀必须分流，且要全项目 grep 写死的 `/dev-api`，不能只改 request.js。
- 检查命令：`grep -R "'/dev-api" src --include="*.js" --include="*.vue"`，除 vite.config.js 的代理键外都应改为环境感知。

## 适用范围与不适用范围

- 适用：Vite 开发代理 + Nginx 生产反代的双环境项目。
- 不适用：只用单一前缀或后端直连的项目。

## 剩余风险

- 生产环境导出/下载未逐一点击的页面，建议按同一规则全量复查。

## 关联

- 相关任务：`01_任务归档/2026-12-12_双碳教学工程结构与生产交付收口`
- 相关文档：`02-教学总指挥/作业环境速查.md`
