---
title: "按目录名批量清缓存误删程序源码与全局包：cache/logs/npm 不等于缓存，清前必须按归属分类"
date: 2026-12-12
domain: common
category: "调试与验证"
status: verified
severity: critical
stack: ["Windows 11", "PowerShell", "npm", "VS Code", "git"]
tags: [磁盘清理, 误删, DevCache, npm全局包, undici, hono, django-stubs, reflog, 目录名匹配]
---

# 问题：按目录名清「缓存」，结果删掉了程序源码、全局命令和类型标注

> `verified`：2026-12-12 实机发生，已定位、已补救、已逐项验证。

## 一句话结论

**目录叫 `cache` / `logs` / `npm`，不代表它是缓存。** 整机整理时用「名字匹配 `Cache|Code Cache|GPUCache|CachedData|logs|tmp|Temp|npm` 就清空内容」的规则扫 `D:\DevCache`，328 个命中目录里有 **27 处不是缓存**：npm 全局包目录被整个清空（目录里原有的包全部没了）、11 处程序包的源码模块被删（undici、hono、make-fetch-happen）、2 处 VS Code 扩展的 django 类型标注被删、13 个 git 仓库的引用流水被删。

补救时又犯了第二个错：**没有先查这些包的卸载历史**，照着 11-27 的旧清单把 5 个包全部重装，其中独立 Claude Code CLI（12-07 用户主动卸载）和 pi（12-08 用户主动卸载）本不该恢复，等于把用户已卸载的软件装了回来。

## 触发条件与影响

- 项目或功能：整机磁盘整理，清理 `D:\DevCache`（C 盘 AppData 的联接真源）下的开发缓存。
- 环境：Windows 11，`C:\Users\Admin\AppData\Roaming\npm` 是指向 `D:\DevCache\AppData-Roaming\npm` 的 Junction。
- 触发：清理脚本对 `D:\DevCache` 递归找目录名匹配的目录，清空其全部内容。
- 影响：
  - 当时该目录里的 `codex`、`nrm`、`tokentracker` 等在用命令全部「找不到」。
  - DSH 的 hono、Herdsman / 豆包沙箱 / tokentracker 的 undici 与 npm 缺源码文件。
  - VS Code 的 Python / Pylance 扩展缺 `django-stubs\core\cache` 类型标注。
  - 13 个仓库的 `.git\logs` 被删。
  - 当时汇报「不影响活体」，**结论是错的**。

## 证据

- 清理清单：`G:\AIrenwu\01_任务归档\2026-12-12_整机磁盘整理\02_证据日志\13_开发缓存清理.csv`（328 行）。
- 事后按路径归类：`node_modules` / `.git` / `dist` 等程序包内部命中 103 行，其中源码 11 行、`.git\logs` 14 行、django 标注 2 行，其余为应用缓存。
- 无任何恢复来源：无卷影副本、回收站无记录（`Remove-Item` 直删）、本机无该目录备份。
- 找到的原始清单来自手册历史记录 [[踩坑-卸载MSI版Node24后npm包装器死链与全局前缀丢失]]：11-27 当时 `npm ls -g` 的 5 个包。**这份清单在 12-12 已经过期**——它只说明 11-27 装过什么，不说明现在该有什么。

**当前（2026-12-12）npm 全局包基准**，以最近一次任务归档为准：

| 包 | 状态 | 依据 |
|---|---|---|
| `@openai/codex` | 保留 | `2026-12-07_AI编程工具清理与关系辨析` |
| `nrm` | 保留 | 同上 |
| `tokentracker-cli` | 保留 | 同上 |
| `@anthropic-ai/claude-code` | **已卸载，不要装回** | 同上：用户 12-07 主动卸载独立 CLI；cc-haha 用自带的运行时，不依赖它 |
| `@earendil-works/pi-coding-agent` | **已卸载，不要装回** | `2026-12-08_卸载Seedmux`：用户 12-08 连同 `~\.pi` 配置一起清除 |

## 根因分析

- 已确认的根因：**用名字判断用途**。以下三类都会被名字规则误伤：
  1. 程序包里真有叫 `cache` 的源码模块：`undici\lib\web\cache`、`undici\lib\cache`、`hono\dist\*\middleware\cache`、`make-fetch-happen\lib\cache`、`django-stubs\core\cache`。
  2. `npm` 既是包名也是缓存目录名的一部分：`AppData-Roaming\npm` 是全局包安装目录，`AppData-Local\npm-cache` 才是缓存。
  3. `logs` 在 `.git` 下是引用流水（reflog），不是普通日志。
- 排除过的假设：
  - 不是 Junction 被穿透（清理前已判断 ReparsePoint）。
  - 不是误删了 `pnpm` 命令——本机此前从未安装全局 pnpm，`AppData\Local\pnpm` 是豆包沙箱用的仓库，可重建。
- 问题归属：本次清理动作引入。

## 最小修复（已执行并验证）

1. **全局包**：先按 11-27 旧清单重装了 5 个包；用户指出 claude-code 与 pi 是自己主动卸载的，随后用 `npm uninstall -g @anthropic-ai/claude-code @earendil-works/pi-coding-agent` 卸回，并删除重装时新生成的 `C:\Users\Admin\.pi`。`C:\Users\Admin\.claude` 是 cc-haha 的配置与会话所在，未动。验证：`claude`、`pi` 命令已无、包目录与入口文件无残留、`.pi` 已删除；`npm ls -g --depth=0` 只剩 codex、nrm、tokentracker-cli 三个包。
2. **程序包源码**：读出所在包的 `name@version`，`npm pack <包>@<版本>` 取原包，**只写不存在的文件，现存文件不动**（`restore_pkg_dirs.py`）。验证：11 处补回文件数与误删前逐处一致（4/1/1/1/5/5/2/3/5/5/5）；逐模块 `require` 通过；undici 主入口两个版本均可加载。
3. **django 标注**：公开的 `django-stubs` 各版本与本机副本对不上（扩展做过裁剪，试了 83 个版本），改为下载**同版本扩展的官方安装包**。补之前先拿本机完好的同级文件与安装包逐个比对（62/62、87/87 一致），确认是同一份后再补。验证：补回 9 个和 10 个文件，与误删前数量一致。
4. **git 引用流水**：重建 `.git\logs` 及各分支流水文件（`restore_git_logs.py`）。验证：13 个仓库 `git reflog` 可读、`git fsck --connectivity-only` 退出码 0；提交历史未受影响。

## 可复用规则

1. **清缓存不许按目录名匹配。** 先列出命中清单，按「路径归属」分类：应用配置目录下的 `Cache`/`GPUCache` 才是缓存；路径里出现 `node_modules`、`site-packages`、`dist`、`.git`、`extensions` 的，一律不动。
2. **`D:\DevCache\AppData-Roaming\npm` 是全局包安装目录，永远不是缓存**（与 [[经验-AppData缓存迁D盘复用DSH-Guard核心按组包装]] 的结论一致）。
3. **批量清理前先把命中清单落盘并人工过一遍**，尤其是命中数远超预期时（本次 328 个目录）。
4. **汇报清理结果时不要写「不影响活体」这类未验证的结论**；应写「清理了哪几类目录、各自依据是什么」。
5. **从上游补文件时先证明来源一致**：用本机完好的同目录文件做指纹，与上游包逐个比对，全部一致才补。
6. **`.git\logs` 被删不影响提交**，但会让 `reflog` 为空；目录不存在时部分 git 操作可能报错，补建目录和流水文件即可。
7. **补救前先查卸载历史，再决定恢复什么。** 在 `G:\AIrenwu\01_任务归档\README.md` 的任务索引里搜软件名，看用户最近有没有主动卸载过它。判断「该不该恢复」以**最近一次**任务归档为准；技术记录里的安装清单只代表写入当时的情况。
8. **恢复软件属于改变用户系统的状态，清单要先给用户确认再装**，尤其是照着旧记录恢复的场合。

## 验证记录

- [x] 格式化或静态检查：不涉及。
- [x] 类型检查或编译：不涉及。
- [x] 单元、集成或端到端测试：`node`、`npm`、`npx`、`codex`、`nrm`、`tokentracker` 六个命令实测可用；补回的 undici / hono / make-fetch-happen 模块逐个加载通过。
- [x] 构建：不涉及。
- [x] 启动或手动回归：DSH 自带 pnpm 11.28.5 可运行；13 个 git 仓库完整性检查通过。

## 适用范围与不适用范围

- 适用：任何对 AppData、DevCache、`node_modules` 所在盘做批量清理的场景。
- 不适用：已经按应用逐个确认过的专用缓存目录。

## 剩余风险

- 重装得到的是各包最新版（codex 0.172→0.177.3、tokentracker-cli 0.87.3→1.5.45），旧版本无法找回。
- `D:\DevCache\AppData-Roaming\Trae CN\ModularData\ai-agent\snapshot\6afe46f7088ac95b101ef645\v2` 仓库没有 `.git\index`。清理记录显示本次只动过它的 `.git\logs`，其余文件修改时间均早于当天；未查清它原本是否如此，未再改动。
- 被删的 git 引用流水（分支切换、提交操作的历史记录）无法恢复，只补了指向当前提交的条目。

## 关联

- 相关记录：[[踩坑-卸载MSI版Node24后npm包装器死链与全局前缀丢失]]（11-27 的全局包清单，**已过期**，当前基准见上文证据节）、[[经验-AppData缓存迁D盘复用DSH-Guard核心按组包装]]（`D:\DevCache` 是联接真源，不是可清理副本）、[[规则-批量删除前先落全量快照且多会话破坏性操作要互斥]]、[[规则-清理归档前先反查三类引用]]、[[规则-卸载删除软件必须连快捷方式与全部残留一起清干净]]
- 相关分类：`03-通用/03-调试与验证`
- 相关代码、命令或文档：任务夹 `G:\AIrenwu\01_任务归档\2026-12-12_整机磁盘整理`（`01_报告\整机整理报告.md` 第六节、`02_证据日志\13_、30_~34_`、`03_工具脚本\restore_pkg_dirs.py`、`restore_git_logs.py`、`restore_from_vsix.py`）
