---
title: "magpie 签到 parse 失败：plugin-checkin.json 时间戳 \\u002B 双重转义"
date: 2026-12-15
domain: common
category: 调试与验证
status: verified
severity: high
stack: [magpie, Go, JSON, time.Parse, 双重转义]
tags: [magpie, 签到失败, plugin-checkin.json, 双重转义, time.RFC3339, 字节级修复]
---

# 问题：magpie 全部账号签到失败，报 `plugin-checkin.json doesn't parse ... cannot parse "\u002B08:00" as "Z07:00"`

## 一句话结论

magpie 在 `plugin-checkin.json` 里把 `+08:00` 写成了字面 6 字符 `\u002B08:00`（典型双重转义产物），它自己的解析器（大概率是 jsoniter / gjson 之类的高性能库，**没走完整 unicode 解码**）把原始字节直接交给 `time.Parse(RFC3339)` 就报错——备份后**字节级**把 `\u002B08:00` 改回 `+08:00` 即可，其余字段（`msg` 里的中文转义、`\u002B50` 显示串等）一律保留不动。

## 触发条件与影响

- 项目或功能：magpie（`D:\magpie\magpie.exe`）账号面板「立即签到」按钮 / 后台 tick 自动签到
- 环境与版本：Windows 11，magpie 内置 Go 解析器；`C:\Users\Admin\.config\magpie\plugin-checkin.json` 为签到状态持久化文件
- 触发条件：某次签到后 magpie 把 `+` 当成需转义字符做 `\u002B` 转义、写出时又被某层再转义一次，文件里所有 `at`/`claimed` 字段都变成 `2026-12-14T07:43:21.2992982\u002B08:00` 形式
- 影响范围：**该文件里所有账号的签到全部阻塞**，每轮 tick 报同一条错；不影响登录态、不影响网关路由，只影响签到

## 复现步骤

1. 前置条件：`plugin-checkin.json` 的 `at` 或 `claimed` 字段含字面 `\u002B`（6 字符：`5C 75 30 30 32 42`）
2. 操作或命令：magpie 任意账号点「立即签到」，或等后台 tick
3. 预期结果：签到成功 / 返回该账号业务错误（积分耗尽、captcha 等）
4. 实际结果：弹统一 parse 错误，日志 `C:\Users\Admin\AppData\Local\magpie\logs\app.log` 每轮都报：
   ```
   check-in: C:\Users\Admin\.config\magpie\plugin-checkin.json doesn't parse
   (parsing time "2026-12-14T07:43:21.2992982\u002B08:00" as "2006-01-02T15:04:05Z07:00":
   cannot parse "\u002B08:00" as "Z07:00"):
   magpie leaves it as it is and checks in no account of it until it does
   ```

## 证据

- 日志从 **2026-12-14 15:09** 到 **2026-12-15 07:58** 每轮 tick 都报同一条错——证明是文件级持久化错误，不是一次性网络/账号失败
- 读 `plugin-checkin.json`（190 行 / 8525 字节 / 29 个账号条目）：所有 `at` 和 `claimed` 字段值里都含字面 6 字符 `\u002B`
- 修复过程中（中间坏版本 `\u002+08:00`）日志出现 `invalid character '+' in \u hexadecimal character escape`——证实 magpie **每轮 tick 重读文件**，所以热修安全，不必退出 magpie 进程

## 根因分析

- **已确认的根因**：文件里时间戳是双重转义产物。Go 标准 `encoding/json` 本应把 `\u002B` 解码回 `+`，但 magpie 用的解析器在处理 `time.Time` 字段时**没走完整 unicode 解码**，把原始字节交给 `time.Parse(RFC3339)` 报 `cannot parse "\u002B08:00" as "Z07:00"`
- **排除过的假设**：网络问题（其他账号业务错误能正常返回，网关通讯正常）；账号失效（签到文件级错误先于账号逻辑触发）；插件 bug（签到由 magpie 主程序调度，不经插件）
- **问题归属**：magpie 写入端 bug（产生双重转义）+ 解析端 bug（未做完整 unicode 解码）。**具体是写入端哪一层做的转义未定位**——本次只修文件让 magpie 能跑，未根治
- 标【部分验证】：「用的是 jsoniter/gjson 哪个具体解析器」为推断，未在 magpie 源码定位调用栈

## 最小修复

**字节级替换**：把文件里所有字面 6 字符 `\u002B08:00` 改回 `+08:00`，其他字段一律不动。

```python
"""字节级修复：避免任何字符串转义层干扰。"""
PATH = r"C:\Users\Admin\.config\magpie\plugin-checkin.json"

with open(PATH, "rb") as f:
    raw = f.read()

# 目标：5C 75 30 30 32 42 = B（字面 6 字符）
needle = bytes([0x5C, 0x75, 0x30, 0x30, 0x32, 0x42]) + b"08:00"
replacement = b"+08:00"
print(f"found {raw.count(needle)} occurrences")

new = raw.replace(needle, replacement)
with open(PATH, "wb") as f:
    f.write(new)

# 校验：JSON 合法 + 所有时间戳可解析
import json
from datetime import datetime
with open(PATH, "r", encoding="utf-8") as f:
    data = json.load(f)
for k, v in data.items():
    for field in ("at", "claimed"):
        if field in v:
            datetime.fromisoformat(v[field])
print("OK")
```

**改之前必备份**：`cp plugin-checkin.json plugin-checkin.json.bak.YYYYMMDD`（目录里现有 `.bak` 文件是 magpie 自己写的固定后缀，日期后缀不冲突）。

**不需要退出 magpie**：实测每轮 tick 重读文件，热修安全（**自己走 magpie 网关的 Agent 退出它会自断线**，所以这点很关键）。

## 验证记录

- [x] 备份完整性：`plugin-checkin.json.bak.20261215` 8525 字节与原文件一致
- [x] JSON 合法性（修复后）：Python `json.load()` 成功
- [x] 时间戳可解析（修复后）：39 个 `at`/`claimed` 字段全部 `datetime.fromisoformat` 成功（7 位小数 Python 3.11+ 支持）
- [x] magpie 重读文件行为：日志在修复中间态捕捉到 `invalid character '+'` 报错，证实重读
- [x] 端到端签到：用户实测「签到成功了」

## 可复用规则

### 规则 1：处理 JSON 里的 `\uXXXX` 字面转义，别用 Edit 工具，别用 bash 内联 python -c

两个工具都会把 `\u002B` 在参数解析阶段当成 unicode 转义解码成 `+`：

- **Edit 工具**：`old_string="\u002B08:00"` 实际去找的是 `+08:00`，找不到时**退回匹配子串 `B08:00`**，替换后留下 `\u002+08:00`，文件 JSON 非法
- **bash 内联 `python -c "...replace('\u002B08:00', ...)"`**：bash 双引号字符串里 `\u002` 被吃掉，Python 拿到的 needle 是 `B08:00`

**正确做法**：把脚本写到 `.py` 文件里跑，needle 用 `bytes([0x5C, 0x75, 0x30, 0x30, 0x32, 0x42]) + b"08:00"` 显式字节字面量，绕开所有字符串转义层。

### 规则 2：判断「进程每轮 tick 重读文件 vs 内存持有旧 map」的方法

不退出进程热修的风险是「内存里的旧 map 下次写出会覆盖修复」。判据：**修一个中间态进去，看日志下一轮 tick 是否报新错**。如果报新错 ⇒ 重读文件 ⇒ 热修安全；如果还是同一条旧错 ⇒ 内存持有 ⇒ 必须退进程或等它写出。

### 规则 3：保留所有非时间字段的转义

`msg` 字段里的 `\u5DF2\u7B7E\u5230`（中文）、`\u002B50`（「+50 积分」显示串）、`\u00B7`（间隔号 `·`）、`\u0027`（单引号）、`\u0026`（`&`）等**保留不动**——它们是合法 JSON，Python / Go / 任何解析器都能正常 decode，**不进 time.Parse**。修复只动 `at` / `claimed` 字段里 `\u002B08:00` 那一处。

## 适用范围与不适用范围

- **适用**：magpie 签到报 `plugin-checkin.json doesn't parse ... cannot parse "\uXXXX..." as "Z07:00"`；其他 Go 程序遇到「JSON 时间戳字段含字面 `\uXXXX`」的同类 parse 失败可借鉴字节级修复方法
- **不适用**：签到报业务错误（积分耗尽、captcha 拦截、活动未投放）——那是账号层问题，与本文件无关；不适用根因修复（要查 magpie 源码或升级版本）

## 剩余风险

- **根因未根治**：本次只修文件让 magpie 能跑，写入端为什么会产生 `\u002B` 双重转义尚未定位。若下次签到 magpie 再次写出同样格式，问题会复发。届时需看 magpie 源码（项目地址本次未涉及）或升级版本
- **不做的事**：不动 magpie 程序本体、不改其他配置文件、不动 `plugins/` 目录、不退出 magpie 进程
- **复发的快速自检**：用户再遇到签到失败时，先 `head -4 C:\Users\Admin\.config\magpie\plugin-checkin.json` 看时间戳字段是不是又变成 `\u002B08:00` 形式——是的话直接跑上方 Python 脚本，30 秒能修

## 关联

- 相关记录：归档报告 `01_任务归档/2026-12-15_magpie签到parse失败修复/01_报告/2026-12-15_magpie签到parse失败修复.md`
- 相关分类：`03-通用/03-调试与验证`
- 同对象其他记录：[[踩坑-magpie插件更新失败-404是未发布真断点是jsdelivr与raw被重置]]（不同根因，那是更新链 CDN 网络问题，本条是签到状态文件格式问题）
- 相关代码、命令或文档：magpie 程序 `D:\magpie\magpie.exe`；状态文件 `C:\Users\Admin\.config\magpie\plugin-checkin.json`；日志 `C:\Users\Admin\AppData\Local\magpie\logs\app.log`
- 同源踩坑：[[踩坑-Bash内联Python中文正则多层转义漏匹配且反斜杠加中文被吃成BEL]]（bash 内联 Python 吞反斜杠，同族问题不同表现）
