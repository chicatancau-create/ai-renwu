---
title: "Windows 下 Java 写死 Unix 绝对路径，日志静默落到盘符根目录"
date: 2026-12-11
domain: backend
category: 03-通用/03-调试与验证
status: verified
severity: medium
stack: [Java, Spring Boot, logback, Windows, Maven]
tags: [日志路径, 路径解析, 根目录污染, jar 内配置, 双碳教学]
---

# 问题：G 盘根目录莫名多出 `home\ruoyi\logs`，日志持续增长

## 一句话结论

Spring Boot 后端 `carbon.jar` 的 `logback.xml` 写死 `<property name="log.path" value="/home/ruoyi/logs" />`（Linux 部署模板原值）；Java 在 Windows 上把 `/` 开头的路径解析成「当前盘符根 + 剩余路径」，不报错、不提示，后端工作目录在 G 盘，于是日志落到 `G:\home\ruoyi\logs`。把 `log.path` 改成相对路径 `logs` 即根治。

## 触发条件与影响

- 项目或功能：双碳教学后端 `carbon.jar`（RuoYi 系，logback 记录 sys-info / sys-error / sys-user 三类日志）。
- 环境与版本：Win11 28000，JDK 1.8（corretto），Spring Boot fat jar 用 `java -jar carbon.jar` 启动。
- 触发条件：任何用 Unix 绝对路径配置「日志/上传/临时目录」的 Java 项目在 Windows 上运行，且工作目录不在系统盘时，目录会建到该工作目录所在盘符的根。
- 影响范围：盘符根目录被污染、日志分散难找；不会报错，极易被当成「谁偷偷装的软件」。

## 复现步骤

1. 前置条件：后端 `logback.xml` 里 `log.path` 为 `/home/ruoyi/logs`，在 `G:\...\carbon-admin\target` 目录下执行 `java -jar carbon.jar`。
2. 操作：启动后端。
3. 预期结果：日志写在项目目录或配置的绝对路径。
4. 实际结果：`G:\home\ruoyi\logs\` 下出现 `sys-info.log` 等文件，`G:\home` 与项目毫无位置关系。

## 证据

- `logback.xml:4`：`<property name="log.path" value="/home/ruoyi/logs" />`。
- `G:\home\ruoyi\logs` 下 13 个 `.log`，`sys-info.log` 首行即 `Starting CarbonApplication using Java 1.8.0_514 ... started by <已脱敏> in G:\...\carbon-backend`，坐实写入者是该后端。
- 直接 `rm -rf G:\home` 报 `Device or resource busy`，`jps -l -v` 显示两个 `java.exe` 均加载 `carbon.jar`（端口 9091/9092），确认为运行中进程持有日志句柄。

## 根因分析

- 已确认的根因：① 配置值是 Unix 绝对路径 `/home/ruoyi/logs`；② Windows 下 `new File("/x/y")` 解析为「当前驱动器根 + `x\y`」，当前驱动器取进程工作目录所在盘；③ logback 不会因为目录不存在而报错，会自己建。
- 排除过的假设：不是某个清理脚本或安装程序所为（时间戳与后端启动时间吻合）；不是 `user.home` 被改（`user.home` 指向用户目录，不会产生盘符根 `home`）。
- 问题归属：配置缺陷（沿用 Linux 模板），非环境偶发。

## 最小修复

1. 源码 `src/main/resources/logback.xml` 的 `log.path` 改为相对路径 `logs`（相对后端工作目录，日志落在项目自己的 `logs\`）。
2. **同时**改 `target/classes/logback.xml` 与 jar 内 `BOOT-INF/classes/logback.xml`——运行时读的是 jar 内那份，只改源码不生效；`target/classes` 是构建中间产物。
3. 停掉占用日志的 java 进程后再删根目录。
4. 同步改所有副本（只读备份、练习副本、归档目录），防止以后从副本启动再次污染。

改 jar 内配置（Python，逐条复制保留原压缩属性，只换 logback.xml 内容）：

```python
import zipfile, shutil, sys
old = '<property name="log.path" value="/home/ruoyi/logs" />'
new = '<property name="log.path" value="logs" />'
for jar in sys.argv[1:]:
    tmp = jar + '.tmp'
    with zipfile.ZipFile(jar, 'r') as zin, zipfile.ZipFile(tmp, 'w', zipfile.ZIP_DEFLATED) as zout:
        hit = False
        for item in zin.infolist():
            data = zin.read(item.filename)
            if item.filename == 'BOOT-INF/classes/logback.xml':
                s = data.decode('utf-8')
                if old in s:
                    s = s.replace(old, new); data = s.encode('utf-8'); hit = True
            zi = zipfile.ZipInfo(item.filename, date_time=item.date_time)
            zi.compress_type = item.compress_type
            zi.external_attr = item.external_attr
            zout.writestr(zi, data)
    print(jar, 'patched' if hit else 'NO MATCH')
    shutil.move(tmp, jar)
```

## 验证记录

- [x] 静态检查：全工作区 `grep -rn 'value="/home/ruoyi/logs"'` 结果为空（共改 20 处：源码 8、`target/classes` 7、jar 内嵌 5）。
- [x] 启动回归：重启后 9091 / 9092 均监听正常，日志生成于 `03-后端\作业版后端\logs\sys-info.log`，含 `Started CarbonApplication in 9.968 seconds`。
- [x] 根目录复查：`Test-Path G:\home`、`Test-Path G:\tmp` 均为 False。
- [x] 关联坑：首次重启失败报 `Connection refused ... 6379`，是 Redis 未运行；先起 `D:\Redis\redis-server.exe` 再起后端即成功（与路径问题无关，但重启后端必查）。

## 可复用规则

1. **在 Windows 上看到盘符根出现 `home` / `usr` / `tmp` / `var` 目录，先找写死 Unix 绝对路径的配置**：logback `log.path`、`application.yml` 的 `upload-path` / `temp-dir`、脚本里的 `/tmp/xxx`。用 `grep -rn 'value="/'` 这类模式扫配置最直接。
2. Java 项目的日志/上传目录一律写**相对路径**或用 `${user.dir}` / 系统属性推导，不写 `/xxx` 裸路径。
3. **改 jar 运行配置必须改 jar 内那份**（`BOOT-INF/classes/*.xml`），只改源码目录不生效；重新 `mvn package` 会以已改好的源码重打包，结果一致。
4. 删除被进程持有的日志目录前，先 `jps -l -v` 或 `Get-CimInstance Win32_Process` 定位 java 进程并停止。
5. 修完顺手把工程的所有副本（只读备份、练习副本、归档）一起改，否则从副本启动会复发。

## 适用范围与不适用范围

- 适用：任何在 Windows 上跑的 Java/Spring Boot 程序，配置里出现 `/` 开头的绝对路径。
- 不适用：Linux/容器内运行（`/home/ruoyi/logs` 本就是合法路径）；已用相对路径或 `${user.dir}` 的项目。

## 剩余风险

- 只读备份与归档目录里的配置也被修改，严格说备份不再「原样」；如需保留原样可单独回滚，不影响运行。
- 后端启动依赖 Redis/MySQL，本次未改动启动脚本；以后手工起后端前先确认 6379、3306 在监听。

## 关联

- 相关记录：[[踩坑-无BOM的UTF8脚本被按GBK解码致中文路径报成文档已损坏]]（同为 Windows 路径/编码类静默坑）、[[踩坑-GitBash调cmdkey的list被MSYS改写成路径]]（同为 `/` 开头被平台改写）
- 相关分类：[[03-通用/03-调试与验证/README|调试与验证]]
- 相关任务：`01_任务归档\2026-12-11_双碳后端日志路径修复与G盘根目录清理\01_报告\2026-12-11_双碳后端日志路径修复与G盘根目录清理.md`
- 相关代码：`06-练习工程\03-后端\{作业版后端,重置版后端}\carbon-admin\src\main\resources\logback.xml`
