---
title: "PS 5.1 用 Get-Content 解析 UTF-8 无 BOM 的大 JSON，会把完好文件报成语法错误"
date: 2026-12-14
domain: common
category: 03-通用/04-工程规范与安全
status: verified
severity: medium
stack: [Windows PowerShell 5.1, JSON, 编码, Python]
tags: [编码, JSON, 假失败, 自检脚本, UTF8无BOM]
---

# 问题：190 KB 的 UTF-8 无 BOM 目录 JSON，PS 5.1 报「Invalid object passed in」，自检把好文件判成损坏

## 一句话结论

同一份 JSON，`pwsh 7` 与 Python `json.load` 都能解析出 4 个模型，**Windows PowerShell 5.1 却抛
`Invalid object passed in, ':' or '}' expected. (9746)`**。
不是文件坏了，是 5.1 的 `Get-Content` 默认按系统代码页（936/GBK）解码 UTF-8 无 BOM 文件，
双字节解码会把某些 ASCII 引号字节吞进「汉字」里，JSON 字符串的引号就错位了。
**判据：换解析器就通 = 编码误判；判文件好坏只能让 `ReadAllBytes` + UTF-8 解码说话。**

## 触发条件与影响

- 环境与版本：Windows 11 + Windows PowerShell 5.1（`powershell.exe`）；系统代码页 936。
- 触发条件：文件为 UTF-8 **无 BOM**、含中文或弯引号（`“ ” ‘ ’`）、体积大到几百 KB；
  脚本里用 `Get-Content -Raw | ConvertFrom-Json` 读它。
- 影响范围：**自检脚本报假失败**。本次实际后果是验收脚本把「增强目录」判成「不存在或损坏」，
  14 项里连续挂 4 项（10/14），差点按「目录真坏了」的方向去重建数据。

## 复现步骤

1. 前置条件：准备一个 190 KB 级、UTF-8 无 BOM、内容含中文与弯引号的 JSON（本机为模型目录）。
2. 操作（三种解析器对照同一文件）：
   ```powershell
   # ① PS 5.1 默认
   $raw = Get-Content -LiteralPath $p -Raw
   $raw | ConvertFrom-Json
   # ② PS 7
   pwsh -NoProfile -Command "(Get-Content -LiteralPath '$p' -Raw) | ConvertFrom-Json"
   # ③ Python
   python -c "import json;print(len(json.load(open(r'$p',encoding='utf-8-sig'))['models']))"
   ```
3. 预期结果：三者都解析成功，模型数一致。
4. 实际结果：① 抛 `ArgumentException`；② ③ 正常（模型数 4）。

## 证据

- 异常原文（PS 5.1）：
  ```
  type=ArgumentException
  msg=Invalid object passed in, ':' or '}' expected. (9746): { "models": [ { "slug": "group/...", "display_name": "Routing group 路 GPT 涓诲姏", ...
  ```
  注意异常回显里正文**已经变成乱码**（`·` 变 `路`、中文变 `涓诲姏`）——报错信息本身就在提示「解码错了」。
- 长度指纹：文件 190,047 字节，`Get-Content -Raw` 读出来的字符串只有 **189,541 字符**；
  UTF-8 3 字节汉字被 GBK 折成 ~1.5 个字符，总长必然缩短，与观察一致。
- 反证：同文件 `[IO.File]::ReadAllBytes` + UTF-8 解码后 `ConvertFrom-Json` 成功；
  `pwsh 7`（默认 UTF-8）与 Python 也都成功，模型数 4 三方一致。
- 修前修后：验收脚本改读法后 14/14、随后 18/18，退出码 0；此前 10/14。

## 根因分析

- 已确认的根因：`Get-Content` 不带 `-Encoding` 时按**当前 ANSI 代码页**（936）解码；
  UTF-8 的 3 字节汉字被当 GBK 双字节拆解，会把相邻的 ASCII 字节（包括 `"`、`\`）吞进多字节字符，
  于是 JSON 的字符串边界错位，解析器在第一个被吞掉引号的位置（9746）报语法错。
- 排除过的假设：
  - 不是文件损坏（严格 UTF-8 解码通过，Python/PW7 可解析）；
  - 不是 JSON 语法本身有问题（同文件在另两个解析器下正常）；
  - 不是 BOM 缺失导致（加 BOM 只是让 5.1 自动识别，属绕过而非修根因）。
- 问题归属：环境/脚本写法，非数据问题。

## 最小修复

自检脚本统一走「先取字节，再显式 UTF-8 解码」，不再用 `Get-Content` 直读：

```powershell
function Read-JsonFile([string]$path) {
    $bytes = [IO.File]::ReadAllBytes($path)
    $text  = [Text.Encoding]::UTF8.GetString($bytes)   # GetString 不会产生 BOM 前缀
    $text.TrimStart([char]0xFEFF) | ConvertFrom-Json
}
```

- 兼容 PS 5.1 与 pwsh 7，不必升级解释器；
- 只读路径，不改被测文件；
- 若判断「文件是否本来就是合法 UTF-8」，用严格解码器 `New-Object Text.UTF8Encoding($false,$true)`，非法即抛。

## 验证记录

- [x] 复现：PS 5.1 抛 `ArgumentException`，PW7 / Python 同文件正常（4 个模型）。
- [x] 根因：异常回显正文乱码 + 字符数 189,541 < 字节数 190,047，两条指纹同时成立。
- [x] 修复：改 `Read-JsonFile` 后同文件解析成功，模型数 4。
- [x] 回归：验收脚本 14/14 → 18/18，退出码 0；「增强目录损坏」假失败消失。
- [ ] 未测：`chcp 65001` 是否能让 5.1 的 `Get-Content` 直接读对（会牵连子进程编码，未采纳为方案）。

## 可复用规则

**凡自检/验证脚本要读 JSON、配置、报告这类「自己写、别人读」的文件，读法一律显式 UTF-8 取字节，不用 `Get-Content` 默认解码。**
出现「同一文件换解析器就正常」时，先判编码、再判文件，不要按报错文字去修数据。
顺带一条：**验证脚本自己也会假失败**——它报「文件损坏」时，先确认它能读对，再信它的结论。

## 适用范围与不适用范围

- 适用：PS 5.1 + 中文 Windows + UTF-8 无 BOM 的 JSON/TOML/文本；自检脚本、安装脚本的读取段。
- 不适用：`pwsh 7`（默认 UTF-8，无此坑）；带 BOM 的文件（5.1 会自动识别）；
  纯 ASCII 小文件（碰巧不出错，但不能当证据）。

## 剩余风险

`ConvertFrom-Json` 在 5.1 上对超大文件（几十 MB）有性能与深度限制，
本次文件 190 KB 无问题，更大规模应改用 Python 或 `System.Text.Json`。
另外若文件正被其它进程写入，`ReadAllBytes` 可能读到半截内容——这是另一个问题（需重试），不要用编码结论去解释它。

## 关联

- 相关记录：[[踩坑-GetContent默认按代码页解码致UTF8中文回显乱码]]（同一根因的「回显」形态）、
  [[踩坑-PowerShell5.1读无BOM的UTF8脚本中文变乱码]]（同一族的「.ps1 被解释器解码」形态）、
  [[踩坑-pwsh管道喂python把UTF8中文重编码致JSON假错]]（同一族的「管道重编码」形态）
- 相关分类：[[03-通用/04-工程规范与安全/README|工程规范与安全]]
- 相关代码、命令或文档：`[IO.File]::ReadAllBytes`、`[Text.Encoding]::UTF8.GetString`、`ConvertFrom-Json`；
  本条发现于 Codex 持续模式工具的自检脚本
