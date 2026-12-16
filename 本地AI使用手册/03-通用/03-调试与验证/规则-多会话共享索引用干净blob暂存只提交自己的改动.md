---
title: "规则：多会话共享的索引/README 文件，用「HEAD 基线 + 仅我的改动」构造干净 blob 暂存，只提交自己的改动"
date: 2026-12-16
domain: common
category: 03-调试与验证
status: verified
severity: medium
stack: [Git, Windows, Python]
tags: [多会话, 共享索引, git update-index, hash-object, 干净blob, 只提交自己的文件, 并发写入]
---

# 规则：共享索引文件混有他人未提交内容时，用干净 blob 暂存而非整文件 git add

> 实证场景：`G:\AIrenwu\01_任务归档\README.md`、`_索引/2026-12.md`（多会话共享的任务索引）。
> 上游相关：[[踩坑-多会话共享仓库致提交搭车与现状结论作废]]（那条讲 pathspec 提交，本条讲共享文件本身的干净暂存）。

## 一句话结论

多会话共用同一 git 工作树时，`README.md`、`_索引/*.md` 这类**共享索引文件**往往同时混有「我的改动」和「别的并发会话尚未提交的追加内容」。直接 `git add <该文件>` 会把别人的内容一起卷进我的提交。正解是：从 `git show HEAD:` 取基线，用 Python 只叠加自己的改动生成干净版本，再 `git hash-object -w` + `git update-index --cacheinfo` 把这个干净 blob 直接写进暂存区——**全程不碰工作区文件**，别人的内容原样留在工作区未提交。

## 触发条件与影响

- 触发：`git status` 显示某共享索引文件是 `M`，但 `git diff` 里既有我的改动、也有别人的（别的会话正在写同一文件）。
- 影响：整文件 `git add` 会把别人未提交的半成品卷进我的提交，提交信息与实际内容不符，且可能把别人还在写的文件状态固化进历史。

## 操作步骤

```python
import subprocess
def git(*a): return subprocess.run(['git','-C','<仓库根>']+list(a), capture_output=True)

# 1. 取 HEAD 基线（字节级）
head = git('show','HEAD:01_任务归档/README.md').stdout
# 2. 只叠加自己的改动（精确字符串替换，逐条 assert 锚点存在）
s = head.decode('utf-8')
s = s.replace('旧计数221','新计数233')   # 例：我的改动
# 3. 写成 blob 并直接暂存，不碰工作区
blob = git('hash-object','-w','--stdin')   # 或先写临时文件再 hash-object -w <file>
sha = git('hash-object','-w','<临时文件>').stdout.decode().strip()
git('update-index','--cacheinfo','100644,%s,%s'%(sha,'01_任务归档/README.md'))
```

- 暂存后用 `git diff --cached -- <该文件>` 核对：diff 应**只含我的改动**，不含别人的。
- 提交后工作区文件仍是 `M`（别人的内容没动）。

## 可复用规则

1. **能精确区分自己的 hunk 才用此法**；分不清哪些是自己的、哪些是别人的时，先问用户，别整文件提交。
2. **不碰工作区**：用 `hash-object -w` + `update-index --cacheinfo` 写暂存区，工作区文件保持原样，避免覆盖别人正在写的内容。
3. **字节级处理**：基线用 `git show HEAD:` 的 stdout 字节，别用文本读——共享文件可能含裸 CR 等历史损坏（见下方坑）。
4. **遇 index.lock 先查活进程**：`Unable to create index.lock` 多半是并发会话正持锁，确认无活 git 进程后短暂等待重试，别删锁（删活进程的锁会损坏索引）。

## 附带坑：共享索引的裸 CR 断行

- 现象：某表格行显示成两行、列数不对。
- 根因：HEAD 版该行就含**裸 CR（0x0D）**，`splitlines()` 把它当换行拆开。
- 修法：字节级把 `字段\r` + `后续` 修回 `字段\后续`，全文件裸 CR 归零。
- 教训：判断 Markdown 表格断裂不能只按 `\n` 数行，要查裸 CR。

## 验证记录

- 暂存 diff 只含自己的改动；提交后工作区文件仍 M（他人内容原样未提交）。
- `git ls-remote` 双远端 hash 与本地 HEAD 一致，未卷入他人文件。

## 适用范围与不适用范围

- 适用：多会话/多人共用同一工作树，且要提交的文件是被多方追加的共享索引/README。
- 不适用：整文件都是我改的（直接 `git add` 即可）；无法区分改动归属的（先问）。
- 边界：这是「只提交自己的文件」纪律在**共享文件**上的落地，不改变「共享索引只追加行」的既有规则。

## 关联

- 相关记录：[[踩坑-多会话共享仓库致提交搭车与现状结论作废]]、[[规则-自检WARN指向已声明例外应让工具识别声明而非删保留项]]、[[踩坑-Bash内联Python中文正则多层转义漏匹配且反斜杠加中文被吃成BEL]]（字节级处理同理）
- 相关分类：03-通用/03-调试与验证
