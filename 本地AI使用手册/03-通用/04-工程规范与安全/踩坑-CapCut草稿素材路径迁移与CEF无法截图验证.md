---
title: "CapCut 草稿素材路径迁移与无法截图验证的取证办法"
date: 2026-11-27
domain: common
category: "工程规范与安全"
status: verified
severity: medium
stack: ["CapCut 9.8.0.4213", "Windows", "Python"]
tags: ["CapCut", "剪映", "draft_content.json", "素材路径", "CEF截图全黑", "证据"]
---

# 问题：CapCut 草稿批量生成后，素材路径迁移如何不丢媒体、以及界面无法截图时怎么留证据

## 一句话结论

CapCut 草稿的媒体路径硬编码在 `draft_content.json` 与 `draft_virtual_store.json` 两处（**两处都要改**），改完必须用「JSON 引用完整性 + 路径 exists + 时长对齐」三重校验代替截图验证——因为 CapCut 是 CEF/GPU 渲染，`CopyFromScreen` 与 `PrintWindow(PW_RENDERFULLCONTENT)` 拿到的都是黑屏。

## 触发条件与影响

- 项目或功能：为视频讲解批量生成 11 个 CapCut 工程（`G:\AIrenwu\_work\rickmorty_s1`）
- 环境与版本：CapCut 国际版 9.8.0.4213，草稿根 `E:\CopCut\草稿\CapCut Drafts`
- 触发条件：转码产物原本落在工作区 `G:\...\video\`，按「工作区不留视频」规则要迁到 `D:\AI-Tool-State\<任务>\素材\video\`
- 影响范围：11 个草稿全部指向旧路径，若只删不 patch，打开即「素材丢失」

## 复现步骤

1. 前置条件：草稿已用模板逆向生成，`materials.videos[0].path` 指向工作区 mp4
2. 操作：直接把 mp4 搬到 D 盘，然后打开 CapCut
3. 预期结果：正常打开、主轨道显示视频
4. 实际结果：素材离线，草稿只剩空轨（因为路径仍写 `G:/AIrenwu/...`）

## 证据

- 旧路径在草稿里出现 **两处**：`draft_content.json`（`materials.videos[i].path`）与 `draft_virtual_store.json`（`draft_virtual_store[].value[].file_Path`）。只改前者，素材面板仍显示离线。
- 截图全黑的判据：`CopyFromScreen` 与 `PrintWindow(PW_RENDERFULLCONTENT)` 两种方式非黑像素采样仅 29–37%；UI Automation 取文本元素数 = 0。
- 强证据（替代截图）：CapCut 启动后会**统一回写全部草稿的 `draft_meta_info.json`**（本次 11 个文件同一秒回写），且回写后 `draft_name` / `tm_duration` / `draft_fold_path` / `draft_cover` 均保持正确值 ⇒ 说明工程被正常解析加载。

## 根因分析

- 已确认的根因：CapCut 草稿用绝对路径登记媒体，且登记在两个文件里；虚拟素材库（virtual_store）是素材面板的数据源，与时间线用的 content 分离。
- 排除过的假设：以为 `draft_meta_info.json` 里有路径（没有，只有 draft_fold_path 指向草稿自身目录）。
- 问题归属：环境/工具设计，非代码 bug。

## 最小修复

关闭 CapCut → 两份 JSON 同时做字符串替换（同时处理 `F:/` 与 `F:\` 两种斜杠写法）→ 改完 `json.loads` 复验合法性 → 旧文件备份 **移出草稿目录**（留在目录内会干扰扫描）→ 重启 CapCut。

## 验证记录

- [x] 静态检查：11 个草稿 `json.loads` 全部通过
- [x] 引用完整性：遍历 `tracks[].segments[]` 的 `material_id` 与 `extra_material_refs`，缺失引用数 = 0
- [x] 媒体可达：`materials.videos[0].path` 逐个 `Path.exists()` = True
- [x] 时长对齐：`draft_content.duration` == `segments[0].target_timerange.duration`（11/11）
- [x] 迁移副本：11 个 mp4 逐个 MD5 与源一致
- [x] 注册表：`root_meta_info.json` 的 `all_draft_store` 仍有 14 条（11 新 + 3 原），未被 CapCut 剔除
- [ ] 界面目视：无法完成（截图全黑），只能用上述文件级证据

## 可复用规则

1. 改 CapCut 草稿媒体路径，**必须同时改 `draft_content.json` 与 `draft_virtual_store.json`**，并各备份一份到草稿目录**之外**。
2. CapCut/Electron+CEF 类应用**不要指望截图或 OCR 做验收**：改判「启动后是否回写草稿 meta」「注册表条目是否还在」「引用是否完整」。
3. 迁移大媒体先 `robocopy`，**MD5 全量比对通过后**再删源（本机规则：工作区不留视频，但删之前必须证明副本一致）。
4. 备份文件（`*.bak_*`）不要留在草稿目录内——CapCut 会扫描目录，多余文件可能影响解析。

## 适用范围与不适用范围

- 适用：CapCut 草稿批量生成/迁移、其他把媒体绝对路径写进工程文件的剪辑软件（同类思路）
- 不适用：Premiere/达芬奇（工程格式不同，需另验）

## 剩余风险

CapCut 版本升级后 `draft_content.json` 结构可能变化，本记录基于 9.8.0.4213。界面层是否真的能正常预览与导出，仍需用户实际点开确认一次（这是唯一没被文件证据覆盖的环节）。

## 关联

- 相关记录：[[规则-工作区不留视频-交付即清中间产物]]、[[规则-清理归档前先反查三类引用]]
- 相关分类：`03-通用/04-工程规范与安全`
- 相关代码：`G:\AIrenwu\_work\rickmorty_s1\tools\make_capcut_drafts.py`、`fill_aux.py`、`make_covers.py`

## 补充：迁移后不会再有 meta 回写（2026-11-27 实测）

草稿**首次被 CapCut 加载**时才会全量回写 `draft_meta_info.json`（本次 13:01:32、13:10:20 两次，11 个文件同一秒）。把媒体路径改到新目录后重启 CapCut，**没有产生新的回写**——已登记草稿不会无条件重写。

因此「meta 回写时间戳」只能证明**曾经**被成功加载过，不能用来证明**迁移后**仍然正常。迁移后的验收必须落到：

1. 两份 JSON 的旧路径残留 = 0（全盘 grep）
2. 新路径 `exists()` = True
3. 视频副本 MD5 与源一致
4. 引用完整性（`material_id` / `extra_material_refs` 零缺失）与 duration 对齐仍然成立

界面是否真能预览与导出，仍只能靠用户点一次确认——这是本机截图手段失效后的固有空白，不要用文件证据冒充。
