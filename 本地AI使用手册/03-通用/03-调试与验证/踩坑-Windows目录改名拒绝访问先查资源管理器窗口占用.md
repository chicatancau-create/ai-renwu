---
title: "Windows 目录改名报 Access denied，先查资源管理器窗口占用"
date: 2026-12-16
domain: common
category: "调试与验证"
status: verified
severity: medium
stack: [Windows, PowerShell]
tags: [目录改名, Access denied, 资源管理器, Shell.Application]
---

# 问题：Windows 目录改名报 Access denied，先查资源管理器窗口占用

## 一句话结论

`Rename-Item` 对某个目录报 `Access to the path ... is denied`、而它内部子目录都能正常改名时，先查是否有资源管理器窗口停留在该目录（或其子目录）；用 `Shell.Application` 把窗口导航走再改名即可，不要先杀进程。

## 触发条件与影响

- 项目或功能：`G:\工程师教学方案` 顶层目录中文化改名（`projects`→`练习工程`）
- 环境与版本：Windows 11，PowerShell 7（`Rename-Item -LiteralPath`）
- 触发条件：资源管理器窗口停在 `projects/workspace`（该子目录刚被改名，窗口仍持旧路径句柄）
- 影响范围：`projects` 顶层目录改名失败（其他顶层 archive/course/learn/logs/tools 均成功），子目录改名不受影响

## 复现步骤

1. 前置条件：资源管理器打开 `G:\工程师教学方案\projects\workspace`
2. 操作：`Rename-Item -LiteralPath 'G:\工程师教学方案\projects' -NewName '练习工程'`
3. 预期：目录改名成功
4. 实际：`Access to the path 'G:\工程师教学方案\projects' is denied.`；同目录下 `official/reference/starter/workspace` 四个子目录都能改名成功

## 证据

- PowerShell 报错：`Rename-Item: Access to the path 'G:\工程师教学方案\projects' is denied.`
- 进程当前目录扫描（Python `NtQueryInformationProcess` 读 PEB）未发现工作目录在 `projects` 内的进程；写文件测试正常（`projects/__t.txt` 可建可删），说明不是写权限/子文件锁。
- `Shell.Application` 列出打开窗口位置：`file:///G:/工程师教学方案/projects/workspace`。
- 用 `$w.Navigate('G:\工程师教学方案')` 把该窗口导航到根目录后，再执行同一 `Rename-Item` 成功，根目录出现 `练习工程`。

## 根因分析

- 已确认的根因：资源管理器窗口停留在待改名目录的子目录，持有 `projects` 目录句柄，阻止目录改名。
- 排除过的假设：不是文件被占用（README.md 可改名）、不是 ACL/权限（写测试正常）、不是进程 cwd（扫描无命中）。
- 问题归属：环境占用（资源管理器窗口），非脚本 bug。

## 最小修复

不改权限、不杀 explorer：用 COM 找到资源管理器窗口并导航离开后再执行 `Rename-Item`。示例：

```powershell
$sh = New-Object -ComObject Shell.Application
$sh.Windows() | ForEach-Object { $_.LocationURL }   # 查打开窗口位置
$sh.Windows() | Select-Object -First 1 | ForEach-Object { $_.Navigate('G:\工程师教学方案') }
Rename-Item -LiteralPath 'G:\工程师教学方案\projects' -NewName '练习工程'
```

## 验证记录

- [x] 格式化或静态检查：不适用（一次性命令）
- [ ] 类型检查或编译：不适用
- [ ] 单元、集成或端到端测试：不适用
- [ ] 构建：不适用
- [x] 启动或手动回归：导航窗口后同一 `Rename-Item` 成功；`Get-ChildItem` 确认 `练习工程` 存在且旧 `projects` 消失

## 可复用规则

- Windows 上目录改名报 `Access denied` 时，先做三步只读排查：①看资源管理器窗口（`Shell.Application.Windows()` 的 `LocationURL`）；②看是否有进程 cwd 在目录内（或子进程打开句柄）；③测试目录内能否新建/改名文件，区分目录句柄占用与文件锁/ACL。
- 资源管理器窗口只是打开在父目录通常不阻止改名；停留在被改目录或其子目录才可能占用。处理优先导航离开，不要直接结束用户进程。
- 改名后原本停在旧路径的资源管理器窗口路径会失效，必要时导航到新路径。

## 适用范围与不适用范围

- 适用：Windows 10/11 上 `Rename-Item`/`Move-Item` 对目录报 `Access denied` 且子目录可改名的场景。
- 不适用：ACL 拒绝、文件被独占打开、目录为 Junction/挂载点或系统保护目录等情况（需另查权限/句柄）。

## 剩余风险

未发现已知剩余风险；改名后旧窗口路径失效属预期，需手工导航到新路径。

## 关联

- 相关记录：[[规则-批量搬迁先patch引用后搬与证据快照排除]]
- 相关分类：[[03-通用/03-调试与验证/README|调试与验证]]
- 相关代码、命令或文档：`G:\AIrenwu\01_任务归档\2026-12-16_双碳教学工程架构迁移与视觉对齐\01_报告\2026-12-16_双碳教学工程架构迁移与视觉对齐.md` 第 6、8 节
