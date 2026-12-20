---
title: "cc-haha 项目记忆页同一目录因 cwd 大小写敏感列成两个项目"
date: 2026-12-17
domain: common
category: 调试与验证
status: verified
severity: low
stack: [cc-haha, Electron, Windows]
tags: [cc-haha, 项目记忆, 大小写, 路径, 排错]
---

# 问题：cc-haha 记忆设置页出现两个同名项目（g:/airenwu）

## 一句话结论

cc-haha 记忆接口 `/api/memory/projects?cwd=` 按当前会话 cwd **大小写敏感**地推导项目 ID（`g:\airenwu`→`g--airenwu`），与磁盘项目目录 `G--AIrenwu` 不相等；Windows 不区分大小写，两者指向同一 `memory/` 目录，于是同一项目被列成两条。数据无重复，内容共用一份。

## 触发条件与影响

- 项目或功能：cc-haha 桌面端 设置 → 记忆（项目记忆列表）
- 环境与版本：cc-haha 0.9.4，Windows 11
- 触发条件：当前会话 cwd 的字母大小写与 `E:\cc-haha\projects\<项目目录>` 的目录名不完全一致（会话记录里会混杂出现 `g:\airenwu`、`G:\airenwu`、`G:\AIrenwu`）
- 影响范围：仅记忆设置页左侧项目列表重复显示；两条指向同一目录、同一份 `MEMORY.md`，不影响读写

## 复现步骤

1. 前置条件：`E:\cc-haha\projects` 下实际只有一个 `G--AIrenwu\memory`
2. 操作或命令：请求 cc-haha 本地接口 `/api/memory/projects?cwd=g%3A%2Fairenwu`（不带 cwd 时只返回 `G--AIrenwu` 与 `G---------`；`cwd=G%3A%5CAIrenwu` 也只剩一条）
3. 预期结果：同一目录只列一条
4. 实际结果：带小写/混合大小写 cwd 时多返回一条 `g--airenwu`，`memoryDir` 与 `G--AIrenwu` 相同

## 证据

- `GET /api/memory/projects` → 2 个项目（`G--AIrenwu`、`G---------`）
- `GET /api/memory/projects?cwd=g:/airenwu` → 3 个项目，新增 `g--airenwu`（`isCurrent=true`），两条 `memoryDir` 都解析到 `E:\cc-haha\projects\G--AIrenwu\memory`
- 前端 `App-CXLPwunQ.js` 中 `UW.listProjects(cwd)` 的 cwd 取自当前会话 `workDir`；服务端 `FZA/I7a` 用 `Map` 以字符串精确键去重
- 索引库 `sessions.work_dir` 当前会话为 `g:\airenwu`；改为 `G:\AIrenwu` 后接口立刻只返 1 条，但索引器随后按会话 cwd 写回，不可持久

## 根因分析

- 已确认的根因：项目 ID 由 cwd 字符串按大小写敏感方式派生，NTFS 却大小写不敏感，导致同一目录两个 ID
- 排除过的假设：并非多建了目录或记忆文件重复（磁盘只有一个目录）
- 问题归属：环境或依赖（cc-haha 应用行为）

## 最小修复

无数据侧持久修复（改索引库会被索引器写回）。可选方案是改 cc-haha 前端 `listProjects` 按 `memoryDir.toLowerCase()` 去重（已试：语法与样例通过，但用户不需要界面补丁，已还原原文件并删备份）。当前保持原样，用户已接受两个入口。

## 验证记录

- [x] 接口返回对比（不同大小写 cwd）：已验证重复来源
- [x] 磁盘目录核对：只有一个 `G--AIrenwu\memory`
- [x] 前端补丁语法检查与样例数据测试：通过（补丁已回退）
- [ ] 补丁在界面上的实际效果：未验证（用户取消）

## 可复用规则

- 遇到 cc-haha 记忆页同一项目出现两条：先 `ls E:\cc-haha\projects` 确认只有一个目录，再请求 `/api/memory/projects?cwd=<当前会话 workDir>` 对比 `id` 与 `memoryDir`；确认是 cwd 大小写不一致即可判为应用行为，不是记忆数据损坏。
- 不要试图改 `sessions.work_dir` 来消除重复：索引器会按会话 cwd 写回。
- 若将来要修：改 cc-haha 前端资源前先在同目录留 `.bak-日期`，改后 `node --input-type=module --check` 验语法；用户撤回时直接还原并删备份。应用升级/重装会覆盖补丁。

## 适用范围与不适用范围

- 适用：Windows 上 cc-haha 0.9.4 项目记忆页重复项目排查
- 不适用：Linux/macOS 大小写敏感文件系统；其他版本的 cc-haha 如已做大小写归一化则不复现

## 剩余风险

- 记忆页仍显示两条 `g:/airenwu`，后续如 cc-haha 升级可能自行修复或行为变化；升级后若再遇先按上条复核。

## 关联

- 相关记录：[[规则-软件存在性核查-PATH未命中不等于没安装]]
- 相关分类：[[03-通用/03-调试与验证/README|调试与验证]]
- 相关代码、命令或文档：`E:\cc-haha\projects\G--AIrenwu\memory\MEMORY.md`；任务归档 `01_任务归档\2026-12-17_项目记忆合并压缩归类\01_报告\2026-12-17_项目记忆合并压缩归类.md`
