---
title: "传统路径与卸载表都查不到的应用先补查 Get-AppxPackage"
date: 2026-12-19
domain: common
category: "调试与验证"
status: verified
severity: low
stack: [Windows 11, PowerShell, Adobe XD]
tags: [软件安装, Appx, Get-AppxPackage, Junction, Adobe XD]
---

# 问题：判断软件是否安装，传统路径和卸载表查不到不等于没装

## 一句话结论

Windows 上查一个软件装没装，`C:\Program Files`、卸载注册表、开始菜单都没找到时，补查 `Get-AppxPackage`——Appx/MSIX 包（如 Adobe XD 58.0.12.9）装在 `C:\Program Files\WindowsApps\<包名>_<版本>_<架构>__<发行者哈希>\`，不在传统目录，也不出现在卸载表里。另：`C:\Users\<用户>\<目录>` 可能是 Junction，判断实体在哪个盘要用 `Get-Item` 看 `LinkType/Target`，不能看路径盘符。

## 触发条件与影响

- 项目或功能：整理 `E:\XD` 时确认本机还能不能做 XD 成品
- 环境与版本：Windows 11 Pro；Adobe XD 58.0.12.9（Appx 包 `Adobe.XD_pc75e8sa7ep4e`）
- 触发条件：`C:\Program Files\Adobe`、`C:\Program Files (x86)\Adobe` 只有 Creative Cloud 组件；`D:\Adobe ps pr ae xd au` 目录名带 xd 但里面只有 PS/PR/AE/AU 2026；`HKLM\SOFTWARE\WOW6432Node\Adobe\XD\58.0` 是空键；卸载注册表搜「Adobe XD」0 命中
- 影响范围：若只按上述结果判断，会误报「XD 未安装、无法真机预览验收」

## 复现步骤

1. 前置条件：无
2. 操作或命令：
   - `Get-AppxPackage -Name 'Adobe.XD' | Select Name,Version,InstallLocation,Status`
   - `Get-ChildItem '<InstallLocation>' -Filter 'XD.exe'`
   - `Get-StartApps | Where-Object {$_.Name -match 'Adobe XD'}`
3. 预期结果：能查到包、可执行文件与开始菜单入口
4. 实际结果：`Version 58.0.12.9`、`Status Ok`；`XD.exe` 149,507,000 字节；开始菜单 `Adobe XD`（AppID `Adobe.XD_pc75e8sa7ep4e!App`）

## 证据

- `Get-AppxPackage -Name Adobe.XD` 输出 `InstallLocation : C:\Program Files\WindowsApps\Adobe.XD_58.0.12.9_x64__pc75e8sa7ep4e`
- `HKLM\SOFTWARE\WOW6432Node\Adobe\XD` 下只有空的 `58.0` 子键，无路径值
- `Get-Item C:\Users\<用户>\.dsh` 显示 `LinkType: Junction`、`Target: D:\DevCache\.dsh`，工具本体实际在 D 盘

## 根因分析

- 已确认的根因：Adobe XD 是 Appx 包安装，Appx 部署在系统盘 `WindowsApps`，不写传统 Program Files，也不在 `Uninstall` 注册表里登记显示名
- 排除过的假设：XD 被卸载（不成立，Appx 状态 Ok）；XD 装在 `D:\Adobe ps pr ae xd au`（不成立，该目录只有 PS/PR/AE/AU 2026）
- 问题归属：环境/认知问题，非本次修改引入

## 最小修复

只读核查，无修改。后续做 XD 文件时直接走 Appx 里的 XD 58 做真机预览，工具链在 `D:\DevCache\.dsh\tools\xd\`（经 `C:\Users\<用户>\.dsh` Junction 访问）。

## 验证记录

- [x] 包信息与状态：`Get-AppxPackage` 返回 `Status Ok`
- [x] 可执行文件存在：`XD.exe` 149,507,000 字节
- [x] 开始菜单入口：`Get-StartApps` 列出 `Adobe XD`
- [x] Junction 判定：`Get-Item` 返回 `LinkType: Junction`，`Target` 指向 `D:\DevCache\.dsh`

## 可复用规则

判断 Windows 软件是否安装，按顺序查：① `where.exe` / `Get-StartApps`；② `C:\Program Files`、`Program Files (x86)` 与用户常改的 `D:\<app>`；③ 卸载注册表（HKLM 与 HKCU 的 `Uninstall` 都查）；④ 仍无 → `Get-AppxPackage -Name '<包名>'` 或 `Get-AppxPackage | Where-Object Name -match '<关键词>'`。另：看到 `C:\Users\<用户>\<目录>` 先 `Get-Item ... | Select LinkType,Target` 看是不是 Junction/符号链接，再断言「东西在 C 盘」。

## 适用范围与不适用范围

- 适用：Windows 10/11 上判断任意软件（尤其 Adobe 系、Store 应用）是否安装、定位其可执行文件
- 不适用：绿色版/便携版（查目录与进程即可）；Appx 包目录属系统保护，不可手改或直接复制运行

## 剩余风险

未发现已知剩余风险。

## 关联

- 相关记录：`经验-XD拖移auto-animate落盘格式用亲笔样本定案与校验器盲区.md`、`经验-XD组件状态与state-transition落盘格式及校验器扩展.md`
- 相关分类：调试与验证
- 相关代码、命令或文档：`G:\AIrenwu\01_任务归档\2026-12-19_XD目录归类与技能路由\01_报告\2026-12-19_XD目录归类与技能路由.md`；`D:\DevCache\.dsh\tools\xd\SCHEMA.md`
