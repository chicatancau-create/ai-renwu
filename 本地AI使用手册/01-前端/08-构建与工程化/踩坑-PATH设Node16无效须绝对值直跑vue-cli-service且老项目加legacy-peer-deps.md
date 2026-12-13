---
title: "PATH 设 Node16 无效，须绝对路径直跑 vue-cli-service；老项目装依赖加 --legacy-peer-deps"
date: 2026-12-12
domain: frontend
category: "构建与工程化"
status: verified
severity: medium
stack: [Vue2, Vue-CLI4, webpack4, Node16, npm]
tags: [node-version, vue-cli, build, legacy-peer-deps]
---

# 问题：PATH 设 Node16 无效，须绝对路径直跑 vue-cli-service；老项目装依赖加 --legacy-peer-deps

## 一句话结论

机器默认 Node26 时，`export PATH=<node16>:$PATH` **不能让 npm 脚本里的 node 走 16**（仍报 `Node.js v26` + `ERR_OSSL_EVP_UNSUPPORTED`）；可靠做法是用 Node16 的 `node.exe` **绝对路径**直接调 `node_modules/@vue/cli-service/bin/vue-cli-service.js build`。另外老 vue-cli4 项目重装依赖必须加 `--legacy-peer-deps`，否则 ERESOLVE 失败。

## 触发条件与影响

- 项目或功能：双碳 GZ031 三个前端（carbon-ui / procurement_vue / data-visual），均为 vue-cli4 + webpack4
- 环境与版本：机器默认 Node v26.13.1；Node16 = `D:/fnm/node-versions/v16.20.2/installation`
- 触发条件：`npm run build:prod` 或 `npx vue-cli-service build`
- 影响范围：整个前端构建；失败时 dist 目录不生成或为空壳

## 复现步骤

1. 前置条件：机器默认 node 为 26，项目为 vue-cli4
2. 操作：`export PATH="<node16>:$PATH" && npm run build:prod`
3. 预期：Node16 构建成功
4. 实际：报 `Node.js v26.13.1` + `error:0308010C:digital envelope routines::unsupported` / `ERR_OSSL_EVP_UNSUPPORTED`

## 证据

- 失败日志末行 `Node.js v26.13.1`、`code: 'ERR_OSSL_EVP_UNSUPPORTED'`（PATH 前已含 node16，仍走 26）
- 改用绝对路径后三端均 `DONE Build complete`
- 依赖重装：直接 `npm-cli.js install` 报 ERESOLVE，加 `--legacy-peer-deps` 后 `added 2070 packages`

## 根因分析

- 已确认的根因：`npm run` 通过 npm 包装器调用 `vue-cli-service`，其 shebang/内部解析仍使用当前 shell 解析到的 node；仅前置 PATH 在部分包装链下不生效，最稳是让 node 直接执行 JS 入口。
- 排除过的假设：非 webpack 配置问题（换 Node16 绝对路径即好）
- 问题归属：环境或依赖

## 最小修复

用绝对路径直跑构建：

```bash
NODE16="D:/fnm/node-versions/v16.20.2/installation"
cd <前端工程>
"$NODE16/node.exe" node_modules/@vue/cli-service/bin/vue-cli-service.js build
```

老项目重装依赖：

```bash
rm -rf node_modules package-lock.json
"$NODE16/node.exe" "$NODE16/node_modules/npm/bin/npm-cli.js" install \
  --registry=https://registry.npmmirror.com --legacy-peer-deps --no-audit --no-fund
```

不影响接口与数据，只影响构建工具链。

## 验证记录

- [x] 构建：三端 carbon-ui(dist1) / procurement_vue(dist2) / data-visual(dist3) 均 `DONE Build complete`，index.html 存在
- [x] 启动或手动回归：构建产物经 Nginx 三站部署，浏览器 8088/8081/8080 均 200

## 可复用规则

- 判断实际 node 版本只认报错日志里的 `Node.js vXX` 行，不看 PATH 设置结果。
- vue-cli4/webpack4 项目在 Node17+ 构建失败时，第一选择是「Node16 绝对路径直跑 vue-cli-service.js」，比调 PATH 稳。
- 老项目（vue-cli4 时代）`npm install` 报 ERESOLVE 时加 `--legacy-peer-deps`；仍不行再核对 node_modules 是否被高版本 node 装成残缺空目录（`@vue/` 为空是典型）。

## 适用范围与不适用范围

- 适用：vue-cli4 / webpack4 项目；Node 多版本共存机器
- 不适用：vite5/新脚手架（本身支持新 Node，无 md4 问题）；pnpm/yarn 项目根因与命令需另写

## 剩余风险

机器默认 Node26 是 DSH 插件要求（engines≥20），不能降到 16，故必须保留绝对路径调用法。

## 关联

- 相关记录：[[踩坑-Node17以上跑vue-cli4报ERR_OSSL_EVP_UNSUPPORTED-用fnm双版本并在项目内固化16]]（讲根因：OpenSSL3 去 MD4）
- 相关分类：01-前端/08-构建与工程化
- 相关代码、命令或文档：`G:\工程师教学方案\07-完成工程\双碳*` 三个前端 vue.config.js（outputDir dist1/2/3）
