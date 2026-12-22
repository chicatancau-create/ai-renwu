---
title: "Start-Process -Verb RunAs 执行含中文路径的 .ps1 乱码，写临时脚本必须带 UTF-8 BOM"
date: 2026-12-22
domain: common
category: 03-通用/04-工程规范与安全
status: verified
severity: medium
stack: [PowerShell, Windows, 编码, 提权]
tags: [编码, 提权, Start-Process, 中文路径, BOM]
---

# 问题：`Start-Process powershell.exe -Verb RunAs -File xxx.ps1` 执行后，脚本里的中文路径变成乱码

## 一句话结论

PowerShell 5.1 默认按 GBK 读取**无 BOM** 的 UTF-8 脚本文件，中文路径被错误解码（如 `脚本库` → `鑴氭湰搴`），导致找不到文件或命令不存在。写临时 `.ps1` 时必须用 `[IO.File]::WriteAllText($path, $script, (New-Object System.Text.UTF8Encoding $true))` 显式带 BOM。

## 触发条件与影响

- 项目或功能：需要提权执行含中文路径脚本的场景（如 WMI 订阅注册、系统配置修改）。
- 环境与版本：Win11 + Windows PowerShell 5.1（`powershell.exe`），`Start-Process -Verb RunAs` 提权。
- 触发条件：临时 `.ps1` 文件以 UTF-8 无 BOM 写入，且脚本内容包含中文路径或中文字符串。
- 影响范围：提权后的脚本执行失败，报错「无法将...项识别为 cmdlet、函数、脚本文件或可运行程序的名称」，路径显示为乱码。

## 复现步骤

1. 前置条件：用 `Set-Content -Encoding UTF8`（PowerShell 7 默认无 BOM）写一个含中文路径的 `.ps1`。
2. 操作或命令：`Start-Process powershell.exe -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',$path -Verb RunAs -Wait`
3. 预期结果：提权后正常执行。
4. 实际结果：报错「无法将"G:\AIrenwu\鑴氭湰搴揬11_鐢垫簮涓庢父鎴忔ā寮廫..."项识别为 cmdlet...」。

## 证据

同一脚本内容，仅把写入方式改为 `[IO.File]::WriteAllText($path, $script, (New-Object System.Text.UTF8Encoding $true))` 后，提权执行成功，WMI 消费者模板里的中文路径正确显示为 `G:\AIrenwu\脚本库\11_电源与游戏模式\...`。

## 根因分析

- 已确认的根因：PowerShell 5.1 读脚本时，无 BOM 一律按当前 ANSI 代码页（GBK）解码；UTF-8 的中文字节被当 GBK 双字节吃掉半个，破坏路径和引号配对。
- 排除过的假设：不是 `Start-Process -Verb RunAs` 本身的问题；不是路径真不存在；不是执行策略限制。
- 问题归属：本次修改引入（临时脚本编码选择）。

## 最小修复

```powershell
$script = @'
# 脚本内容（含中文路径）
'@
$path = 'C:\Users\Admin\AppData\Local\Temp\xxx.ps1'
[IO.File]::WriteAllText($path, $script, (New-Object System.Text.UTF8Encoding $true))
Start-Process powershell.exe -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',$path -Verb RunAs -WindowStyle Hidden -Wait
```

## 验证记录

- [x] 手动回归：带 BOM 的提权脚本执行后，WMI 消费者模板正确更新，中文路径无乱码。
- [ ] 自动化测试：未做（一次性系统配置）。

## 可复用规则

**任何需要提权执行且含中文路径的临时 `.ps1`，写入时必须显式带 UTF-8 BOM。**
判据：提权脚本报「无法识别为 cmdlet」且路径显示乱码时，先检查文件是否带 BOM。
更省事的办法：临时脚本里避免中文，用环境变量或参数传入路径。

## 适用范围与不适用范围

- 适用：Windows PowerShell 5.1（`powershell.exe`）+ 提权执行含非 ASCII 内容的 `.ps1`。
- 不适用：PowerShell 7（`pwsh`）默认按 UTF-8 读取，无此坑；纯 ASCII 脚本无此坑。

## 剩余风险

若脚本被其他编辑器重新保存，BOM 可能被去掉；提权后窗口标题仍可能显示「管理员: Windows PowerShell 5.1」，这是正常提权行为，与编码无关。

## 关联

- 相关记录：[[踩坑-PowerShell5.1读无BOM的UTF8脚本中文变乱码]]（同一编码坑的另一场景）
- 相关分类：[[03-通用/04-工程规范与安全/README|工程规范与安全]]
- 相关代码、命令或文档：`G:\数据库\AI归档\2026-12-22_屏幕亮度与PowerShell弹窗排查处理\01_报告\2026-12-22_屏幕亮度与PowerShell弹窗排查处理.md`
