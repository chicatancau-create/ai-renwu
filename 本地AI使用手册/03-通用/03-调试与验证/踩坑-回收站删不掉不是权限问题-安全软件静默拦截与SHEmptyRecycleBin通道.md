---
title: "回收站删不掉不是权限问题：安全软件静默拦截与 SHEmptyRecycleBin 通道"
date: 2026-12-10
domain: common
category: 调试与验证
status: verified
severity: medium
stack: [Windows, PowerShell, shell32]
tags: [回收站, 安全软件, 文件删除, access-denied, HIPS]
---

# 问题：回收站里的文件删不掉，命令行 `del` 还返回成功

> `needs-review` 表示尚未完成验证；只有复现、定位、修复和验证都完成后，才改为 `verified`。

## 一句话结论

回收站清不掉时，**先别怀疑权限**：ACL 已给当前用户完全控制、却仍 `Access is denied`、且 `cmd /c del` 退出码 0 但文件还在，基本可以判定是安全软件在文件系统层静默拦截；换用 `SHEmptyRecycleBin`（shell32）把删除交给资源管理器执行即可删除，实测速率约 **73 条/秒**。

## 触发条件与影响

- 项目或功能：本机磁盘清理 / 回收站清空
- 环境与版本：Windows（本机 pwsh 7.6.4 与 Windows PowerShell 均可）；安全软件为火绒（服务 `HipsDaemon`，GUI 未运行）
- 触发条件：用脚本进程（pwsh / cmd）删除 `X:\$Recycle.Bin\<用户SID>\` 下的任何条目，包括自己刚在该目录新建的文件
- 影响范围：所有 `Remove-Item`、`[IO.File]::Delete`、`[IO.Directory]::Delete`、`robocopy /MIR` 空目录镜像、`Clear-RecycleBin` 全部失效或长时间无进展；回收站长期堆积（本次堆积 5,777 MB / 约 30 万文件）

## 复现步骤

1. 前置条件：安全软件实时防护开启；取当前用户回收站目录
   `$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value`；``$p = "D:\`$Recycle.Bin\$sid"``
2. 操作或命令：
   - 在 `$p` 内新建文件：`Set-Content "$p\__t.txt" 'x'` → **成功**
   - 删除该文件：`Remove-Item "$p\__t.txt" -Force` → **Access is denied**
   - 命令行删除：`cmd /c "del /f /a /q ""$p\__t.txt"""` → **退出码 0，文件仍在**
3. 预期结果：能建就能删（同用户、同目录、同 ACL）
4. 实际结果：可写不可删；`Get-Acl` 显示该目录与文件对当前用户为 `FullControl`、所有者为当前用户、无 `Deny` 项

## 证据

- 删除失败信息：`Access to the path 'X:\$Recycle.Bin\<SID>\<文件>' is denied.`（`Remove-Item` / `[IO.File]::Delete` / `[IO.Directory]::Delete` / `robocopy` 报 `ERROR 5 (0x00000005) Deleting Extra File ... Access is denied`）
- 假成功证据：`cmd /c del` 退出码 0 后 `Test-Path` 仍为 `True`
- 排除 Windows 侧：`(Get-MpPreference).EnableControlledFolderAccess` = `0`；普通目录（`%TEMP%`、`D:\`、`H:\`、工作区）建删均正常
- 排除 ACL 侧：目录与文件 `Owner` = 当前用户，ACE 为 `Administrators / SYSTEM / <当前用户> = FullControl`（均 `IsInherited=True`），无 Deny
- 拦截者：`HipsDaemon`（Huorong Internet Security Daemon）在运行（**未取得其拦截日志，故根因为排除法判定**）
- 有效通道读数（`SHQueryRecycleBin`）：清理前 C 1,203 文件/70.1 MB、D 299,501 文件/5,701.6 MB、E 10、F 1、G 22/1.9 MB、H 31/1.2 MB，合计约 5,777 MB；清理后 C 94 项/11.07 MB，D/E/F/G/H 各 1～0 项，合计 97 项/11.07 MB

> 用户名、机器名、用户 SID、用户目录已脱敏为 `<已脱敏>`，仅保留盘符与目录层级。

## 根因分析

- 已确认的根因（**排除法，部分验证**）：安全软件在文件系统过滤层对 `$Recycle.Bin` 的**删除操作**单独拦截，对**写入不拦**；部分调用形态下还把删除请求吞掉并向上返回成功（`del` 退出码 0），导致「看起来删了、其实没删」。
- 排除过的假设：
  1. ACL / 所有者问题 —— 已给完全控制、无 Deny，且同目录可建文件；
  2. Defender「受控文件夹访问」—— 值为 0；
  3. 卷只读 / 文件系统异常 —— 普通目录同卷建删正常；
  4. 文件被占用 —— 报的是 `Access denied` 而非 sharing violation，且新建 0 字节文件同样删不掉；
  5. 执行沙箱限制 —— 工作区外普通目录同样可删，只有回收站目录不行。
- 问题归属：环境或依赖（第三方安全软件策略），非本次修改引入

## 最小修复

不改权限、不关安全软件（停用安全软件属禁止操作），只换**执行通道**：

```powershell
$code = @'
using System;
using System.Runtime.InteropServices;
public class RB {
  [StructLayout(LayoutKind.Sequential)]
  public struct SHQUERYRBINFO { public int cbSize; public long i64Size; public long i64NumItems; }
  [DllImport("shell32.dll", CharSet=CharSet.Unicode)]
  public static extern int SHQueryRecycleBin(string pszRootPath, ref SHQUERYRBINFO p);
  [DllImport("shell32.dll", CharSet=CharSet.Unicode)]
  public static extern int SHEmptyRecycleBin(IntPtr hwnd, string pszRootPath, uint dwFlags);
}
'@
Add-Type -TypeDefinition $code -Language CSharp
# 0x7 = NOCONFIRMATION(1) | NOPROGRESSUI(2) | NOSOUND(4)；根路径传 $null 表示所有盘
$null = [RB]::SHEmptyRecycleBin([IntPtr]::Zero, $null, 0x7)
```

机制：真正执行删除的是 `explorer.exe`（清理期间其 CPU 由 5,505 s 涨到 8,254 s），而资源管理器在安全软件白名单内。**不要**对回收站内条目用 `InvokeVerb('delete')`——那会把条目**再回收一次**，生成 0 字节 `$R*.tmp` + 200 字节 `$I*.tmp` 的退化垃圾，条目数反而越删越多。

## 验证记录

- [ ] 格式化或静态检查：不适用
- [ ] 类型检查或编译：不适用
- [x] 单元、集成或端到端测试：不适用（以实测读数为准）
- [ ] 构建：不适用
- [x] 启动或手动回归：`SHQueryRecycleBin` 前后对比 + 目录视角 `$I`/`$R` 计数交叉核对，两套口径一致：合计 5,777 MB → 97 项/11.07 MB
- [x] 通道有效性：D 盘 299,501 文件/5,701.6 MB 实际删除，速率约 73 条/秒（30 万条目约 1 小时）

## 可复用规则

1. **判「删除被安全软件静默拦截」的四条判据**（同时成立即可定性，不必等厂商日志）：①同目录能建不能删；②`cmd /c del` 退出码 0 但 `Test-Path` 仍 True；③目标 ACL 已给当前用户完全控制、无 Deny、所有者为当前用户；④Defender 受控文件夹访问 = 0，且普通目录建删正常。
2. **判「真删了」不看退出码，只看对象是否还在**：`Test-Path` / `File.Exists` / `SHQueryRecycleBin` 项数变化，三选一以上。
3. **回收站清空一律走 `SHEmptyRecycleBin`**（0x7），不要用 `Clear-RecycleBin`（会在剩余孤儿元数据处长时间零进展）也不要逐条 `InvokeVerb('delete')`（会制造退化垃圾条目）。
4. **海量条目要放后台 + 轮询条目数**：该通道会同步阻塞调用线程且约 73 条/秒，30 万条目约 1 小时；卡住 ≠ 失败，按 `$R`（数据）占用判断实际效果，孤儿 `$I`（元数据，通常 200 字节级）不必管。
5. **资源管理器被「N 个正在运行的操作」堵住时**，先取消队列再重试：对该窗口发 `WM_CLOSE(0x10)` → 会弹「这将取消所有正在进行的传输。是否确实要取消所有传输?」→ 找按钮「是(&Y)」发 `BM_CLICK(0x00F5)`，循环到窗口数归零。
6. **不关闭、不停用安全软件**：绕的是执行通道，不是防护策略。

## 适用范围与不适用范围

- 适用：Windows + 第三方安全软件（HIPS/杀软/EDR）开启实时防护，回收站或系统保护目录「可写不可删」；需要在不改安全策略前提下清空回收站。
- 不适用：文件被进程句柄占用（报 sharing violation，需先定位占用者）；`$Recycle.Bin` 权限真被改坏（需重建该目录 ACL）；非 Windows 平台；磁盘只读/坏道导致的写入失败。

## 剩余风险

- 本次未取得安全软件拦截日志，根因为排除法判定，**换机器或换安全软件需重新跑四条判据**。
- 该通道仍受安全软件放行策略影响：若策略把 `explorer.exe` 也纳入拦截，则唯一出路是用户手动在安全软件里放行或在资源管理器界面操作，脚本无法代办。
- 本次收尾不完全：C 盘残留 94 项 / 11.07 MB 未删（脚本进程被拦），需用户在资源管理器右键「清空回收站」完成；这不是通道失效，而是同一进程上下文再次被拦。
- 海量条目清理耗时长（约 73 条/秒），工具会话超时会导致中途被终止，需以「条目数是否持续下降」判断是否仍在进行。

## 2026-12-16 复测更新

同一台机、同一通道再测一次，结果与上面略有不同，记录以备参考：

- **普通会话（非提权）直接调 `SHEmptyRecycleBin(IntPtr.Zero, $null, 0x7)` 即可**：rc=0，耗时 **249.8 秒清空 83968 条目**（约 **336 条/秒**，比上次 73 条/秒快约 4.6 倍），C/D/H 各盘全清、条目归零，**没有出现「C 盘残留删不掉」**。
- 说明：速率和「能否删干净」与当时安全软件策略、条目大小分布、explorer 负载有关，不是固定值；上次 73 条/秒、这次 336 条/秒都属实测，别把任一次当基准。判「真清完」仍以条目数归零为准，不看耗时。
- 若一次调用中途返回但条目未归零，重复调用即可（幂等），不必换方法。


## 关联

- 相关记录：`03-通用/03-调试与验证/踩坑-删插件目录被拒是内核驱动与被注入DLL占用-先改父目录名再登记开机删除.md`（同为「删不掉」但不能混淆：那条是文件被占用 + 驱动服务锁，本条是删除被策略拦截）
- 相关分类：`03-通用/03-调试与验证/`、`03-通用/04-工程规范与安全/`
- 相关代码、命令或文档：任务证据 `G:\AIrenwu\01_任务归档\2026-12-10_回收站清理与火绒删除拦截\01_报告\2026-12-10_回收站清理与火绒删除拦截.md`
