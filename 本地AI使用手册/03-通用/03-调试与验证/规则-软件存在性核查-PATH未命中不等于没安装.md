# 软件存在性核查：PATH 未命中 ≠ 没安装

- **日期**：2026-12-15
- **标签**：#运维 #软件定位 #PATH #用户纠偏
- **验证状态**：verified（用户当场纠偏后已定位）

## 症状

问「某软件本机有没有」时，模型跑 `where.exe <name>` / `Get-Command <name>` 找不到，就直接说「本机没装」，被用户当场纠正「明明装了」。

## 根因

- Windows 下大量常用工具是**绿色/便携版，不进 PATH**，只在某个目录下躺着：`D:\Tools\something\xxx.exe`、`D:\<软件名>\`、`D:\AI-Tool-State\...`。
- `where.exe` / `Get-Command` 只搜 PATH 目录集合，搜不到只代表「不在 PATH」，完全推不出「本机没有」。
- 用户偏好「所有软件都装 D 盘」（见 `feedback_software_on_d`），PATH 之外的概率比常规机器更高。

## 排查顺序（已固化为硬规则）

1. **先信用户的「已装/已下载」**，不要先建议重装。
2. **查既有记录**：长期记忆 `reference_*.md`、之前的任务报告、本机工具清单。
3. **定向扫常见工具落点**：`D:\Tools\`、`D:\AI-Tool-State\`、`D:\<软件拼音/英文名>\`、`E:\cc-haha\` 等用户侧目录。
4. **受限搜索**：用索引（Everything/USN 已删则用 `Get-ChildItem -Depth 3` 之类限深度），避免整盘递归。
5. **仍没找到**：说「目前检查的位置未找到」，请用户给大致目录，不下「没安装」的绝对结论。

## 本机已核实落点（持续补充）

| 软件 | 落点 | 版本 | 备注 |
|---|---|---|---|
| Sysinternals PsExec | `D:\Tools\superuser\PsExec64.exe` | v2.43 | 同目录另有 `PsExec.exe`；不在 PATH；跨权限/杀 SYSTEM 进程靠它 |

## 关联

- 反馈记忆：`feedback_software_presence_check`（永久生效）
- 用户偏好：见 `feedback_software_on_d`（所有软件装 D 盘）
- 案例：`01_任务归档\2026-12-15_卸载全局搜索\01_报告\卸载报告.md` 踩坑第 5 条
