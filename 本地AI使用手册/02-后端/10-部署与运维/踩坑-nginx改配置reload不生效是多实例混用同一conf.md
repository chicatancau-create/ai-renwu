---
title: "nginx 改了配置 reload 不生效：多实例混用同一 conf"
date: 2026-12-16
domain: backend
category: "部署与运维"
status: verified
severity: medium
stack: [Nginx, Windows]
tags: [nginx, reload, 多实例, conf, windows, 部署]
---

# 踩坑：nginx 改了配置 reload 不生效，是多实例混用同一 conf

## 一句话结论

在 Windows 上改了 `nginx.conf` 的 `root` 后 `nginx -s reload` 报 `signal process started` 却仍返回旧产物，真因是机器上有**两组 nginx 实例混用同一份 conf**：`-s reload` 只发给 `logs/nginx.pid` 记录的实例，真正在监听目标端口的可能是另一个 master 及其 worker。处理办法是**先终止全部旧 nginx 进程，再用单一实例重启**。

## 触发条件与影响

- 项目或功能：双碳教学工程本地 nginx 多站部署（8088/8081/8080 官方站 + 8188/8181/8180 Vue3 站）
- 环境与版本：Windows 11，nginx.exe（Windows 版），同一 `conf/set5_01_vue2.conf` 被多个实例加载
- 触发条件：改了 conf 里某个 `listen` 的 `root`，执行 `nginx -s reload`
- 影响范围：配置看似生效、实际仍走旧产物；排查时容易误判成「配置写错」或「缓存」

## 复现步骤

1. 前置条件：机器上先后启动过多次 nginx（例如旧的 master 仍在，又新起了一个）。
2. 操作：改 conf 的 8188 root 后执行 `cd <nginx目录> && ./nginx.exe -s reload -c conf/set5_01_vue2.conf`。
3. 预期结果：8188 返回新 `root` 下的产物（入口哈希变化）。
4. 实际结果：`curl http://127.0.0.1:8188/` 仍返回旧产物；error.log 只有 `signal process started`，没有报错。

## 证据

进程父链实测（`Get-CimInstance Win32_Process -Filter "Name='nginx.exe'"`）暴露两个独立 master：

```
ProcessId  ParentProcessId  CommandLine
18192      25568            ...nginx.exe -c conf/set5_01_vue2.conf   ← 旧 master
43092      18192            ...nginx.exe -c conf/set5_01_vue2.conf   ← 其 worker
41568      23776            ...nginx.exe -c conf/set5_01_vue2.conf   ← 新 master
38408      41568            ...nginx.exe -c conf/set5_01_vue2.conf   ← 其 worker
```

`logs/nginx.pid` 只记录 41568；而 `Get-NetTCPConnection -LocalPort 8188` 显示监听者是 43092（旧 master 的 worker）。`-s reload` 只作用于 pid 文件里的 41568，旧实例 43092 纹丝不动。

## 根因分析

- 已确认的根因：多次启动 nginx 产生多个 master 进程，各自加载同一 conf 并争抢端口；Windows 下后启动的实例若端口被占会静默失败或只起 master，`nginx.pid` 被覆盖成最新 master，导致 `-s reload` 发错对象。
- 排除过的假设：不是浏览器缓存（`curl` 直接看到旧哈希）；不是 conf 语法错误（`nginx -t` 通过）；不是文件权限。
- 问题归属：环境或依赖（多实例状态），非配置内容错误。

## 最小修复

1. 先查清全部实例与父链，确认有几组 master/worker：
   ```powershell
   Get-CimInstance Win32_Process -Filter "Name='nginx.exe'" |
     Select-Object ProcessId, ParentProcessId, CommandLine | Format-List
   Get-NetTCPConnection -LocalPort 8188 -State Listen | Select-Object OwningProcess
   ```
2. 终止全部旧 nginx 进程（按 PID 精确停，不用通配）：
   ```powershell
   Stop-Process -Id 18192,43092 -Force
   ```
3. 用单一实例重启：
   ```bash
   cd <nginx目录> && ./nginx.exe -c conf/set5_01_vue2.conf
   ```
4. 验证：`curl` 入口哈希变化，且 `Get-NetTCPConnection` 显示的监听进程就是新 worker。

## 验证记录

- [x] 格式化或静态检查：`nginx -t` 通过
- [ ] 类型检查或编译：不适用
- [ ] 单元、集成或端到端测试：不适用
- [ ] 构建：不适用
- [x] 启动或手动回归：终止旧实例后单一实例重启，8188 入口由 `index-80ce9442.js` 变为新哈希；还原配置后再次 reload 正确回到 workspace 产物

## 可复用规则

- **改 nginx 配置前先确认只有一个 master**：`Get-CimInstance Win32_Process` 看父进程链，或 `Get-NetTCPConnection -LocalPort <端口>` 看监听 PID 是否等于 `logs/nginx.pid`。
- `-s reload` 不生效时，第一反应是「有几个 nginx 实例」，而不是改配置或清缓存。
- 终止实例按具体 PID，不用通配；Windows 下 `taskkill /PID <pid> /T /F` 在 Git Bash 里可能因路径转换报错，改用 `Stop-Process -Id <pid> -Force`。

## 适用范围与不适用范围

- 适用：Windows 本地多站 nginx、反复起停后出现「改了配置不生效」。
- 不适用：Linux systemd 管理的单实例 nginx（`systemctl reload nginx` 通常可靠）；容器内单进程 nginx。

## 剩余风险

未发现已知剩余风险。

## 关联

- 相关记录：[[02-后端/10-部署与运维/经验-双碳GZ031竞赛端口口径与Nginx三站部署速查]]
- 相关分类：[[02-后端/10-部署与运维/README]]
- 相关代码、命令或文档：`D:\AI-Tool-State\carbon-competition\nginx\conf\set5_01_vue2.conf`
