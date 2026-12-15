---
title: "DeskBox 格子图标删不掉：根因是 widget-layout.json 排序记录死链"
date: 2026-12-13
domain: common
category: "调试与验证"
status: verified
severity: medium
stack: [DeskBox, Windows]
tags: [DeskBox, 死链, 图标, widget-layout, 卸载残留]
---

# 问题：DeskBox 格子图标删不掉：根因是 widget-layout.json 排序记录死链

## 一句话结论

DeskBox 的「我的桌面 / 编程工具 / VPN」等格子是**文件夹映射**而非系统快捷方式；软件卸载后图标仍在，是因为布局文件 `widget-layout.json` 的 `metadata.FileStackGroupOrder` 排序记录里还留着指向已删 .lnk 的死链，DeskBox 拿它兜底渲染图标。

## 触发条件与影响

- 项目或功能：DeskBox 文件夹映射格子（启动器/桌面整理）
- 环境与版本：Windows 11 26H1、DeskBox 1.6.2
- 触发条件：卸载软件后，对应格子里的图标仍显示、删不掉
- 影响范围：所有用 DeskBox 文件夹映射格子的用户

## 复现步骤

1. 前置条件：某软件（如 Edge）在 `E:\DeskBox\<分类>\` 下有 .lnk，且已加入格子
2. 操作或命令：卸载该软件（删掉 .lnk 源文件）
3. 预期结果：格子里图标消失
4. 实际结果：图标仍在，系统快捷方式/注册表都已无残留

## 证据

- `E:\DeskBox\我的桌面\MICROSOFT EDGE.LNK` 已不存在（`Test-Path` False），但格子仍显示 Edge 图标。
- 布局文件 `C:\Users\Admin\AppData\Local\DeskBox\data\widget-layout.json` 中 `metadata.FileStackGroupOrder`（JSON 字符串内再嵌套 JSON 数组）仍含 `Item:E:\\DESKBOX\\我的桌面\\MICROSOFT EDGE.LNK`。
- 删除该排序条目并重启 DeskBox 后图标消失。

## 根因分析

- 已确认的根因：DeskBox 把格子当文件夹映射，但排序信息存在 `widget-layout.json` 的 `FileStackGroupOrder`；源 .lnk 删除后该排序记录成为死链，DeskBox 用它兜底渲染图标。
- 排除过的假设：不是系统桌面/开始菜单快捷方式残留（已全量复查为 0）；不是图标缓存（清缓存无效）。
- 问题归属：DeskBox 产品设计（排序记录与文件状态不同步）。

## 最小修复

用 **Python `json` 库**安全清理：解析 → 递归找 `FileStackGroupOrder` → 对内层字符串 `json.loads` → 过滤掉 `Test-Path` 不存在的条目 → `json.dumps` 写回 → 重启 DeskBox。**改前必备份** `widget-layout.json`（DeskBox 启动会重写它）。

## 验证记录

- [x] 布局引用 120 个快捷方式，死链 0 个
- [x] JSON 校验合法
- [x] 重启 DeskBox 后含 EDGE/mayfly 等死链图标消失

## 可复用规则

1. **DeskBox 格子图标删不掉 → 查 `widget-layout.json` 的 `FileStackGroupOrder`**，不是系统快捷方式。
2. **改这个文件禁用 PowerShell 正则手改**（多层转义 `\u0022` 引号 / `\u7F16` 中文 / `\\` 反斜杠极易破坏 JSON），用 Python `json` 库读写。
3. **判定死链**：把 `Item:` 路径还原后 `Test-Path` 该 .lnk 是否存在；注意大小写（布局存 `POWERTOYS (PREVIEW).LNK`、磁盘可能是 `PowerToys (Preview).lnk`），同一软件可能在多个分类格子。
4. 删除前逐条 `Test-Path` 核实有效项，别按名字一刀切（本次误删 PowerToys/火绒后从备份恢复）。
5. **卸载软件时要清的不止 `FileStackGroupOrder`（2026-12-15 补充，Herdsman 实例）**：同一图标在 `widget-layout.json` 里可能同时有 3 处记录——`items` 数组的 `{path, sortOrder}` 条目、`fileAddedAt` 字典的时间戳键、`FileStackGroupOrder` 里转义成 `\u0022…\u0022` 的字符串元素。本次三处一次清掉、写前 `ConvertFrom-Json` 校验通过、全文检索 `Herdsman` 为 0；**仅删 `.lnk` 是否足够未单独验证**（当时 DeskBox 在运行，配置改在运行中，界面是否即时消失同样未验证）。改前必备份 `widget-layout.json`。

## 适用范围与不适用范围

- 适用：DeskBox 文件夹映射格子的图标/条目删不掉。
- 不适用：系统桌面/开始菜单/任务栏快捷方式（那些直接删 .lnk 即可）。

## 剩余风险

- DeskBox 版本更新后布局结构可能变化，脚本需按当时结构再核。
- 卸载软件后源 .lnk 删除但排序记录残留的问题会复发，需按本方法定期清理。

## 关联

- 相关记录：[[踩坑-卸载删除软件必须连快捷方式与全部残留一起清干净]]、[[工具-网络工具箱四脚本与DeskBox图标入口]]
- 相关分类：03-通用/03-调试与验证
- 相关代码、命令或文档：`01_任务归档\2026-12-13_系统预装清理与DeskBox死链\`（含 Python 清理脚本）
