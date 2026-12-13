---
title: "微软预装应用批量清理：先按 A/B/C 分类，再分批提权卸载"
date: 2026-12-13
domain: common
category: "调试与验证"
status: verified
severity: medium
stack: [Windows, PowerShell]
tags: [Windows 预装, 卸载, Appx, Edge, 分类清理]
---

# 经验：微软预装应用批量清理：先按 A/B/C 分类，再分批提权卸载

## 一句话结论

清微软预装应用不能一把梭：先按「消费类（可删）/有副作用（需确认）/系统核心（不可删）」A/B/C 分类，先清零风险的，复扫后再定有副作用的；系统核心组件（PeopleExperienceHost/ParentalControls）微软根本不允许逐用户卸载。

## 触发条件与影响

- 项目或功能：Windows 11 预装应用清理（debloat）
- 环境与版本：Windows 11 26H1（build 28000）、PowerShell
- 触发条件：想清掉系统自带但用不上的应用
- 影响范围：全机预装 Appx 包

## 复现步骤

1. 前置条件：新装/重置的 Windows 11，或想精简系统
2. 操作或命令：`Get-AppxPackage | ?{-not $_.IsFramework -and -not $_.NonRemovable}` 盘点
3. 预期结果：一份可安全清理的清单
4. 实际结果：直接全删会误删系统组件或必需运行时

## 证据

- 本机实测：消费类 22 个 + 2 残留空壳包（`3AD8A913...`/`903DB504.store`）可删；`PeopleExperienceHost`/`ParentalControls` 报 `0x80073CFA`（"此应用是 Windows 的一部分"）删不掉。
- 第二批（Edge/画图/小组件等 7 个）删后商店/编解码器/WebView2/截图/记事本/照片完好。

## 根因分析

- 已确认的根因：预装应用分三类——消费类（纯推广）、有副作用（删了影响某功能）、系统核心（SystemApps，不可逐用户卸载）；不分类直接删会出问题。
- 排除过的假设：不是"删不掉就是 bug"，SystemApps 本就不可删。
- 问题归属：Windows 设计。

## 最小修复

分批提权执行：

```powershell
# 第一批：零风险消费类
$remove = @('Microsoft.BingNews','Microsoft.BingWeather','Clipchamp.Clipchamp',
  'Microsoft.MicrosoftSolitaireCollection','Microsoft.GamingApp','Microsoft.XboxGamingOverlay',
  'Microsoft.YourPhone','Microsoft.Todos','Microsoft.WindowsFeedbackHub',
  'Microsoft.PowerAutomateDesktop','Microsoft.Windows.DevHome', ... )
foreach($n in $remove){
  Get-AppxPackage -Name $n -AllUsers | Remove-AppxPackage -AllUsers -ErrorAction SilentlyContinue
}
# 防重置后装回
Get-AppxProvisionedPackage -Online | ?{$remove -contains $_.DisplayName} | Remove-AppxProvisionedPackage -Online
```

第二批（有副作用）经用户确认后再删；系统核心（`NonRemovable` 或 SystemApps）不动。

## 验证记录

- [x] 清单内包消失，商店/WebView2/编解码器/截图/记事本/照片完好
- [x] 工作区自检 FAIL 0

## 可复用规则

1. **先盘点分类再删**：`Get-AppxPackage | ?{-not $_.IsFramework -and -not $_.NonRemovable}`，按用途分 A（消费可删）/B（有副作用需确认）/C（系统核心不动）。
2. **保留清单**：商店、终端、截图、WSL、全部编解码器（HEVC/HEIF/VP9/Webp）、**WebView2 运行时**（Claude Code/Office 界面渲染靠它）、Office 组件、PowerToys、输入法/语言包。
3. **删不掉的是正常的**：`PeopleExperienceHost`、`ParentalControls` 等 SystemApps 微软不允许逐用户卸载，报 `0x80073CFA` 属正常，留着无害。
4. **防装回**：删 Edge 后要禁 `edgeupdate`/`edgeupdatem` 服务 + 删计划任务 + 设策略 `HKLM\SOFTWARE\Policies\Microsoft\EdgeUpdate` `InstallDefault=0`/`UpdateDefault=0`；但 Windows 月度累积更新仍可能把它当系统组件装回，届时再删。

## 适用范围与不适用范围

- 适用：Windows 11 预装 Appx 应用清理。
- 不适用：传统 Win32 软件（用卸载器/HiBit）、驱动、开发工具链。

## 剩余风险

- Windows 大版本更新可能重新带回部分预装应用。
- 某些编解码器/运行时删了会导致图片视频打不开，务必保留。

## 关联

- 相关记录：[[踩坑-卸载删除软件必须连快捷方式与全部残留一起清干净]]、[[踩坑-NSIS卸载器返回0仍留更新器缓存协议键与ProgramData日志]]
- 相关分类：03-通用/03-调试与验证
- 相关代码、命令或文档：`01_任务归档\2026-12-13_系统预装清理与DeskBox死链\`（含完整清单与脚本）
