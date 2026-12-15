# 踩坑：PsExec 在普通 shell 装服务被拒需 Start-Process 提权

- **场景**：用 PsExec `-s -h` 把脚本提到 SYSTEM 跑（典型：杀 Session 0 进程、删 HKLM、跑 SYSTEM 计划任务操作）
- **现象**：在普通（非管理员）shell 里直接调 `PsExec64.exe -s -h ...`，报错：
  ```
  Couldn't install PSEXESVC service: 句柄无效。
  Connecting to local system...
  ```
  退出码 6，脚本根本没跑起来。

## 根因

PsExec 第一次运行需要安装 `PSEXESVC` 服务，装服务要求当前进程持有 elevated token。普通 shell 直接调 PsExec，它自己并不是管理员，装服务被系统拒。

## 解法（本机已验证，2026-12-15）

用 `Start-Process -Verb RunAs` 把 **PsExec 自己**提到管理员，再由 PsExec `-s -h` 派生 SYSTEM 子进程跑真正的活：

```powershell
Start-Process -FilePath 'D:\Tools\superuser\PsExec64.exe' `
  -ArgumentList '-accepteula','-s','-h','powershell.exe','-NoProfile','-ExecutionPolicy','Bypass','-File','C:\path\to\script.ps1' `
  -Verb RunAs -Wait
```

- `-accepteula`：免 EULA 弹窗
- `-s`：以 SYSTEM 身份跑
- `-h`：elevated token，能写 HKLM
- `-Verb RunAs`：触发 UAC 提权，让 PsExec 自己有权限装 PSEXESVC
- `-Wait`：等子进程结束

## 注意事项

1. **不要在 -ArgumentList 里塞复杂内联 PowerShell**：单引号 / 双引号 / 反引号多层转义极易出错。**把活全搬进 .ps1 文件**，命令行只传文件路径。
2. **SYSTEM 进程的输出回不来**：它跑在 Session 0，stdout 不会回显。脚本里自己用 `Start-Transcript` 或 `Out-File` 把日志写到磁盘，跑完再读。
3. **脚本编码必须 UTF-8 带 BOM + CRLF**：管理员 PowerShell 读 UTF-8 无 BOM 的中文脚本会按 GBK 解析报语法错（参见 `2026-12-13_搜索索引增量更新` 踩坑）。注释里纯 ASCII，路径里的中文走字符串常量。
4. **杀 Session 0 进程**：普通 `Stop-Process` 跨 Session 杀不动，SYSTEM 跑就能直接 `Stop-Process -Id <PID> -Force`；不放心再加 `taskkill /PID <PID> /F /T` 兜底。
5. **Admin 视角看不到的任务**：`Get-ScheduledTask` 在 Admin 下可能被 ACL 隐藏 SYSTEM 创建的任务，删之前不要以为它不存在——以 SYSTEM 视角实测为准。

## 何时走这条路

- 操作目标是 SYSTEM 创建 / 拥有的资源（HKLM、Session 0 进程、SYSTEM 计划任务、其他用户目录）
- 本机已有 PsExec（`D:\Tools\superuser\PsExec64.exe`）
- 用户偏好后台静默、不抢前台

## 反例（不适用）

- 只是要改自己目录下的文件、自己用户的 HKCU：直接普通权限跑就行，不用提权
- 没有 PsExec 又下不动：退化为 `Start-Process powershell -Verb RunAs -ArgumentList '-File','script.ps1'`，只能拿 Admin 不能拿 SYSTEM，杀 Session 0 进程可能仍失败
