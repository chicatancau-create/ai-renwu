---
title: "命令行起终端窗口的五类坑：wt参数顺序、秒退、引号拆参、DPI居中、浮点格式"
date: 2026-12-13
updated: 2026-12-13
domain: common
category: 03-通用/03-调试与验证
status: verified
severity: medium
stack: [Windows, WindowsTerminal, PowerShell, C#, PsExec]
tags: [WindowsTerminal, wt.exe, Start-Process, DPI, csc, 窗口居中]
---

# 问题：用命令行「起一个终端窗口并摆正位置」连环踩五类坑

> 源自「系统维护模式.exe」开发：C# 壳 → wt → pwsh → PsExec → SYSTEM 终端整条链。最终全部解决，成品端到端验证通过。

## 一句话结论

命令行控制终端窗口的坑集中在五处：**wt 顶层参数顺序、wt 秒退特性、含空格路径被数组拆参、DPI 缩放让居中偏移、`{0:D2}` 不能格式化浮点**；逐条修复方式见下，全部实测。

## 触发条件与影响

- 项目或功能：任何「程序 A 自动弹出/摆放终端窗口」的场景（启动器、工具壳、自动化面板）。
- 环境与版本：Windows 11 26H1（1.25 DPI 缩放），WindowsTerminal 1.25.3131.0，PowerShell 7.7，.NET Framework 4 csc.exe。
- 触发条件：`Process.Start("wt.exe", args)` + pwsh + `MoveWindow` 组合。
- 影响范围：窗口弹错位、脚本报"找不到文件"、格式化异常——都是阻塞性小坑，但连起来耗掉 11 轮返工。

## 复现与解法（五坑对照）

| # | 症状 | 根因 | 解法 | 验证 |
|---|---|---|---|---|
| 1 | wt 报 0x80070002「系统找不到指定的文件」，把 `474,186 --size ...` 当命令启动 | `--pos/--size` 是 wt **顶层**参数，必须放 `new-tab` **之前** | `wt --pos X,Y --size C,R new-tab ...` | 通过 |
| 2 | wt 弹出帮助对话框（Usage 窗） | 本机 wt 1.25 不认 `-w -1`（帮助里没列该组合） | 去掉 `-w -1` | 通过 |
| 3 | pwsh 报 "not recognized as the name of a script file"（临时 ps1 明明刚写好） | **wt.exe 是启动器，启动即退**——`WaitForExit()` 立即返回，后续 `File.Delete(tmp)` 抢在 pwsh 读文件前删了它 | 临时文件用固定名，启动后**不删** | 通过 |
| 4 | PsExec 秒退、窗口一闪而过 | `Start-Process -ArgumentList` 数组**不给含空格路径加引号**：`C:\Program Files\...\pwsh.exe` 被拆成 `C:\Program` + `Files\...` | 改用 `&` 调用符让 PowerShell 自动引号化，或手工拼引号 | 通过 |
| 5 | `MoveWindow` 后窗口仍偏左上（1.25 缩放屏） | `Screen.PrimaryScreen.Bounds` 返回逻辑坐标，`MoveWindow` 用另一坐标系，两边不一致 | 统一用 `GetSystemMetrics(SM_CXSCREEN/CYSCREEN)` 与 `MoveWindow` 同坐标系；另外 `Win32_Process` 没有 `MainWindowHandle`，必须用 `Get-Process -Id` 且轮询等句柄（最多 15 秒重试） | 通过（用户确认居中） |
| 6 | `Error formatting a string: Format specifier was invalid` | `"{0:D2}" -f <浮点>`——D 格式仅限整数 | `[math]::Floor($x)` 先转整再格式化 | 通过 |

## 证据

- 全部症状均有用户截图或本机命令输出（0x80070002、wt Usage 帮助窗、pwsh usage、PropertyNotFoundException、CS0016 文件被占用等），完整迭代过程见任务报告。
- 最终端到端：双击 exe → 蓝色 WT 居中 → SYSTEM 终端居中（身份 NT AUTHORITY\SYSTEM）→ 停服务成功 → 到点自动关。

## 根因分析

- 已确认的根因：见上表逐条。
- 排除过的假设：杀软拦截（每次报错都是确定性 API/参数错误，非拦截）；wt 版本 bug（参数顺序是文档语义，非 bug）。
- 问题归属：本次修改引入（新写启动链）+ 环境或依赖（wt 版本行为、DPI 缩放）。

## 最小修复

不涉及业务文件修改；修复全部落在工具自身的启动链代码内（见上表解法列）。

## 验证记录

- [x] 静态检查：csc 编译 0 错误、PSParser tokenize 0 语法错。
- [x] 端到端：用户实测通过（含 SYSTEM 身份、居中、自动回收）。
- [x] 回归：清理旧版残留进程后复测无旧代码干扰。

## 可复用规则

1. **拼 wt 命令行时**：先 `wt --help` 核对本机版本的参数表（版本间行为有差，如 `-w`），`--pos/--size` 永远放子命令前。
2. **起"启动器型"进程（wt/浏览器中转）**：不要 `WaitForExit()` 后立刻清理它引用的文件；临时文件固定名、用后过段时间再删或不删。
3. **ProcessStartInfo.ArgumentList/数组**：含空格路径必须自己加引号，或改 `&` 调用；报"找不到文件"先看是不是被拆参。
4. **窗口居中**：非 DPI-aware 进程里 `GetSystemMetrics` 与 `MoveWindow` 同坐标系，混用 `Screen.Bounds` 会偏；拿别的进程窗口句柄用 `Get-Process -Id .MainWindowHandle`（Win32_Process 无此属性）并轮询等待。
5. **格式化倒计时**：`-f` 里 D/X 等格式符只吃整数，浮点先 `Floor/Round`。
6. 适用条件：本机 Windows 11 + wt 1.25 + PS 7.7；wt 大版本升级后第 1、2 条需重新核对。

## 适用范围与不适用范围

- 适用：命令行/脚本/C# 壳拉起终端窗口、摆位、传脚本的一切场景。
- 不适用：Windows Forms/WPF 自建窗口（有自己的 DPI 处理）、Linux 终端。

## 剩余风险

- wt 升级后 `-w`/`--size` 语义可能变化，重核 `--help`。
- SYSTEM 会话无用户级 wt（WindowsApps 别名只在用户 LOCALAPPDATA），SYSTEM 终端只能 conhost，灰边框无法换肤——已确认属平台限制。

## 关联

- 相关记录：[[踩坑-本机执行环境六个静默陷阱-PS反引号wmic缺失pythonw无stdout]]、[[经验-Chrome158本地扩展验收走CDP管道加载]]（同为"程序拉程序"链路坑）
- 相关分类：03-通用/03-调试与验证
- 相关代码、命令或文档：任务报告 `G:\AIrenwu\01_任务归档\2026-12-13_守护进程体检与超权模式工具\01_报告\2026-12-13_守护进程体检与超权模式工具.md`；工具留档 `G:\AIrenwu\脚本库\13_超权模式\`
