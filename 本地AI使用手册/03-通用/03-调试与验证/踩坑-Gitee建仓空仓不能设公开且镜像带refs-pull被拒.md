---
title: "Gitee 建仓空仓不能设公开且镜像带 refs/pull 被拒（含默认分支被先推分支占用）"
date: 2026-12-20
domain: common
category: 调试与验证
status: verified
severity: medium
stack: [Gitee, git, API v5, Windows]
tags: [Gitee, API, 建仓, 可见性, 默认分支, mirror, refs-pull]
---

# 问题：Gitee 建仓后改公开、改默认分支、mirror 推送连环踩坑

## 一句话结论

Gitee 新建空仓一律私有（`private=false` 不生效），空仓 PATCH 设公开会回 422「空仓库不支持设置为公开仓库」→ 必须先推内容再改公开；PATCH 要 JSON body（urlencoded 报 `name is missing`）；`push --mirror` 后默认分支变成先推到的分支，要 PATCH `default_branch=main` 改回；`clone --mirror` 会带上 `refs/pull/*`，Gitee 拒收隐藏 ref（真实 refs 照常到达）。

## 触发条件与影响

- 项目或功能：Gitee API v5 建仓 + 从 GitHub 镜像同步
- 环境与版本：Windows 11；git 2.x；Gitee 网页/API v5
- 触发条件：用 `POST /api/v5/user/repos` 批量建 6 个空仓后要设可见性与默认分支
- 影响范围：只影响 Gitee 端仓库设置；本地工作区未动

## 复现步骤

1. 前置条件：已有可用 Gitee 令牌（`projects` 权限）
2. 操作或命令：
   - `POST https://gitee.com/api/v5/user/repos`（`name`、`path`、`private=false`、`auto_init=false`）→ 返回 `private=True`
   - 空仓 `PATCH /api/v5/repos/<owner>/<repo>` 带 `private=false` → 422
   - urlencoded 的 PATCH → 400 `{"messages":["name is missing"]}`
   - `git clone --mirror <GitHub URL>` → `git push --mirror <Gitee URL>`
3. 预期结果：建出的仓按指定可见性；默认分支 main；全部 refs 同步
4. 实际结果：空仓全私有；422 后才先推；默认分支被先推分支占用；`refs/pull/1/head` 被拒

## 证据

- 建仓响应：6 仓全部 `private=True`（即使传了 `private=false`）
- 空仓 PATCH：`HTTP 422 {"error":{"base":["空仓库不支持设置为公开仓库"]}}`
- urlencoded PATCH：`HTTP 400 {"messages":["name is missing"]}`；改 JSON body 后 `ok private=False default=main`
- 推送后 3 个仓默认分支为 `cross-platform-app`、`gemini`、`all-contributors/add-8ctsmR`；PATCH `default_branch=main` 后回读 `main`
- CodeWeave mirror 推送：`! [remote rejected] refs/pull/1/head (deny updating a hidden ref)`；其余 9 个真实 refs 全部到达并一致

## 根因分析

- 已确认的根因：Gitee 对空仓的可见性/分支有平台限制；PATCH 接口按 JSON 解析；`--mirror` 会复制 GitHub 的 `refs/pull/*`
- 排除过的假设：不是令牌权限问题（同一令牌建仓/改其他仓正常）；不是网络（重试一致）
- 问题归属：环境或依赖（Gitee 平台行为）

## 最小修复

1. 建仓后先 `git push --mirror`，再 `PATCH`（JSON：`{name, private:false}`）设公开
2. 推完立刻查默认分支：`PATCH` 加 `default_branch:"main"`
3. 镜像后比对 refs 时排除 `refs/pull/*`、`HEAD`、`^{}`（其余应逐条一致）；`refs/pull` 拒收不影响真实分支/标签
4. 大仓库直连克隆失败（`remote end hung up unexpectedly` / `early EOF`）时按 URL 显式挂本机代理重试

## 验证记录

- [x] 建仓/可见性/默认分支 API 回读：5 公开 + 1 私有，6 个 `default_branch=main`
- [x] refs 逐条比对：ai-renwu 2、fullstack-code 3、study-library 2、ai-skills 6、folia-major 221、CodeWeave 9，全部一致

## 可复用规则

- Gitee 建仓顺序固定为：建仓（默认私有）→ 推内容 → PATCH 公开 → PATCH 默认分支。
- 所有 Gitee PATCH 用 JSON body（`Content-Type: application/json`）。
- `git clone --mirror` 迁移后比对 refs 必须排除 `refs/pull/*`、`HEAD`、`^{}`，别把 `refs/pull` 当失败。

## 适用范围与不适用范围

- 适用：Gitee 个人仓库 API v5 + `--mirror` 镜像迁移
- 不适用：GitHub/GitCode 的建仓与可见性规则不同，别套用

## 剩余风险

- Gitee 免费版私有仓数量与单文件/仓库体积限制未逐项核官方文档；本次 6 仓（最大约 196MB .git）未触限

## 关联

- 相关记录：[[经验-Gitee新账号凭据与三端推送配置]]、[[规则-AtomGit与GitHub差异与国内推送判据]]
- 相关分类：[[03-通用/03-调试与验证/README|调试与验证]]
- 相关任务：`01_任务归档\2026-12-20_Gitee新账号登录与三端仓库同步\01_报告\2026-12-20_Gitee新账号登录与三端仓库同步.md`
