---
title: "踩坑-Windows下my.ini带UTF-8BOM导致MySQL80服务静默启动失败"
date: 2026-11-30
domain: backend
category: "03-通用/03-调试与验证"
status: verified
severity: high
stack: [MySQL 8.0, Windows Service, PowerShell]
tags: [mysql, my.ini, BOM, 服务启动失败, 编码, 踩坑]
---

# 问题：Windows 下 my.ini 带 UTF-8 BOM 导致 MySQL80 服务静默启动失败

## 一句话结论

用 PowerShell 的 `Set-Content -Encoding UTF8` / `Out-File -Encoding UTF8`（PS 5.1 与 PS 7 的老行为）改过 MySQL 的 `my.ini` 后，文件头会多出 `EF BB BF` 三个字节；MySQL 解析器不认 BOM，报 `Found option without preceding group in config file ... at line 1` 后直接退出。此时 `Start-Service MySQL80` 只给一句笼统的「无法启动服务」，**必须前台跑 `mysqld --console` 才能看到真实原因**。

## 触发条件与影响

- 项目或功能：MySQL 8.0 Windows 服务（`MySQL80`），`my.ini` 位于 `C:\ProgramData\MySQL\MySQL Server 8.0\my.ini`
- 环境与版本：Windows 11，MySQL 8.0.45，PowerShell 5.1 / 7 混用
- 触发条件：
  1. 用 `Set-Content -Encoding UTF8` 或 `Out-File -Encoding UTF8` 写 `my.ini`（PS 5.1 的 `UTF8` 带 BOM；PS 7 的 `utf8BOM` 同）
  2. 改完当时**不重启服务**，旧 mysqld 进程继续跑 → 问题被掩盖
  3. 之后某次机器重启 / 服务重启 → 开机自启失败
- 影响范围：整台机器的 MySQL 全挂，所有依赖它的后端（如本机 carbon 系统）连不上，报 `ERROR 2003 (HY000): Can't connect to MySQL server on '127.0.0.1:3306' (10061)`

## 复现步骤

1. 前置条件：MySQL80 正在运行
2. 操作或命令（PS 5.1）：

```powershell
$c = Get-Content 'C:\ProgramData\MySQL\MySQL Server 8.0\my.ini' -Raw
$c = $c -replace 'sql-mode="ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,..."', 'sql-mode="STRICT_TRANS_TABLES,..."'
Set-Content 'C:\ProgramData\MySQL\MySQL Server 8.0\my.ini' -Value $c -Encoding UTF8   # ← 这里写入 BOM
Restart-Service MySQL80
```

3. 观察：
   - 当场 `Restart-Service` 可能"成功"（若用提权脚本写文件、非提权会话 Restart 又会假报 `Cannot open 'MySQL80' service`）
   - 机器重启后：`Get-Service MySQL80` = `Stopped`；`Start-Service MySQL80` 报 `Service 'MySQL80 (MySQL80)' cannot be started due to the following error: Cannot open 'MySQL80' service on computer '.'.`（提权后变成「无法启动服务"MySQL80 (MySQL80)"」，仍无细节）
   - `3306` 不通，`mysqld` 进程不存在
   - `Data` 目录下 `DESKTOP-xxx.err` 最后一条是 `Normal shutdown`，之后**没有任何启动记录**

## 证据

### 1. 前台跑 mysqld 才能看到真话

```powershell
# 必须提权，并且 --defaults-file 的路径要加引号（空格路径）
Start-Process -FilePath 'C:\Program Files\MySQL\MySQL Server 8.0\bin\mysqld.exe' `
  -ArgumentList '--defaults-file="C:\ProgramData\MySQL\MySQL Server 8.0\my.ini" --console' `
  -RedirectStandardError "$env:TEMP\err.txt" -NoNewWindow -PassThru
```

不带引号时会出现第二个误导性报错：
```
mysqld: [ERROR] Failed to open required defaults file: C:\ProgramData\MySQL\MySQL
mysqld: [ERROR] Fatal error in defaults handling. Program aborted!
```
（路径被空格截断了，不是 BOM 问题）

带引号后才是真因：
```
mysqld: [ERROR] Found option without preceding group in config file C:\ProgramData\MySQL\MySQL Server 8.0\my.ini at line 1.
mysqld: [ERROR] Fatal error in defaults handling. Program aborted!
```

### 2. BOM 检测

```powershell
$b = [System.IO.File]::ReadAllBytes('C:\ProgramData\MySQL\MySQL Server 8.0\my.ini')
"前4字节: " + (($b[0..3] | % { $_.ToString('X2') }) -join ' ')
# 坏: EF BB BF 23     好: 23 20 4F 62   (23 = '#')
```

## 根因分析

- **已确认根因**：`my.ini` 首字节是 `EF BB BF`（UTF-8 BOM）。MySQL 的 `my_default.cc` 逐行解析配置文件，第一行读到 `\xEF\xBB\xBF# Other default tuning values`，既不是 `[group]` 也不是 `option=value`，于是判定「Found option without preceding group at line 1」，`Fatal error in defaults handling`，进程退出。因为发生在配置解析阶段（早于日志系统初始化），**Windows 服务管理器只拿到一个非零退出码，事件日志和应用日志都没有任何记录**。
- **排除过的假设**：
  - 数据目录损坏 → 不是，`Data` 下 62 个条目完好，`carbon` 库文件还在
  - 权限问题 → 不是，提权后同样失败
  - 端口被占 → 不是，`netstat` 无 3306 监听
  - 磁盘满 → 不是，E/D 盘都有百 GB
- **问题归属**：环境/工具操作（AI 用 `Set-Content -Encoding UTF8` 改配置导致）

## 最小修复

去掉文件头 3 个字节（保留原编码内容不变），然后启服务：

```powershell
# 必须提权
$ini = 'C:\ProgramData\MySQL\MySQL Server 8.0\my.ini'
$b = [System.IO.File]::ReadAllBytes($ini)
if ($b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) {
    [System.IO.File]::WriteAllBytes($ini, $b[3..($b.Length-1)])
}
Start-Service MySQL80
```

实测：15502 → 15499 字节，首字节 `23`（`#`），`MySQL80` 立刻 `Running`，`3306` 通。

## 验证记录

- [x] 复现：改 my.ini 后重启机器，`MySQL80` 变 Stopped 且起不来
- [x] 定位：`mysqld --console` 抓到 `Found option without preceding group ... at line 1`；字节检查确认 BOM
- [x] 修复：剥掉 3 字节 BOM
- [x] 验证：`MySQL80` = Running，`Test-NetConnection 127.0.0.1:3306` = True
- [x] 回归：`carbon` 库 111 表 + 28 视图、`sys_menu` 219 行、`sql_mode` 仍是改后的值（无 `ONLY_FULL_GROUP_BY`）

## 可复用规则

1. **改 Windows 服务读取的配置文件（my.ini / my.cnf / nginx.conf / php.ini）绝不能用 `Set-Content -Encoding UTF8` 或 `Out-File -Encoding UTF8`。**
   - 要无 BOM：`[System.IO.File]::WriteAllText($p, $txt, (New-Object System.Text.UTF8Encoding $false))`
   - PS 7 可用：`Set-Content -Encoding utf8NoBOM`
   - 最稳：`$txt | Set-Content -Encoding ASCII`（配置文件通常纯 ASCII）
2. **改完配置文件必须立刻重启服务验证**，否则问题会延迟到下次重启才爆，而那时已经忘了改过什么。
3. **`Start-Service` 报「Cannot open 'X' service on computer '.'」时**：在非提权会话里这是权限假报错（`Cannot open` ≠ `Cannot find`），提权后重试；如果提权后仍然失败且报「无法启动服务」，说明**程序自己退出了**，必须绕过服务管理器、前台跑可执行文件看 stderr。
4. **前台跑带空格路径的程序参数要加内层引号**：`-ArgumentList '--defaults-file="C:\A B\x.ini" --console'`，否则参数被空格截断，会产生完全无关的第二个报错。
5. 服务起不来时排查顺序：`sc.exe qc <服务名>` 看 BINARY_PATH → 前台跑该 BINARY 看 stderr → 查 `log-error` 指定的 .err → 查事件日志。**事件日志经常什么都没有，别只信它。**

## 适用范围与不适用范围

- 适用：Windows 上任何「服务 + 外部配置文件」组合（MySQL / Nginx / PHP / Apache / Redis）
- 不适用：Linux（mysqld 对 BOM 的容忍度不同，且 systemd 会捕获 stdout 到 journal）；`my.ini` 本来就是 UTF-16 的情况（MySQL 不支持 UTF-16 配置）

## 剩余风险

- `my.ini` 里若有中文注释，剥 BOM 后仍是 UTF-8 字节，MySQL 按本地代码页解析可能显示乱码，但**只影响注释，不影响功能**。
- 本机 MySQL80 已设 `Automatic`，BOM 修掉后开机自启正常；但**若以后再有人用 PowerShell 的 UTF8 参数写这个文件，会原样复发**。

## 关联

- 同源踩坑（同一次操作）：`踩坑-MySQL8的ONLY_FULL_GROUP_BY让GROUP BY非聚合列查询报500且连接池不刷新全局sql_mode.md`
- 本机执行环境陷阱汇总：`踩坑-本机执行环境六个静默陷阱-PS反引号wmic缺失pythonw无stdout.md`
- 数据备份：`my.ini.bak-20261128`（含 BOM 的旧版）已删除，正确内容可从 `C:\Program Files\MySQL\MySQL Server 8.0\` 安装包重新生成