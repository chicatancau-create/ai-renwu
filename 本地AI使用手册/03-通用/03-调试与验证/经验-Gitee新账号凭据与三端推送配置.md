---
title: "Gitee 新账号凭据存 Windows 凭据管理器并把本地仓库配成三端推送"
date: 2026-12-20
domain: common
category: 调试与验证
status: verified
severity: medium
stack: [git, Gitee, Windows, Git Credential Manager]
tags: [Gitee, 凭据, GCM, 三端推送, pushurl]
---

# 经验：Gitee 新账号登录本机 + 本地仓库三端推送

## 一句话结论

Gitee 不是 GCM 内置 provider，要先 `git config --global credential.https://gitee.com.provider generic`；令牌不要贴进对话/日志，用 `git credential approve` 喂给凭据管理器（Windows 里目标是 `git:https://gitee.com`）；三端推送用 remote 的 `pushurl` 列表（先 ls-remote 验每一端，启用后别用 `--dry-run` 探测，失败会触发 GCM reject 删凭据）。

## 触发条件与影响

- 项目或功能：新注册 Gitee 账号，本机登录；把 GitHub + AtomGit 的仓库同步到 Gitee；本地仓库以后一次 push 推三端
- 环境与版本：Windows 11；git 2.x（GCM `manager`）；Gitee 网页 + API v5
- 触发条件：本机此前没有 `git:https://gitee.com` 凭据，全局 provider 行也被删过
- 影响范围：凭据只落 Windows 凭据管理器；pushurl 列表只影响被改的那个 remote

## 复现步骤

1. 前置条件：`cmdkey /list` 里无 `git:https://gitee.com`；`git config --global --get credential.https://gitee.com.provider` 为空
2. 操作或命令：
   - 用户在自己已登录的 Chrome 里生成私人令牌（权限 `projects`），保存到临时文件
   - 脚本读取临时文件（不打印），`git config --global credential.https://gitee.com.provider generic`
   - `printf 'protocol=https\nhost=gitee.com\nusername=<账号>\npassword=<令牌>\n\n' | git credential approve`
   - 删除临时文件；`cmdkey /list` 查 `git:https://gitee.com`
3. 预期结果：凭据条目出现，之后 `GIT_TERMINAL_PROMPT=0 git ls-remote https://gitee.com/<账号>/<repo>.git` 无需弹窗
4. 实际结果：通过（6 个仓库创建、推送、回读均用该凭据）

## 证据

- `cmdkey /list` → `Target: LegacyGeneric:target=git:https://gitee.com`；原有 gitcode/github/atomgit 三条仍在
- `git config --global --get credential.https://gitee.com.provider` → `generic`
- 三端 ls-remote（5 个本地仓库每个 pushurl）：rc=0，`main` SHA 与本地一致

## 根因分析

- 已确认的根因：Gitee 不在 GCM 内置 provider 列表，不声明 `generic` 会走 OAuth 猜测；本机此前没有 Gitee 凭据
- 排除过的假设：自动化 Chrome 是独立无头实例（独立配置目录），与用户本人 Chrome 不共享登录态 → 不能用它完成登录/令牌页
- 问题归属：环境或依赖（首次接入）

## 最小修复

1. 凭据：`git credential approve` 存入（令牌值只走 stdin，不进命令行/日志/对话）；临时文件随即删除
2. 本地三端推送：给当前用于 push 的 remote 追加 `pushurl`（按顺序，Gitee 排最后），另加名为 `gitee` 的 remote 供 fetch：
   - `git config --add remote.<push远端>.pushurl <第1端>`
   - `git config --add remote.<push远端>.pushurl <第2端>`
   - `git config --add remote.<push远端>.pushurl <第3端>`
   - `git remote add gitee https://gitee.com/<账号>/<repo>.git`
3. 注意：设了 `pushurl` 后 `url` 不再参与 push，所以三端都要显式写进 pushurl；别人的 upstream 不要加进去

## 验证记录

- [x] 凭据落库：`cmdkey /list` 出现 `git:https://gitee.com`，原三端条目未丢
- [x] 端到端：6 个仓库建仓/推送/回读全部通过
- [x] 三端通路：每端 `GIT_TERMINAL_PROMPT=0 git ls-remote` rc=0 且 SHA 一致

## 可复用规则

- 要新接一家 Gitee 账号：先 `cmdkey /list | grep gitee` 看有没有凭据；没有就让用户在本人的 Chrome 生成 `projects` 令牌 → 临时文件 → `git credential approve` → 删文件 → 复核 cmdkey。
- 多 pushurl 的启用前检查：只用 `GIT_TERMINAL_PROMPT=0 git ls-remote <url>` 逐端验证；不要用 `git push --dry-run` 探测（会真走认证，失败时 GCM 会 reject 并删凭据）。
- pushurl 顺序 = 推送顺序：第一个失败后面的不会推，所以先确认每端都通。

## 适用范围与不适用范围

- 适用：Windows + GCM `manager` + 非内置托管站（Gitee/GitCode/AtomGit 等需要 `generic` provider 的）
- 不适用：GitHub（GCM 内置 OAuth）；SSH 协议远端

## 剩余风险

- 令牌存在 Windows 凭据管理器，撤销要到 Gitee 设置里删对应私人令牌
- 多 pushurl 下若某端凭据失效，该端会被 GCM reject（原凭据条目消失），需重填

## 关联

- 相关记录：[[踩坑-Gitee仓库401分不清缺凭据还是缺权限且fill探测会回显密钥]]、[[规则-AtomGit与GitHub差异与国内推送判据]]、[[踩坑-Gitee建仓空仓不能设公开且镜像带refs-pull被拒]]
- 相关分类：[[03-通用/03-调试与验证/README|调试与验证]]
- 相关任务：`01_任务归档\2026-12-20_Gitee新账号登录与三端仓库同步\01_报告\2026-12-20_Gitee新账号登录与三端仓库同步.md`
