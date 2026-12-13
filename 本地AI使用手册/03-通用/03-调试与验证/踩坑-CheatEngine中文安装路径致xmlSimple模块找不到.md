---
title: "Cheat Engine 装在中文路径下报 xmlSimple 模块找不到"
date: 2026-12-13
domain: common
category: "调试与验证"
status: verified
severity: medium
stack: []
tags: [CheatEngine, 路径编码, Lua, 软件安装]
---

# 问题：Cheat Engine 装在中文路径下，启动报 module 'xmlSimple' not found

## 一句话结论

CE 的 Lua 脚本按安装目录拼 `package.path`，安装路径含中文时路径被解析成 `???`，加载不到 `xmlSimple` 等模块；把 CE 装到纯英文路径即消除。

## 触发条件与影响

- 项目或功能：Cheat Engine 7.6（单机游戏数值修改器）
- 环境与版本：Windows；CE 7.6 装在 `D:\_整理\01-软件\08-游戏与硬件\Cheat Engine 7.6`
- 触发条件：安装目录任一层含中文或其它非 ASCII 字符
- 影响范围：启动即弹错误框 `ceshare.lua ... module 'xmlSimple' not found`，路径里中文显示为 `???`；autorun 里依赖该模块的功能不可用

## 复现步骤

1. 前置条件：把 CE 解压或安装到含中文的目录（如 `D:\_整理\...\Cheat Engine 7.6`）
2. 操作或命令：双击 `Cheat Engine.exe`
3. 预期结果：正常进主界面
4. 实际结果：弹出 `module 'xmlSimple' not found` 错误，搜索路径整段中文变 `???`

## 证据

错误框原文（路径中文被吞成问号，节选）：

```
ceshare.lua 错误...??\Cheat Engine 7.6\Cheat Engine\autorun\ceshare.lua:3:1: module 'xmlSimple' not found
no file 'D:\???\01-???\08-??b???\Cheat Engine 7.6\Cheat Engine\lua\xmlSimple.lua'
...（多条 no file，均含 ???）
```

而 `autorun\xml\xmlSimple.lua` 文件实际存在。

## 根因分析

- 已确认的根因：CE 内嵌 Lua 的模块搜索路径由安装目录拼接，安装路径含非 ASCII 时被解析或传递成问号，`package.path` 指向不存在的路径，`require('xmlSimple')` 失败。
- 排除过的假设：不是缺文件（`autorun\xml\xmlSimple.lua` 确实在）；不是权限问题。
- 问题归属：环境（安装路径选择）

## 最小修复

把 CE 整体迁到纯英文路径（本次 `D:\Tools\CheatEngine77`），快捷方式重指。不影响功能配置。

## 验证记录

- [ ] 格式化或静态检查：N/A
- [ ] 类型检查或编译：N/A
- [ ] 单元、集成或端到端测试：N/A
- [ ] 构建：N/A
- [x] 启动或手动回归：英文路径下启动 `cheatengine-x86_64.exe`，进程存活、窗口标题 `Cheat Engine`，无报错弹窗

## 可复用规则

装 Cheat Engine（以及任何用 Lua `package.path` 按安装目录找模块的软件）时，安装路径不得含中文或其它非 ASCII 字符。判据：启动弹 `module 'xxx' not found` 且报错路径里中文变 `???`，先怀疑路径编码而不是缺文件。

## 适用范围与不适用范围

- 适用：CE 7.x 及同类依赖安装目录拼 Lua 模块路径的软件
- 不适用：模块路径写死绝对路径、不随安装目录变的软件

## 剩余风险

未逐条核验具体是哪个环节把中文转成问号（CE 路径拼接还是 Lua C 层），只验证了「英文路径即正常」。结论对 CE 有效，其它软件按「路径编码」同理推断需各自复核。

## 关联

- 相关记录：[[规则-软件一律装D盘-安装器无视DIR先装C复制D再卸C]]
- 相关分类：03-调试与验证 / 04-工程规范与安全
- 相关代码、命令或文档：任务报告 `01_任务归档/2026-12-13_CheatEngine升级与D盘归位/01_报告/2026-12-13_CheatEngine升级与D盘归位.md`
