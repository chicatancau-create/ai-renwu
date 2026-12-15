# magpie 签到失败：plugin-checkin.json 时间戳 \u002B 双重转义

- 开工日期：2026-12-15
- 最后更新：2026-12-15
- 标签：magpie / 签到 / Go 时间解析 / 双重转义 / 单文件热修
- 验证状态：【已验证】
- 一句话总结：所有账号点「立即签到」失败的根因是 `plugin-checkin.json` 里 39 处时间戳的 `+08:00` 被双重转义成字面 6 字符 `\u002B08:00`，Go 端解析器未把 `\u002B` 还原为 `+` 直接交给 `time.Parse(RFC3339)` 报错；备份后字节级把 `\u002B08:00` 改回 `+08:00`，用户实测签到成功。

## 目标与结论

用户截图：magpie（`D:\magpie\magpie.exe`）账号面板，每个账号点「立即签到」都弹同一个错：

```
周末愉快あ 签到失败: C:\Users\Admin\.config\magpie\plugin-checkin.json doesn't parse
(parsing time "2026-12-14T07:43:21.2992982\u002B08:00" as "2006-01-02T15:04:05Z07:00":
cannot parse "\u002B08:00" as "Z07:00"):
magpie leaves it as it is and checks in no account of it until it does
```

结论：根因不是网络、不是账号、不是插件，是 magpie 在 `plugin-checkin.json` 里写出了一种它自己读不回来的时间戳格式——**双重转义**。修复只需把字面 6 字符 `\u002B08:00` 改回真字符 `+08:00`，保留其他全部字段不动。

## 核心方案与决策

1. **取证**：
   - 日志 `C:\Users\Admin\AppData\Local\magpie\logs\app.log` 从 **2026-12-14 15:09** 到 **2026-12-15 07:58** 每轮 tick 都报同一条错——证明是持久化的文件级错误，不是一次性失败。
   - 读 `C:\Users\Admin\.config\magpie\plugin-checkin.json`（190 行 / 8525 字节 / 29 个账号条目），发现**所有** `at` 和 `claimed` 字段的时间戳都是 `2026-12-14T07:43:21.2992982\u002B08:00` 形式——`+` 被写成了字面 6 字符 `\u002B`。
2. **根因推断**：典型的「写入时把 `+` 当需转义字符做 `\u002B` 转义、写出后又被某层再转义一次」的双重转义。Go 标准 `encoding/json` 应能把 `\u002B` 解码回 `+`，但 magpie 用的解析器（大概率是 jsoniter / gjson 之类的高性能库）在处理 `time.Time` 字段时**没走完整 unicode 解码**，把原始字节直接交给 `time.Parse(RFC3339)` 就报这个错。这是推断，未在 magpie 源码里定位到具体调用栈，标【部分验证】。
3. **最小修复**：只改时间戳字段里的 `\u002B08:00` → `+08:00`。`msg` 字段里的 `\u5DF2\u7B7E\u5230`（中文）、`\u002B50`（「+50 积分」显示字符串）、`\u00B7`（间隔号）、`\u0027`（单引号）等**保留不动**——它们是合法 JSON，且不进 `time.Parse`。
4. **是否退出 magpie**：用户反馈「我自己就走 magpie 的 3425 网关，退了它我自己就断线」——所以**不能退出 magpie**，只能热修。Plan 子代理审查时提示过风险「运行中的 magpie 内存里持有旧 map，下次写出会覆盖修复」，但实测日志证明 magpie 是**每轮 tick 重读文件**的，热修安全。

## 踩坑记录

### 坑 1：Edit 工具的 `replace_all` 在处理反斜杠转义时不是字面匹配

- **现象**：`Edit(old_string="\u002B08:00", new_string="+08:00", replace_all=true)` 报「successfully replaced」，但 Read 发现文件里变成 `\u002+08:00`（少了 `B`，`\u002` 残留），JSON 非法。
- **根因**：Edit 工具在参数解析阶段把 `\u002B` 当成 unicode 转义解码成了 `+`，所以 old_string 实际去找的是 `+08:00`，而文件里 `+08:00` 不存在（都是 `\u002B08:00`）→ 工具又退回匹配子串 `B08:00`，命中后替换为 `+08:00`，留下 `\u002+08:00`。
- **解法**：放弃 Edit，改用 Python 脚本按**字节级**替换，needle 用 `bytes([0x5C, 0x75, 0x30, 0x30, 0x32, 0x42]) + b"08:00"` 显式声明 6 个字节，绕开任何字符串转义。
- **教训**：处理 JSON 里的 `\uXXXX` 字面转义时，**别用 Edit 工具**，直接用 Python 字节级操作 + 显式 bytes。

### 坑 2：用 bash 内联 `python -c "..."` 传反斜杠序列会被 bash 再转义一层

- **现象**：bash 命令里 `python -c "...replace('\u002B08:00', '+08:00')..."` 实际跑起来 needle 变成 `B08:00`（`\u002` 被 bash 转义掉了）。
- **根因**：bash 双引号字符串里 `\u` 不是合法转义，但会被某些上下文简化。
- **解法**：把脚本写到临时 `.py` 文件里，用 `python <脚本路径>` 调用，脚本内用 `bytes([0x5C, ...])` 显式字节字面量。
- **教训**：**别在 bash 内联 python -c 里写反斜杠序列**，写到 `.py` 文件里跑更稳。

## 验证记录

| 项 | 结果 | 证据 |
|---|---|---|
| 备份完整性 | [通过] | `plugin-checkin.json.bak.20261215` 8525 字节，与原文件字节一致 |
| JSON 合法性（修复后） | [通过] | Python `json.load()` 成功 |
| 时间戳可解析（修复后） | [通过] | 39 个 `at`/`claimed` 字段全部 `datetime.fromisoformat` 成功（7 位小数 Python 3.11+ 支持） |
| magpie 每轮 tick 重读文件 | [通过] | 修复过程中日志出现 `08:13:21 check-in: ... invalid character '+' in \u hexadecimal character escape`——证明 magpie 读到了**中间坏版本**，证实了重读行为 |
| 端到端签到 | [通过] | 用户实测「签到成功了」 |

## 可复用内容

### 一次性修复脚本模式（Python 字节级）

```python
"""处理 JSON 里被双重转义的 \\uXXXX 字面序列。"""
PATH = r"<目标文件>"

with open(PATH, "rb") as f:
    raw = f.read()

# 目标：5C 75 30 30 32 42 = \\u002B（字面 6 字符）
needle = bytes([0x5C, 0x75, 0x30, 0x30, 0x32, 0x42]) + b"08:00"
replacement = b"+08:00"
print(f"found {raw.count(needle)} occurrences")

new = raw.replace(needle, replacement)
with open(PATH, "wb") as f:
    f.write(new)

# 校验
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

### 处理本机 Python 解释器

`C:\Users\Admin\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe`（本机 `python` / `python3` 是 Doubao 沙箱存根 / 坏存根）。

## 交付物与关联路径

| 产物 | 路径 |
|---|---|
| 修复的目标文件 | `C:\Users\Admin\.config\magpie\plugin-checkin.json`（8525 → 8330 字节） |
| 改动前备份 | `C:\Users\Admin\.config\magpie\plugin-checkin.json.bak.20261215` |
| 相关日志 | `C:\Users\Admin\AppData\Local\magpie\logs\app.log` |
| 计划文件 | `E:\cc-haha\plans\quiet-popping-elephant.md` |
| 临时修复脚本 | 已删除（用过即弃，模式写在上方「可复用内容」） |

## 风险与下一步

- **根因未根治**：本次只修了文件让 magpie 能跑，但 magpie 写入端为什么会产生 `\u002B` 双重转义尚未定位。若下次签到它再次写出同样格式，问题会复发。届时需看 magpie 源码（项目地址未在本次对话中涉及）或升级版本。
- **不做的事**：本次不动 magpie 程序本体、不改其他配置文件、不动 `plugins/` 目录、不退出 magpie 进程。
- **建议回写手册**：是。建议在 `本地AI使用手册/03-通用/03-调试与验证/` 写一条「踩坑-magpie签到-parse失败-时间戳双重转义」，把根因、识别特征、修复脚本模式记下来，下次复发 30 秒能修。**本轮归档不执行回写**（按模板第 0 节受限归档模式）。
