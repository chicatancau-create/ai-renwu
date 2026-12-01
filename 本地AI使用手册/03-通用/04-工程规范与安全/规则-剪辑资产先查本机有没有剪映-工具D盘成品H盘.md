---
title: 规则-剪辑资产先查本机有没有剪映-工具D盘成品H盘
status: verified
category: 03-通用/04-工程规范与安全
created: 2026-11-28
severity: medium
verified_by: 2026-11-28 瑞克和莫蒂 S01E01 精讲成品迁移（四件成片 1105.5MB 迁 H 盘，MD5 双向核对，原地删 18 个 mp4 释放 D 2.14GB / G 2.65GB）
tags: [剪辑, 磁盘分工, CapCut, 剪映, 成品迁移, MD5核对]
---

# 规则：剪辑工具与素材放 D 盘、成品放 H 盘、先查本机到底装没装剪映

## 一、规则本体

用户 2026-11-28（m03336）定下的长期规则，原文：

> 「你的那些剪辑工具全部放在D盘，用于剪辑的东西全部放D盘……那你就会把本次内容完全放进H盘剪映当中的那个成品里面……你把原先地方的那些呃东西全删了。就是成品视频删了，然后你要保留那些能重复利用的东西，尽量避免空间的挤占，因为的话，D盘快满了，而H还有空间」

拆成三层分工：

| 层 | 落点 | 内容 |
|---|---|---|
| 工具层 | `D:\AI-Tool-State\<任务>\` | 渲染脚本、Python venv、FFmpeg、渲染中间目录（seg / mix.wav / video_silent）、BGM 曲库、配音 wav；模型放 `D:\Models\` |
| 可复用资产 | D 盘 + 工作区归档各一份 | `timeline.json`、`ass`/`srt`、`_audit_*.json`、封面 `jpg`、片头片尾模板 mp4、生成脚本 |
| 成品视频 | `H:\视频\成品\<内容名>\` | 册内固定 `成片\`（mp4）/ `封面\`（横屏·竖屏·通用）/ `发布\`（发布文案 + `_清单_成品MD5.csv`） |

## 二、先查清「H 盘剪映成品目录」到底在哪（关键前置）

**不要按字面找目录名。** 本次全盘（C/D/E/F/G/H，depth 3–4）搜 `成品|剪映|Jianying` 只命中三个无关项；当时 H 盘根本没有叫「剪映」或「成品」的目录。→ 已按「用既有导出习惯反推」落到 `H:\视频\CopCut\` 交付，随后用户同意**新建正式目录 `H:\视频\成品\`** 并定规「按内容单独成册、各册独立」，交付已迁入；`H:\视频\CopCut\` 保留用户自己的两个历史成片不动。

正确做法是**用既有导出习惯反推落点**：H 盘全盘只有 3 个 mp4，其中 `H:\视频\CopCut\平凡的一天_精剪v6.mp4`（397.75MB）与 `网店商品短视频（1202 周金炜）.mp4`（314.60MB）的名字与 E 盘 CapCut 草稿名一一对应 → 说明「CapCut 导出 → `H:\视频\CopCut`」是用户既有习惯，成品落这里。

**同时要核实本机装的是什么软件**（用户口语「剪映」常指 CapCut）：

```powershell
# 注册表三处 Uninstall 键
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
  'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
  'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
  Where-Object { $_.DisplayName -match '剪映|Jianying|CapCut' } | Select DisplayName,InstallLocation
```

本次结果：**注册表零命中，本机只装了 CapCut 9.8.0.4213（`D:\CapCut\CapCut.exe`），没有剪映 JianyingPro。**

三个容易误判的假信号，都别当证据：
- `E:\剪影\预存\JianyingPro Presets` —— CapCut 沿用了剪映的预设目录名；
- `C:\Users\Admin\AppData\Local\JianyingHubMCP`（v0.8.87 / 端口 19877 / 日志天天在写）—— 是剪映 Hub 的 MCP 通道，可能是手机端/云端在用，不代表本机装了客户端；
- `D:\AI-Tool-State\vlog-tools\pylibs\pyJianYingDraft` —— 只是个 Python 库。

## 三、迁移的正确顺序（顺序错了会白拷一遍）

1. 建目标目录，拷入成片与封面；
2. **逐件 `Get-FileHash -Algorithm MD5` 与源双向比对**，全部一致才进下一步；
3. 删源：D 盘 `输出_*\*.mp4` + 工作区归档成品目录里的 mp4（**只删 mp4**，`ass`/`srt`/`timeline`/`_audit`/封面 jpg / 品牌模板 / 脚本全留）；
4. 复核：目标目录文件数与总体积、`Get-PSDrive` 前后空闲差值；
5. 在目标目录补 `发布文案_*.md`（标题/简介/BGM 署名）和 `_清单_*.csv`（含 MD5），用户拿过去就能发。

本次实测：D 盘 96.3 → 98.4GB、G 盘 62.1 → 64.7GB 空闲，H 盘 249.2GB。

## 四、两个绝不能顺手删的

- **CapCut 草稿引用的源媒体**：`draft_content.json` 的 `materials.videos[].path` 与 `draft_virtual_store.json` 的 `file_Path` 双份记录，删了草稿丢素材。
- **`D:\AI-Tool-State\<任务>\_env`**：57,195 文件 7.7GB 的 venv（torch+cu128 / F5-TTS / faster-whisper），重装要几小时。

## 五、附带教训：删前先看清单，别把「历史版本」当垃圾

本次 G 盘成品目录里堆了同一集的 **10 个 mp4**（四代版本谱系：v1 无字幕 → v2/v3 → v3.2 → 品牌版）。「删成品」时容易只想到最新四个，遗留旧版本仍占 2.7GB。**迁移即全谱系清理的时机**——反正 H 盘只留最终交付版。

## 六、关联

- 全局记忆：`rule-video-editing-assets-and-outputs.md`、`reference-capcut-not-jianying-paths.md`
- 用户级规则：`D:\DevCache\.dsh\AGENTS.md` 第三节「剪辑项目的磁盘分工」
- 相关：[[规则-工作区不留视频-交付即清中间产物]]、[[规则-AI模型统一存放D盘Models目录]]、[[踩坑-CapCut草稿素材路径迁移与CEF无法截图验证]]
- 项目记录：`G:\AIrenwu\01_任务归档\2026-11-27_瑞克莫蒂S01视频讲解准备\02_证据日志\第一集成品交付核对表_精简版.md` 第十二节
