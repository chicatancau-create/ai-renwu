---
title: "软件一律装 D 盘（绝对不装 C 盘）；NSIS 用 /D=，安装器无视 /DIR 时先装 C 复制 D 再卸 C"
date: 2026-12-13
domain: common
category: "工程规范与安全"
status: verified
severity: medium
stack: []
tags: [软件安装, D盘, InnoSetup, NSIS, CheatEngine, Argus]
---

# 规则：软件一律装 D 盘（绝对不装 C 盘）；NSIS 用 /D=，安装器无视 /DIR 时先装 C 复制 D 再卸 C

## 一句话结论

用户硬规则：本机安装的软件、工具一律放 D 盘，**绝对不装 C 盘**，不写 `C:\Program Files`。NSIS 安装器用 `/S /D=D:\Program Files\<App>` 指定目录（`/D=` 放参数最后）；Inno Setup 等安装器不认 `/DIR` 时，用「默认装 C → 整目录复制到 D → 卸载 C 副本 → 快捷方式指 D」完成归位。

## 触发条件与影响

- 项目或功能：本机任意软件安装
- 环境与版本：Windows；本次实例 Cheat Engine 7.7（Inno Setup 安装包，6.88 MB）；2026-12-19 补充 Argus 0.9.1（NSIS 安装包，15,117,731 字节）
- 触发条件：①软件默认往 C 盘装；②安装器无视 `/DIR=`；③用户再次强调「绝对不装 C 盘」
- 影响范围：装到 C 盘违反用户规则；`/DIR` 失效会让「直接指定 D 盘」的尝试反复失败

## 复现步骤

1. 前置条件：拿到 Inno Setup 安装包
2. 操作或命令：`CheatEngine-7.7-setup.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /DIR=D:\Tools\CheatEngine77`
3. 预期结果：装到 `D:\Tools\CheatEngine77`
4. 实际结果：退出码 0，但文件落在 `C:\Program Files\Cheat Engine`（换 `/LANG=en`、cmd 传参、清注册表记忆路径均无效）

## 证据

- 多次 `/DIR` 安装后 `Test-Path 'D:\Tools\CheatEngine77\Cheat Engine.exe'` = False，`Test-Path 'C:\Program Files\Cheat Engine\Cheat Engine.exe'` = True；注册表 `Inno Setup: App Path` 指向 `C:\Program Files\Cheat Engine`。
- 2026-12-19 Argus：静默安装默认写到 `C:\Program Files\Argus`；卸载后改用 NSIS 参数 `/S /D=D:\Program Files\Argus` 重装成功，`Test-Path 'D:\Program Files\Argus\argus.exe'` = True、`C:\Program Files\Argus` 不存在；开始菜单快捷方式与卸载注册表 `InstallLocation` 均指向 D 盘。

## 根因分析

- 已确认的根因：该安装包硬编码默认目录或不读取 `/DIR`（具体实现未反编译确认）。
- 排除过的假设：不是参数拼写或引号问题（cmd 与 Start-Process 两种传参都试过）。
- 问题归属：第三方安装器行为

## 最小修复

1. 先查安装器类型与参数：NSIS 用 `/S /D=D:\Program Files\<App>`（`/D=` 必须放参数最后）；Inno Setup 用 `/DIR=`；MSI 用 `INSTALLDIR=` 或 winget `--location`。
2. 若安装器不认 `/DIR`：让安装器默认装到 C → `Copy-Item 'C:\Program Files\<App>' 'D:\Tools\<App>' -Recurse -Force` 整目录复制到 D → 运行 C 盘 `unins000.exe /VERYSILENT` 卸载 C 副本（卸载只清 C，不动已复制的 D 副本）→ 快捷方式 `TargetPath` 指向 D 盘 exe，删除 C 盘开始菜单与 `%TEMP%` 残留。
3. 装完必须核对实际路径、快捷方式、卸载注册表 `InstallLocation` 都在 D 盘，不能只看安装器退出码。

## 验证记录

- [ ] 格式化或静态检查：N/A
- [ ] 类型检查或编译：N/A
- [ ] 单元、集成或端到端测试：N/A
- [ ] 构建：N/A
- [x] 启动或手动回归：D 盘 exe 启动正常；C 盘目录不存在；快捷方式指向 D 盘 exe 且目标存在

## 可复用规则

- 用户规则：软件、工具一律装 D 盘，**绝对不装 C 盘**（系统组件、驱动、必须落系统目录的除外）。
- NSIS 安装器：`/S /D=D:\Program Files\<App>`，`/D=` 放最后且路径不加引号。
- Inno Setup 等安装器不认 `/DIR` 时，标准归位序列＝装 C → 复制到 D → 卸 C → 快捷方式指 D。卸载前务必先复制，否则卸载会连源一起删。
- 部分软件（如 CE 7.7）主 exe 只是启动器，复制后要启动真正的架构 exe（`cheatengine-x86_64.exe`），别被启动器闪退误导。

## 适用范围与不适用范围

- 适用：默认装 C、且 `/DIR` 失效的安装器
- 不适用：MSI（用 `msiexec INSTALLDIR=` 或 winget `--location`）、便携版（直接解压到 D）、必须写系统目录的服务或驱动

## 剩余风险

复制而非注册安装，会导致 D 副本自带的 `unins000` 记录的是 C 路径；卸载 C 后 D 副本没有可用卸载器，后续要移除需手动删目录。系统级组件、驱动不适用本规则。

## 关联

- 相关记录：[[踩坑-CheatEngine中文安装路径致xmlSimple模块找不到]]、[[经验-Argus任务管理器部署与关闭常驻行为]]
- 相关分类：04-工程规范与安全 / 03-调试与验证
- 相关代码、命令或文档：任务报告 `01_任务归档/2026-12-13_CheatEngine升级与D盘归位/01_报告/2026-12-13_CheatEngine升级与D盘归位.md`；`01_任务归档/2026-12-19_Argus任务管理器选型与部署/01_报告/2026-12-19_Argus任务管理器选型与部署.md`
