---
title: "ZIP交付必须标准斜杠路径并双工具回读"
date: 2026-12-21
domain: backend
category: 工程规范与安全
status: verified
severity: medium
stack: [Node.js 26, adm-zip, PowerShell Compress-Archive, Python zipfile, Windows]
tags: [zip, 打包, 交付, 中文文件名, 回读, 课程作业]
---

# 问题：ZIP 交付必须用标准 `/` 路径并做「全量逐字节回读 + 独立工具复检」

> `verified`：音乐平台服务端作业交付打包中复现、定位、修复并验证（2026-12-20~21）。

## 一句话结论

`Compress-Archive` 生成的 ZIP 条目用反斜杠分隔且旧包会滞留过期源码；交付 ZIP 必须用 `adm-zip` 等按 ZIP 规范写 `/` 路径的工具生成，并做「全文件逐字节回读 + Python zipfile 独立复检」双道校验，不能只核对少数"必需文件"。

## 触发条件与影响

- 项目或功能：音乐平台服务端作业提交包（`npm run package`）。
- 环境与版本：Windows 11、Node v26.13.1、PowerShell 7 `Compress-Archive`、`adm-zip 0.6.1`、Python（DSH 运行时，带 `zipfile`）。
- 触发条件：①用 PowerShell `Compress-Archive` 打包含中文文件名的项目；②源码多轮修复后直接复用旧 ZIP；③回读校验只挑几个必需文件做字节比较。
- 影响范围：非 Windows 解压器（如 Info-ZIP `unzip`）把 `music-server\docs\xxx` 显示成单层乱码文件名，目录结构无法还原；老师拿到的包与当前源码不一致；错误证据声称"通过"。

## 复现步骤

1. 前置条件：项目含中文文件名（如 `docs/项目说明书.md`），源码在打包后又修改过。
2. 操作或命令：`Compress-Archive -LiteralPath <dir> -DestinationPath <zip>`；随后用 `unzip -l` 列表、与工作区逐文件哈希比较。
3. 预期结果：ZIP 内为 `music-server/docs/项目说明书.md`，全部文件与当前源码一致。
4. 实际结果：48 个条目全部为反斜杠路径；19 个文件与当前源码不一致（旧 SQL、旧 app.js 等）；此前 `package-check.json` 还声称"8 项必需交付物逐字节一致"，与事实矛盾。

## 证据

- `unzip -l` 对旧包输出：`music-server\database\音乐软件数据库.sql` 等反斜杠条目，中文名乱码；逐文件哈希比较 19/48 不一致（含 `database/音乐软件数据库.sql`、`src/app.js`、`package.json`）。
- GNU tar 在 Windows 上报 `tar: Cannot connect to G: resolve failed`（把 `G:\...` 当远程主机），证明该环境不能用 `tar -a -c -f` 出 ZIP。
- 修复后用 `adm-zip` 重建：Node 侧全量 `getData()` 逐字节相等 + Python `zipfile` 独立断言 `"\\" not in name` 与中文名存在，双道均通过；`unzip -l` 显示 `music-server/docs/项目说明书.md` 等标准路径。
- 关联归档：`G:\AIrenwu\01_任务归档\2026-12-20_音乐平台服务端作业\01_报告\2026-12-20_音乐平台服务端作业.md`。

## 根因分析

- 已确认的根因：①`Compress-Archive`（及部分 Windows 工具）写入的条目名用 `\` 分隔，违背 ZIP 规范的 `/`；②打包脚本缺乏"源码变更后旧包失效"的防护与全量比对；③只回读必需文件让其余 40 个文件的漂移不可见。
- 排除过的假设：不是 GNU tar 参数问题（换 `-f` 长短参均报同一错，工具本身不适配）；不是中文编码问题（UTF-8 标志正确，坏在分隔符）；不是解压器 bug（Python zipfile 与 adm-zip 双侧复现一致）。
- 问题归属：本次修改引入（打包脚本选型）＋ 交付流程缺校验。

## 最小修复

1. 打包工具改为 `adm-zip`：`zip.addFile('music-server/' + 相对路径)` 全部用 `/`；打包前显式收集文件清单，禁止 `.env`、`node_modules`、`coverage`、`dist-submit`、运行时 `storage/files` 入包。
2. 回读改为**全量**：`zip.getEntries()` 数量必须等于清单数，每个条目 `getData()` 与工作区原文件 `Buffer.equals`；再叠加 Python `zipfile` 独立断言路径分隔符与必需文件存在。
3. 目标 ZIP 已存在时默认拒绝覆盖，需显式 `--force`；证据 JSON 只写实际执行过的校验结果。

## 验证记录

- [x] 格式化或静态检查：ESLint 通过（打包脚本重写后）。
- [x] 类型检查或编译：不适用（纯 JS）。
- [x] 单元、集成或端到端测试：`npm run package -- --force` 输出 `readback: 通过`、`pythonZipfileReadback: ok`、48 条目。
- [x] 构建：干净副本验证——ZIP 解压到临时目录后 `npm ci` + `npm test`（95 通过/2 跳过）+ `npm run lint` 全过。
- [x] 启动或手动回归：`unzip -l` 目视核对路径与中文名正常。

## 可复用规则

- 交付 ZIP 一律用程序化工具（`adm-zip`/`yazl` 等）按 `path.join` 后强制 `replaceAll('\\','/')` 写条目名；Windows 桌面环境不要用 `Compress-Archive` 出跨平台交付包，也不要用 GNU tar 出 ZIP。
- 打包脚本的回读校验必须是**全量逐字节**，且至少再经一个独立实现（如 Python `zipfile`）复核路径分隔符与文件数；只核对"必需文件"等于没校验。
- ZIP 目标已存在时默认失败并要求显式 `--force`，防止把过期包当新包交出去；证据文件只能记录当次真实执行的校验，不得沿用上次结论。

## 适用范围与不适用范围

- 适用：课程/项目交付 ZIP、含中文文件名的跨平台压缩包、需要老师或他人解压还原目录结构的场景。
- 不适用：仅本机 Windows 自用、且确定只用 Windows 资源管理器/PowerShell 解压的临时压缩；已经确认接收方只处理 tar.gz 的交付。

## 剩余风险

- 若接收方系统不支持 UTF-8 文件名标志（极老解压器），中文名仍可能显示异常；必要时另出一份 ASCII 文件名副本。

## 关联

- 相关记录：[[03-通用/04-工程规范与安全/规则-交付zip平铺打包与四步自检|交付 zip 平铺打包与四步自检]]（本条在其基础上补充「反斜杠路径」与「双工具回读」两个新判据）。
- 相关分类：[[03-通用/04-工程规范与安全/README|工程规范与安全]]。
- 相关代码、命令或文档：`G:\fullstack-code\全栈项目工程\music-server\scripts\package.js`、`evidence\package-check.json`。
