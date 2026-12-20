---
title: "magpie 隐藏「未设置」Agent 用 settings.json 的 agentsHidden（检测靠安装痕迹）"
date: 2026-12-15
domain: common
category: 调试与验证
status: verified
severity: low
stack: [magpie, settings.json, agentsHidden, WSL]
tags: [magpie, Agent列表, 未设置, agentsHidden, 隐藏, 检测, 卸载残留]
---

# 问题：magpie「使用 / Agent」页「未设置」区挂着不用的 Agent，怎么从列表去掉

## 一句话结论

magpie 的「未设置」区 = 检测到本机有安装痕迹但未接入的 Agent；先删掉它的安装痕迹/配置目录（下次重新检测就不识别了），剩下的用官方隐藏机制——在 `%USERPROFILE%\.config\magpie\settings.json` 写 `"agentsHidden": ["<agent-id>", ...]`（即界面「管理 → 隐藏所选」写同一字段），隐藏后折叠为「已隐藏的 Agent (N 个)」；改完要切换一下 magpie 页面才刷新。

## 触发条件与影响

- 项目或功能：magpie（`D:\magpie\magpie.exe`，源码 `github.com/yetone/magpie`）「使用 / Agent」页
- 环境与版本：Windows 11，magpie 0.1.x（Go + WebView）
- 触发条件：卸载/清理过某些 Agent 后，Agent 页「未设置」区仍有条目；或想让列表干净
- 影响范围：仅 magpie 界面显示；隐藏不影响 Agent 的连接、配置和资源库已给它的内容

## 复现步骤

1. 前置条件：本机存在某 Agent 的安装痕迹（配置目录/可执行文件）但未接入 magpie
2. 操作或命令：打开 magpie「使用 / Agent」页
3. 预期结果：未接入的 Agent 出现在「未设置」区
4. 实际结果：本次红圈 5 项——Claude Code、Air (JetBrains IDEs)、CodeBuddy、Codex · WSL Ubuntu、Claude Code · WSL Ubuntu

## 证据

- 清理前查证：CodeBuddy 只有 `%USERPROFILE%\.codebuddy` 配置残留（131K，无程序）；WSL Ubuntu 内只有 `~/.claude`、`~/.codex`、`~/.agents`、`~/.seedmux` 残留（约 27M，无可用可执行程序）；Claude Code 为桌面版 `D:\Claude Code Haha\Claude Code Haha.exe` 在用；Air 的宿主 IDE（IntelliJ IDEA 2026.3 / PyCharm 2026.3）在
- 清理 `~/.codebuddy` 与 WSL 内 4 个目录后，magpie 重新检测时这 3 项（CodeBuddy、Codex·WSL、Claude Code·WSL）不再出现在列表
- 写入 `agentsHidden` 后切换页面再回 Agent 页截图：原「未设置」5 项消失，底部出现折叠的「已隐藏的 Agent (2 个)」（剩下仍被检测到的 `claude` 与 `air-ide`）
- 源码依据（由 exe 内嵌模块路径 `github.com/yetone/magpie/internal/gui` 定位到公开仓库）：`internal/settings/settings.go` 的 `AgentsHidden []string \`json:"agentsHidden,omitempty"\``；`internal/gui/api.go` 的 `POST /api/agents/arrange` 写 `AgentOrder / AgentsHidden / AgentsShown`；`internal/agent/wsl.go` 的 WSL id 形如 `<id>@wsl:<发行版>`；`internal/agent/air.go` 的 id 为 `air-ide`、`internal/agent/codebuddy.go` 为 `codebuddy`、`claude.go` 为 `claude`

## 根因分析

- 已确认的根因：列表按「检测到的 Agent」生成，「未设置」= 检测到但未接入；隐藏名单是独立的持久化设置 `agentsHidden`
- 排除过的假设：不是必须卸载程序才能去掉——只要清掉被检测的痕迹，重新检测即不再出现；Claude Code / Air 是仍被检测到的在装对象，只能隐藏
- 问题归属：应用正常机制（非 bug）

## 最小修复

备份 `settings.json` 后，向 `%USERPROFILE%\.config\magpie\settings.json` 的 `agentsHidden` 数组加入要隐藏的 agent id（本次先写入 5 个，后收敛为仍存在的 2 个）：

```json
{
  "agentsHidden": ["air-ide", "claude"]
}
```

本次用到的 agent id：`claude`、`air-ide`、`codebuddy`、`codex@wsl:Ubuntu`、`claude@wsl:Ubuntu`。

写入后切换 magpie 侧边栏到别的页面再回 Agent 页（触发 state 重取），新状态才显示。备份：`settings.json.bak.agents-hidden`。

## 验证记录

- [x] 备份完整性：`settings.json.bak.agents-hidden` 存在
- [x] 配置写入：`settings.json` 的 `agentsHidden == ["air-ide","claude"]`
- [x] 界面回归：截图确认 5 项消失、出现「已隐藏的 Agent (2 个)」
- [x] 清理后重新检测：3 个仅剩配置残留的条目不再出现在列表
- [ ] 取消隐藏恢复：未实测（预期：从 `agentsHidden` 去掉对应 id 或删字段后刷新）

## 可复用规则

1. **magpie 隐藏 Agent 只改 `settings.json` 的 `agentsHidden`**（agent id 数组），等价于界面「管理 → 隐藏所选」；不要改程序本体。改前先备份 `settings.json`。
2. **magpie 隐藏只是折叠**：隐藏后折叠为「已隐藏的 Agent (N 个)」，不是删除；要真正消失得让 magpie 检测不到（删痕迹/卸载程序）。
3. **改完 settings.json 要切页刷新**：magpie 当前页不会自动立即更新，切到别的页再回来即可。
4. **判定 WSL 里的 Agent 是否真装了要实跑**：`wsl.exe -d <发行版> -- bash -lc 'which <命令>; <命令> --version'`——`which` 命中 `/mnt/c/...` 的 Windows shim 且执行报 `exec: node: not found` 就不算装了（见关联记录）。

## 适用范围与不适用范围

- 适用：magpie Agent 页「未设置」/已隐藏条目管理；用 settings.json 直接改配置（magpie 的 `settings.Load()` 按文件变化重读，无需重启进程）
- 不适用：要让 Agent 真正接入 magpie（那是另一套连接流程）；删除 magpie 内置支持的 Agent 清单（不存在该操作）

## 剩余风险

- magpie 版本升级后 `agentsHidden` 字段行为若变化需重查源码；本次依据 0.1.x 版本与公开仓库 main 分支
- 隐藏不影响资源库：源码注释称隐藏后「资源库也不再列出它，已给它的内容保留」——未逐项实测

## 关联

- 相关记录：归档报告 `01_任务归档/2026-12-15_清理magpie残留Agent与WSL/01_报告/2026-12-15_清理magpie残留Agent与WSL.md`；同对象记录 [[踩坑-magpie签到parse失败-plugin-checkin时间戳双重转义]]
- 相关分类：`03-通用/03-调试与验证`
- 相关代码、命令或文档：设置文件 `%USERPROFILE%\.config\magpie\settings.json`；magpie 程序 `D:\magpie\magpie.exe`；magpie 源码 `github.com/yetone/magpie`
