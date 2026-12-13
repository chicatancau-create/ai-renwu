---
title: "Vite 必须设 strictPort 防止端口被占时自动跳端口"
date: 2026-12-12
domain: frontend
category: "构建与工程化"
status: verified
severity: medium
stack: [Vite, Vue3, 端口]
tags: [strictPort, 端口冲突, 8081]
---

# 问题：Vite 必须设 strictPort 防止端口被占时自动跳端口

## 一句话结论

`vite.config.js` 必须设 `strictPort: true`，否则端口被占用时 Vite 会自动跳到下一个端口，导致「8081 打开却是大屏」这类错位。

## 触发条件与影响

- 项目：双碳三套 Vue3 工程同时启动。
- 环境：多前端共用机器，端口容易被占。
- 影响：用户以为开的是用户端 8081，实际看到的是大屏。

## 复现步骤

1. 先启动一个占 8081 的大屏。
2. 再启动用户端（配 8081），Vite 自动跳到 8082 或占用 8081。
3. 浏览器 8081 显示的是大屏，不是用户端。

## 根因分析

- Vite 默认 `strictPort: false`，端口被占会自动顺延，导致端口与项目错位。

## 最小修复

- 所有前端 `vite.config.js` 加 `strictPort: true`，被占时直接失败，提示用户先释放端口。

## 验证记录

- [x] 9 份 vite.config.js 均已加 `strictPort: true`。
- [x] 启动脚本加端口预检，被占会提示 `port xxxx already in use`。

## 可复用规则

- 多前端并行开发时，一律 `strictPort: true`，不要让 Vite 自动跳端口。
- 配套：启动脚本先做端口预检，失败即提示。

## 适用范围与不适用范围

- 适用：Vite 开发服务器、多前端并行。
- 不适用：生产 Nginx 部署（由 Nginx 配置决定）。

## 剩余风险

- 端口被占时启动会失败，需要用户先停掉占用进程。

## 关联

- 相关任务：`01_任务归档/2026-12-12_双碳教学工程结构与生产交付收口`
- 相关配置：各前端 `vite.config.js`
