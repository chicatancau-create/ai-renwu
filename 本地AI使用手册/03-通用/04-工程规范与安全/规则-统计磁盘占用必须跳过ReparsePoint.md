---
title: 统计磁盘占用必须先跳过 ReparsePoint，否则已迁 D 盘的 Junction 目录会被重复计入 C 盘
date: 2026-12-11
domain: common
category: 04-工程规范与安全
status: verified
severity: medium
stack: [Windows 11, NTFS Junction, PowerShell 7, Python 3.12+]
tags: [磁盘占用, ReparsePoint, Junction, DSH-Guard, AppData, 统计口径]
---

# 一句话结论

本机 `C:\Users\<用户>\AppData` 与用户根目录下有大量目录已用 NTFS Junction 迁到 D 盘（`D:\DevCache\AppData-Local|AppData-Roaming` 等），**普通 `Get-ChildItem -Recurse` 会穿透联接把 D 盘真源也算进 C 盘**，导致「C 盘被什么占满」的结论直接错。统计 C 盘占用必须先按 `ReparsePoint` 属性跳过联接。

# 触发条件与影响

- 项目或功能：C 盘/任意盘的占用统计、清理前后对比、增量定位
- 环境与版本：Windows 11；DSH-Guard 已把 25+ 个 `.xxx` 与 AppData 子目录 Junction 迁到 `D:\DevCache\...`
- 触发条件：直接 `Get-ChildItem C:\Users -Recurse` 或 `Get-ChildItem C:\ -Recurse` 统计体积
- 影响范围：统计口径失真。本次首轮把 `AppData\Local\Huawei`（Junction → `D:\DevCache\AppData-Local\Huawei`，D 侧 12.02 GB）算成 C 盘占用，误判「华为模拟器占 C 盘 12 GB、需要迁 D」，而它 2026-11-24 就已迁走

# 复现步骤

1. 前置条件：存在 `C:\Users\<用户>\AppData\Local\Huawei` 这类 Junction
2. 操作或命令：
   ```powershell
   (Get-ChildItem 'C:\Users\Admin\AppData\Local\Huawei' -Recurse -Force -File |
     Measure-Object Length -Sum).Sum / 1GB
   ```
3. 预期结果：反映 C 盘物理占用
4. 实际结果：返回 12.02 GB（穿透到 D 盘真源），但该路径在 C 盘实际不占空间

# 证据

```text
# 普通递归统计
C:\Users\Admin\AppData\Local\Huawei  ->  12.02 GB   （错误：穿透到 D 盘）
# 权威判定
(Get-Item 'C:\Users\Admin\AppData\Local\Huawei' -Force).LinkType   ->  Junction
(Get-Item 'C:\Users\Admin\AppData\Local\Huawei' -Force).Target     ->  D:\DevCache\AppData-Local\Huawei
fsutil reparsepoint query "C:\Users\Admin\AppData\Local\Huawei"    ->  Reparse Tag Value : 0xa0000003 / Mount Point
# 迁移日志
D:\DSH-Guard\migrate_dir.log: 2026-11-24 17:09 Huawei 迁移开始 5.67GB -> 17:10 完成，C 盘释放 5.67 GB
# 跳过 ReparsePoint 重算
C:\Users\Admin 真实占用 = 35.32 GB（而非穿透后的更大值）
```

# 根因分析

- 已确认的根因：`Get-ChildItem -Recurse`、`os.walk`、`du` 类遍历默认会跟随目录联接/重解析点，把目标盘（D）的文件当作源盘（C）的子文件计入。
- 排除过的假设：
  - 不是文件真的在 C 盘（`LinkType=Junction`、`fsutil` Tag `0xa0000003` 坐实是联接）；
  - 不是权限问题（同目录其它项可读）；
  - 不是硬链接重复计数（那是 WinSxS 的另一类问题）。
- 问题归属：统计口径（工具默认行为），非数据异常。

# 最小修复

用栈式遍历，遇 `ReparsePoint` 属性即跳过（PowerShell 7）：

```powershell
function Get-RealSize($path){
  $sum = 0
  $stack = New-Object System.Collections.Stack
  $stack.Push($path)
  while ($stack.Count -gt 0) {
    $cur = $stack.Pop()
    try { $items = [IO.Directory]::EnumerateFileSystemEntries($cur) } catch { continue }
    foreach ($i in $items) {
      try { $a = [IO.File]::GetAttributes($i) } catch { continue }
      if ($a -band [IO.FileAttributes]::ReparsePoint) { continue }   # 跳过 Junction / 符号链接
      if ($a -band [IO.FileAttributes]::Directory) { $stack.Push($i) }
      else { try { $sum += (New-Object IO.FileInfo $i).Length } catch {} }
    }
  }
  return $sum
}
```

判某个目录是不是联接（不依赖 `islink`）：

```powershell
$i = Get-Item 'C:\path' -Force
"LinkType=$($i.LinkType) Target=$($i.Target)"      # Junction 时 LinkType=Junction
cmd /c "fsutil reparsepoint query `"C:\path`""      # 权威：0xa0000003 = Mount Point(Junction)
```

批量列出某目录下所有联接：

```powershell
Get-ChildItem 'C:\Users\Admin\AppData\Local' -Force -Directory |
  Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint } |
  ForEach-Object { "{0} -> {1}" -f $_.Name, ($_.Target -join ',') }
```

是否影响接口、数据、配置：无——纯只读统计，不改任何文件。

# 验证记录

- [x] 格式化或静态检查：不适用
- [x] 类型检查或编译：不适用
- [x] 单元、集成或端到端测试：不适用
- [x] 构建：不适用
- [x] 启动或手动回归：
  - 跳过 ReparsePoint 后 C 盘各顶层目录真实占用：Windows 41.82 / Users 35.50 / Program Files 27.43 / Program Files (x86) 17.65 / ProgramData 8.14 GB，与 `Get-Volume C` 已用 166.7 GB 对得上（含 pagefile 24 + hiberfil 12.47）
  - 华为模拟器确认 `LinkType=Junction`、`Target=D:\DevCache\AppData-Local\Huawei`，不再计入 C 盘

# 可复用规则

1. **凡统计某盘占用，第一步先排除 ReparsePoint**；直接用 `Get-ChildItem -Recurse` 的量会偏高，且高出的正是已迁走的部分。
2. **判联接别用 `os.path.islink()`**：Python 3.12+（实测 3.15.2）对 junction 返回 False，只认 symlink；要用 `os.readlink()` try/except、`os.lstat().st_reparse_tag`，或 PowerShell 的 `LinkType`，`fsutil reparsepoint query` 可权威复核。
3. **清理前后对比同一口径**：如果「清理前」穿透、「清理后」没穿透（或反过来），差值会假性很大/很小。
4. 本机已迁 D 盘的真源在 `D:\DevCache\AppData-Local|AppData-Roaming`、`D:\DevCache\.xxx`，是**真源不是重复数据**，统计 D 盘时它们是正常占用，统计 C 盘时要跳过。

# 适用范围与不适用范围

- 适用：Windows 上任何存在 Junction / 符号链接 / 挂载点的目录树体积统计；DSH-Guard 等已做目录迁移的机器。
- 不适用：纯 Linux/macOS（机制不同，但同样要处理 symlink）；单盘无联接的简单场景（跳过逻辑无副作用，可照用）。

# 剩余风险

- 栈式遍历会漏掉「联接目标本身也算 C 盘以外」的信息，若要同时知道联接指向何处、目标多大，需另写一份「联接清单 + 目标体积」报告。
- WinSxS / System32 的硬链接重复计数是另一类问题，本规则不覆盖（那类差额来自同一文件多路径引用，不是联接）。

# 关联

- 相关记录：`经验-AppData缓存迁D盘复用DSH-Guard核心按组包装.md`（迁移引擎与真源位置）、`踩坑-删联接目录会跟随联接回收真源须靠回收站元数据取证.md`（删联接会穿透回收真源）、`经验-环境变量体检与整理-失效路径重复PATH与缺失SDK变量.md`（`C:\node-global` 是 `D:\node-global` 的 Junction）
- 相关分类：`03-通用/04-工程规范与安全`
- 相关代码、命令或文档：任务报告 `01_任务归档/2026-12-11_C盘体检与小浣熊残留清理/01_报告/2026-12-11_C盘体检与小浣熊残留清理.md`
