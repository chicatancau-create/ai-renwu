---
title: "git push 失败先判代理端口死活，再选代理或直连"
date: 2026-12-13
domain: common
category: "调试与验证"
status: verified
severity: medium
stack: [git, curl, Windows]
tags: [git push, 代理, GitHub, 502, 排障顺序]
---

# 经验：git push 失败先判代理端口死活，再选代理或直连

## 一句话结论

git push 报 `Empty reply from server` / `CONNECT tunnel failed, response 502` / `Failed to connect` 时，先按「探测代理端口是否 LISTEN → 用该端口 curl GitHub 测真实可达性 → 代理死则试直连、直连不通则等代理恢复」的顺序排障，不要盲目重试或改远端配置。

## 触发条件与影响

- 项目或功能：`G:\AIrenwu` 双远端推送（gitcode 直连 + GitHub 走代理）
- 环境与版本：git 2.x；本机代理端口动态变化（本次失效端口已脱敏，占位 `<代理端口>`）
- 触发条件：本机代理重启/换端口后，环境变量 `HTTP_PROXY/HTTPS_PROXY/ALL_PROXY` 仍指旧端口
- 影响范围：push 失败、克隆/拉取失败

## 复现步骤

1. 前置条件：环境变量代理指向某本地端口 `<代理端口>`。
2. 操作：`git push origin main`。
3. 预期：推送成功。
4. 实际：`CONNECT tunnel failed, response 502` / `Empty reply from server`；清掉环境变量直连又 `Failed to connect to github.com:443`（本机直连 GitHub 不通，必须走代理）。

## 证据

- 排障序列（端口值已脱敏）：
  - `netstat -ano | findstr LISTENING` 确认 `<代理端口>` 有监听但 curl 经它访问 GitHub 返回 000/502（代理活着但对 GitHub 出口坏）。
  - 探测常见备用端口（7890/7897 等）均无监听。
  - 代理恢复后同一命令推送成功，远端 hash 与本地一致。
- 结论：故障在「代理对 GitHub 的出口」，不在 git 配置；`git config` 里没有仓库级/全局代理，环境变量才是元凶。

## 根因分析

- 已确认的根因：本地代理进程在但上游出口异常（对 GitHub 返回 502）；环境变量把 git 的流量都引到它。
- 排除过的假设：不是凭据问题（错误发生在连接层）、不是远端仓库问题（gitcode 同 commit 推送成功）。
- 问题归属：环境/依赖（代理出口）。

## 最小修复

等代理恢复后重推；期间不动远端、不重置提交。推送时显式清环境变量试直连仅作对照（本机直连 GitHub 不通，属预期失败）。

## 验证记录

- [x] 推送前 curl 经代理 200（GitHub 可达）
- [x] push 成功
- [x] `git ls-remote` 三处 hash 一致（本地/GitCode/GitHub）

## 可复用规则

1. push 失败先看错误层级：`502`/`CONNECT tunnel` 是代理层，`Could not connect` 是端口/网络层，`403`/`401` 才是凭据层。
2. 排障顺序：①`netstat` 确认代理端口监听；②`curl -x <代理> https://github.com` 测代理→GitHub 真实可达；③`curl --noproxy '*'` 测直连可达性；④按结果选「走代理 / 直连 / 等恢复」。
3. 代理活着但对特定站点 502 ≠ 端口配置错，别乱改 git 远端。
4. 双远端仓库：一个远端成功说明提交本身没问题，另一个失败大概率是网络出口。
5. 校验推送成功只认 `git ls-remote` 的真实远端 hash，不信本地返回码。

边界：本规则针对 Windows 本地代理场景；公司网络/强制 TLS 拦截场景还需看证书报错。

## 适用范围与不适用范围

- 适用：本机代理 + GitHub/境外远端的 push/fetch 失败。
- 不适用：凭据错误（先看 401/403）、远端仓库权限/分支保护问题。

## 剩余风险

代理端口会随软件重启变化，环境变量与实际端口可能长期不一致；建议代理脚本在启动时同步刷新用户级环境变量。

## 关联

- 相关记录：[[踩坑-curl不读Windows系统代理致验代理全测错]]、[[规则-AtomGit与GitHub差异与国内推送判据]]
- 相关代码、命令或文档：仓库根 `README.md`「日常用法」节（双推命令）
