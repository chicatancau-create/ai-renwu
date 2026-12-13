---
title: "Electron 前后台切换验收要走应用自身事件与单实例恢复"
date: 2026-12-02
domain: common
category: "调试与验证"
status: verified
severity: medium
stack: [Electron, Windows, CDP]
tags: [Electron, 低功耗, 自动化验收, 窗口事件]
---

# 问题：外部 Win32 隐藏窗口后，应用内低功耗广播不触发

## 一句话结论

验收 Electron 的“隐藏/最小化后降频”时，外部 `ShowWindow(SW_HIDE)` 只会改变原生可见性，不一定触发 Electron 的 `hide/minimize` 事件；应调用应用自身最小化接口，并用同 profile 第二次启动走 `second-instance → focusMainWindow()` 恢复。

## 触发条件与影响

- 项目或功能：Folia 0.8.2 候选版妙控窗低功耗。
- 环境与版本：Windows 11、Electron 43、CDP 远程调试。
- 触发条件：用 Python/Win32 对主窗口执行 `ShowWindowAsync(hwnd, SW_HIDE)`。
- 影响范围：IPC 只读状态已变成隐藏，但依赖 `hide/minimize` 事件广播的低功耗渲染端收不到通知，出现“主进程说已低功耗、妙控窗仍逐帧”的假故障。

## 复现步骤

1. 启动带 `--remote-debugging-port` 的 Electron 候选版。
2. 在主窗口调用 `window.electron.minimizeWindow()`，妙控窗收到低功耗事件并降到 250ms。
3. 恢复后改用外部 `ShowWindowAsync(hwnd, SW_HIDE)`。
4. 查询 `getRemoteLowPowerState()` 返回 `true`，但 `onRemoteLowPowerChanged` 无事件、DOM 标记与 CSS 未切换。

## 证据

- 应用自身最小化：收到 `remote-low-power-changed(true)`，DOM `data-low-power=true`，CSS 动画/过渡为 0。
- 外部 Win32 隐藏：查询状态为 `true`，但新增监听器收不到任何事件。
- 外部 `SW_RESTORE` 同样不能保证 Electron `restore` 事件；同 profile 第二次启动可触发 `second-instance` 并恢复。

## 根因分析

- 已确认的根因：验收脚本绕过了应用自身窗口动作，原生可见性与 Electron 事件不是同一条保证链。
- 排除过的假设：preload 参数解包、React 订阅竞态、主进程发错 WebContents；应用自身接口路径均正常。
- 问题归属：验收方法问题，不是产品代码缺陷。

## 最小修复

- 隐藏/最小化：调用应用暴露的 `minimizeWindow()` 或等价自身接口。
- 恢复：用相同 `--user-data-dir` 再启动一次 exe，让 `second-instance` 走应用自己的 `focusMainWindow()`。
- 清理阶段的外部 `show` 只用于收尾，不参与验收判定。

## 验证记录

- [x] 静态检查：事件链与 preload 参数解包核对。
- [x] 类型检查或编译：`npm run typecheck` 通过。
- [x] 单元、集成或端到端测试：低功耗针对性 17/17 通过。
- [x] 启动或手动回归：应用自身最小化/单实例恢复后，4fps、CSS 停止、FLAC 连续播放均通过。

## 可复用规则

1. 验 Electron 窗口状态机，优先走应用自身 IPC/菜单动作，不把 Win32 原生操作当等价事件。
2. 只读状态与事件广播要同时验：状态正确不代表通知已发出。
3. 恢复也走应用自身路径；单实例第二次启动是常用且可脚本化的恢复方式。
4. 降频验收要覆盖所有逐帧源；主时钟降频后，切歌/AutoMix 交接时钟可能仍是独立动画源。
5. CPU 对照只能写“进程级短时样本”，不能替代 GPU、耗电或长时间稳定性验收。

## 适用范围与不适用范围

- 适用：Electron 桌面应用、多窗口低功耗/后台节流、CDP 自动化验收。
- 不适用：应用刻意不响应原生隐藏、无单实例锁、或窗口动作由第三方嵌入宿主完全接管的产品。

## 剩余风险

真实 AutoMix/Crossfade 音频交接、HiFi/mpv、托盘隐藏、GPU 与长时间耗电仍需单独验证。

## 关联

- 相关记录：[[踩坑-执行环境Start-Process子进程在工具会话结束时被连带回收]]
- 相关分类：[[03-通用/03-调试与验证/README|调试与验证]]
- 相关代码、命令或文档：`G:\AIrenwu\01_任务归档\2026-12-02_Folia桌面化修复\02_证据日志\最终候选验收\交接修复\final-runtime-verified.json`
