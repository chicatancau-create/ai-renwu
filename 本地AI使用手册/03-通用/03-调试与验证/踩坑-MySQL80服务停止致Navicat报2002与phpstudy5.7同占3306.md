---
title: "踩坑-MySQL80服务停止致Navicat报2002与phpstudy5.7同占3306"
date: 2026-12-20
domain: backend
category: "03-通用/03-调试与验证"
status: verified
severity: medium
stack: [MySQL 8.0, phpstudy, Navicat, Windows Service]
tags: [mysql, MySQL80, Navicat, 2002, 10061, 3306, phpstudy, 端口冲突, 踩坑]
---

# 问题：Navicat 连 localhost:3306 报 2002 (10061)，MySQL80 服务没启动

## 一句话结论

Navicat 连接 `localhost:3306` 报 `2002 - Can't connect to server on 'localhost' (10061)`，根因是 Windows 服务 `MySQL80` 处于 Stopped、3306 无监听。提权 `Start-Service MySQL80` 后恢复。另本机 phpstudy 的 MySQL 5.7 也配 `port=3306`，与 MySQL80 抢同一端口，二者只能同时启动一个。

## 触发条件与影响

- 项目或功能：本机 MySQL 8.0（Windows 服务 `MySQL80`），数据目录 `C:\ProgramData\MySQL\MySQL Server 8.0\Data`，端口 3306
- 环境与版本：Windows 11，MySQL 8.0.45，Navicat Premium 17；另装 phpstudy MySQL 5.7.26（`D:\phpstudy_pro\Extensions\MySQL5.7.26`，`my.ini` 也是 `port=3306`）
- 触发条件：`MySQL80` 服务未运行（Stopped），或 phpstudy 面板先启动了 5.7 占用 3306
- 影响范围：所有连 3306 的客户端（Navicat、命令行、后端服务）报 10061

## 复现步骤

1. 前置条件：`MySQL80` 服务 Stopped
2. 操作：Navicat 连接 `localhost:3306`（root）
3. 预期结果：连接成功，看到数据库列表
4. 实际结果：弹窗 `2002 - Can't connect to server on 'localhost' (10061)`

## 证据

- Navicat 弹窗：`2002 - Can't connect to server on 'localhost' (10061)`（连接属性：主机 localhost，端口 3306，用户名 root，服务器版本 8.0.45）
- `Get-Service MySQL80` → `Stopped`（启动类型 Automatic）；`netstat` 3306 无监听
- 提权 `Start-Service MySQL80` 后 → `Running`；`Test-NetConnection localhost -Port 3306` → `True`
- `mysql.exe -uroot` 无密码返回 `ERROR 1045 (28000): Access denied for user 'root'@'localhost'`（说明服务已响应，只是要密码）
- phpstudy 5.7：`D:\phpstudy_pro\Extensions\MySQL5.7.26\my.ini` 中 `port=3306`（两处）；data 目录只有 mysql/performance_schema 系统库

## 根因分析

- 已确认的根因：`MySQL80` 服务停止，3306 无进程监听 → 连接被拒（10061 = WSAECONNREFUSED）。
- 排除过的假设：端口被占用（netstat 无监听）、密码错误（先到 1045 才是密码问题）、数据目录损坏（服务能正常启动）。
- 问题归属：环境（服务未启动）

## 最小修复

提权启动服务（普通 shell 会报 `Cannot open 'MySQL80' service on computer '.'`，需 `Start-Process -Verb RunAs` 或管理员终端）：

```powershell
Start-Service MySQL80   # 管理员权限
```

## 验证记录

- [x] 定位：`Get-Service MySQL80` = Stopped，3306 无监听
- [x] 修复：提权启动 `MySQL80`
- [x] 验证：状态 Running，`Test-NetConnection localhost -Port 3306` = True
- [x] 回归：`mysql.exe -uroot` 返回 1045（服务正常响应，等待密码）

## 可复用规则

1. 客户端报 `2002 (10061)` 先查服务与端口（`Get-Service *mysql*`、`netstat -ano | findstr :3306`），不要先改配置或重装。
2. 本机有两个 MySQL：系统服务 MySQL 8.0（3306）与 phpstudy MySQL 5.7（同样 3306）。日常只用 8.0；phpstudy 的 5.7 不启动。要并存须把 `D:\phpstudy_pro\Extensions\MySQL5.7.26\my.ini` 的 `port` 改为 3307。
3. 非提权会话 `Start-Service` 报 `Cannot open 'MySQL80' service on computer '.'` 是权限问题（`Cannot open` ≠ `Cannot find`），提权后重试。
4. 两者区别：8.0 是新版（窗口函数、CTE、JSON 增强、默认 `caching_sha2_password`），5.7 是 phpstudy 附带的老版本（默认 `mysql_native_password`，配老 PHP 项目用）。

## 适用范围与不适用范围

- 适用：Windows 本机 MySQL 服务未启动、多 MySQL 实例端口冲突排查
- 不适用：Linux（systemd 管理）；云数据库/远程连接失败（先查网络与安全组）

## 剩余风险

- phpstudy 面板若误启动 5.7，会抢 3306 导致 MySQL80 起不来或启动失败；未修改 phpstudy 配置。
- `MySQL80` 启动类型已是 Automatic，但若之前是手动停止，重启机器后一般会自启。

## 关联

- 相关记录：`踩坑-Windows下my.ini带UTF-8BOM导致MySQL80服务静默启动失败.md`、`踩坑-MySQL8的ONLY_FULL_GROUP_BY让GROUP BY非聚合列查询报500且连接池不刷新全局sql_mode.md`
- 归档：`01_任务归档\2026-12-20_小程序报错与本机开发环境整理\01_报告\2026-12-20_小程序报错与本机开发环境整理.md`
