---
title: "嵌套 git 仓库被 git add -A 变成 gitlink，且仓库无本地身份时 commit 报 Author identity unknown"
date: 2026-12-20
domain: common
category: 调试与验证
status: verified
severity: low
stack: [git, Windows]
tags: [git, gitlink, 嵌套仓库, commit, user.name, 身份]
---

# 问题：提交整仓改动时被嵌套仓库和无提交身份卡住

## 一句话结论

目录里带 `.git` 的克隆目录（课程项目克隆）被 `git add -A` 时只会变成 160000 的 gitlink（submodule 指针），内容不会入库；用 `git rm --cached -r -f -- <路径>` 撤出暂存（不动工作区）即可。另外该仓库没配本地 `user.name/user.email` 时 commit 报 `Author identity unknown` exit 128——给该仓库 `git config --local` 补上即可。

## 触发条件与影响

- 项目或功能：`G:\fullstack-code` 提交三库重构改动
- 环境与版本：Windows 11；git 2.x
- 触发条件：待提交目录里混有自带 `.git` 的克隆目录；仓库没有本地提交身份（全局也没配）
- 影响范围：只影响这次提交；不会损坏工作区文件

## 复现步骤

1. 前置条件：`git add -A` 后 `git status` 显示 `A` 的目录里有 `.git`
2. 操作或命令：
   - `git ls-files -s | awk '$1=="160000"'` 看被当成 gitlink 的路径
   - `git rm --cached -r -f --pathspec-from-file=<路径清单>`
   - `git commit -m "..."`
3. 预期结果：嵌套目录不入库；commit 成功
4. 实际结果：commit 先报 `Author identity unknown` exit 128；补本地身份后成功，7 个 gitlink 已被撤出

## 证据

- `git add -A` 输出：`warning: adding embedded git repository: ...`（6 个 HealthDietApp + `uni-app/baiyi-training-project-uniapp2`）
- `git commit` 报错：`Author identity unknown ... fatal: unable to auto-detect email address (got '...@...(none)')`，exit 128
- 撤出后 `git ls-files -s | awk '$1=="160000"' | wc -l` → 0；工作区文件仍在（仅从索引移除）

## 根因分析

- 已确认的根因：git 不会把嵌套仓库里的文件当普通文件加入，只会记录一个 gitlink；全局 git 配置里没有 `user.name/user.email`
- 排除过的假设：不是 pre-commit 钩子（`.git/hooks` 无自定义钩子）；不是文件权限
- 问题归属：环境或依赖（git 行为）+ 本次提交前未检查本地身份

## 最小修复

1. 撤出 gitlink：`git rm --cached -r -f -- <路径>`（不动工作区）
2. 补本地身份：`git config user.name <名字>`、`git config user.email <邮箱>`（仅该仓库，不动全局）
3. 重新 `git commit`

## 验证记录

- [x] gitlink 计数 0；提交成功（`2ae138d`）
- [x] 工作区嵌套目录仍在（未跟踪），未被删除

## 可复用规则

- 提交前看 `git add` 是否出现 `warning: adding embedded git repository`；出现就用 `git ls-files -s | awk '$1=="160000"'` 找出来，决定是撤出暂存（`git rm --cached -r -f`）还是真的做 submodule。
- 新仓库 commit 报 `Author identity unknown`：先看 `git config --local --get user.name/user.email`，没有就只在该仓库补 `--local` 身份（先看同工作区其它仓库用的值，保持一致）。

## 适用范围与不适用范围

- 适用：Windows/git 任意版本；目录里混有克隆仓库的提交
- 不适用：本来就打算建 submodule 的场景（那要 `git submodule add` + `.gitmodules`）

## 剩余风险

- 被撤出的嵌套仓库仍是未跟踪目录，后续 `git add -A` 会再次出现 gitlink 警告；如需彻底排除要加 `.gitignore`（未做，待用户决定）

## 关联

- 相关记录：[[踩坑-目录重构改名后gitignore隐私规则失效会推入公开仓库]]
- 相关分类：[[03-通用/03-调试与验证/README|调试与验证]]
- 相关任务：`01_任务归档\2026-12-20_Gitee新账号登录与三端仓库同步\01_报告\2026-12-20_Gitee新账号登录与三端仓库同步.md`
