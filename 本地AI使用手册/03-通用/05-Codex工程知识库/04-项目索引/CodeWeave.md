---
project: "CodeWeave"
status: verified
last_verified: 2026-11-26
tags: [project-index]
---

# CodeWeave

> 三端编程学习产品（核心＝代码执行可视化）。本页是机器级入口指针；**逐条实况与问题台账以仓库内审计文件为权威**，见「相关经验」。

## 入口信息

- 仓库路径：`G:\CodeWeave`（cwd 即此；DSH 安装 checkout 在 `D:\DeepSeek Harness\resources\app.asar\dsh\`，二者不同）。
- 默认分支：`main`；当前工作分支 `codex/project-layout-20261106`（领先 main 1 个 docs 提交）。双远端 `origin`=github.com/chicatancau-create/CodeWeave、`gitcode`=gitcode.com/zhoumoyukuai/CodeWeave，审计时完全同步。
- 协作边界（仓库 `AGENTS.md` + `网页端/工程文件/总工程/网页端总工程.md:26-30`）：Codex＝后端/API/数据/安全/最终审查；Flash＝机械重复工作，不得改业务规则或删文件；麦当劳模型＝UI 交互，不得改后端语义或越 API 边界。
- 项目简介：网页端（React 浏览器工作台）＋应用端（Qt Quick 桌面 EXE）＋移动端（Android Compose 只读客户端），共用一个本机统一内容服务（Node，零第三方依赖，node:sqlite）。

## 技术栈

- 网页端：React 19.2.8 / Vite 8.2.1 / TS 5.9.3 / Vitest 4.1.11 / ESLint 10.10.0；后端 23 个 `.mjs`（node:sqlite、scrypt），node v24.15.0。
- 应用端：Qt 6.8.3 msvc2022_64（Quick/Qml/QuickControls2/Network）/ C++23 / CMake≥3.25（本机 4.4.4）+ Ninja 1.13.2 + MSVC VS2022；core `/MT` 与 ui-qt `/MD` 必须两棵构建树。
- 移动端：Kotlin 2.0.21 + Compose（AGP 8.7.3、Gradle 8.9、JVM toolchain 17、compileSdk 35/minSdk 26/targetSdk 35）；另有独立 C++20 `mobile-core`（不在 Gradle 内，占位）。
- 包管理器：`pnpm@12.4.1`（corepack 0.34.6），锁文件 `pnpm-lock.yaml`；`packageManager` 字段固定。
- 数据库/外部服务：本机 SQLite（`工作区/data/runtime/unified-local/unified.sqlite`）；统一服务仅监听 `127.0.0.1:4173`。

## 关键目录与文件

- 目录铁律（`AGENTS.md`）：三端＝`网页端/`、`移动端/`、`应用端/`；每端外层仅一个启动 `.lnk`；源码在 `项目/`、文档在 `工程文件/`；应用端 SDK 在 `开发环境/`、唯一当前构建 `构建产物/qt/current/`；`.local` junction（app/prep/qt，另有 mobile）供 Qt 英文路径构建。
- 应用入口：网页 `网页端/项目/src/main.tsx`；应用 `应用端/项目/native/ui-qt/platform/ui_main.cpp`（4373 行，约 87% 是测试挂具）；移动 `移动端/项目/mobile-app/.../MainActivity.kt`。
- 配置示例：`网页端/项目/server/config/codeweave.local.json`（port=4173，gitignore 忽略，新机器必缺）；`工作区/config/*.example.json`（默认值与实际漂移）。
- 测试目录：网页 `网页端/项目/tests`＋`src/**/*.test.*`；应用 `应用端/项目/native/tests`＋CTest；移动 `mobile-app/src/test`（仅 2 用例）。
- 契约：`工程文件/contracts/openapi.yaml`（34 路径，1.0.0）＋`legacy-course-ids.json`＋`unified-learning.fixture.json`。
- **实况台账（权威）**：`工程文件/实况审计-20261126/`——`00_实况总账.md`（＋01 网页/02 应用/03 移动/04 横切）＋ **`05_改动登记.md`（先看这份：哪些文档被追加了什么、哪些完全没动、哪些改动已回滚）**。

## 已验证命令（最后验证 2026-11-26）

- 网页（在 `网页端/项目`）：`corepack pnpm run verify`（七步：audit:boundary→contract:check→typecheck→lint→test:coverage→build→server:check）今日全绿；单跑 `corepack pnpm typecheck` / `lint` / `test`（95 文件/1340 项）/ `build` 均过。
- 应用：`node --test 应用端/项目/tests/*.test.mjs`（4/4，注意 Node 24 不支持 `--test tests/` 目录写法）；构建走 `工程文件/工具/构建当前Qt.cmd`（含 vcvars）；`ctest`（11/11，证据 `构建产物/qt/current/Testing/Temporary/LastTest.log`）。
- 移动：`gradlew assembleDebug/testDebugUnitTest/lintDebug`（需先设对环境，见下）；`node 移动端/项目/scripts/boundary-check.mjs`（仅 8 个 existsSync，弱门禁）。
- 全局：`node 工程文件/工具/check-layout.mjs`（**当前 exit 0「Layout passed」**；11-27 已从项目外解决 B2，见下）。

## 特殊约束与风险

- **框架文档与实现存在矛盾，动手前必读实况台账**：①应用端总工程「无端口/不要求 Node」vs `launch-app.ps1` 无条件拉统一服务（无用户开关）；②`应用端后端工程.md:332`「facade 不含文件路径写入」已被多处违反（有意设计，文档未同步）；③移动端文档自称「骨架/未编 APK」，实际已是可运行 MVP 且 11-25 出过 APK。
- 已知环境依赖（移动构建不可复现）：需 JDK17（PATH 的 java 是 Temurin 25，Gradle 8.9 不支持）＋android-35 platform（仅在 `C:\Program Files (x86)\Android\android-sdk`）＋emulator（仅在 `C:\Users\Admin\AppData\Local\Android\Sdk`，只有 android-37）＋`GRADLE_USER_HOME=D:\DevCache\CodeWeave-Gradle`；两套 SDK 各缺一半，仓库内零记录。
- 不应执行的破坏性操作：不 `git add -A`/目录级提交（多会话共用索引）；不重建用户删过的目录；C 盘不放下载实体；`工作区/data` 真实账户数据（含手机号/scrypt 哈希，gitignore 未入库）勿删勿提交；备份归 `G:\数据备份\`，不在仓库内堆历史副本。
- 当前红灯：~~根 `.memsearch`~~ **已于 2026-11-27 从项目外解决，11-28 重启 DSH 后实测生效**（B2 关闭）。做法：不改仓库、不改门禁白名单，改 DSH profile 侧覆盖表 `D:\DevCache\.dsh\profiles\desktop\memsearch-dir-overrides.json`，把 `G:/CodeWeave` 的记忆目录重定向到 `D:\DevCache\.dsh\profiles\desktop\project-memory\G--CodeWeave`；仓库内 0 文件新增，`check-layout` 实测 exit 0。重启后新会话记忆已落在项目外（`2026-11-28.md` @08:01）。若某次又在根看到 `.memsearch/`，是未重启 DSH 的旧插件进程写的残留，删掉即可。可复现经验见 `02-错误复盘` 的 memsearch 条目。

- **「7 天后必卡死」指的是移动端 H5/H6，不是 MemSearch**（常见误解，先分清）：`/api/auth/me` 无会话时返回 200 `{"data":null}`，而 `移动端/项目/mobile-app/src/main/java/com/codeweave/mobile/UnifiedContent.kt:27` 的 `getJSONObject("data")` 会抛 `JSONException`（非 `ServiceError`），`MainActivity.kt:79-86` 据此判不出「会话过期」→ 用户看到英文报错、刷新永远失败、只能手动退出。会话 TTL 是 7 天，所以**到期后必然触发**。同批还有 H6：`MainActivity.kt:81` 把 403 的 `vault_private`/`owner_vault_mismatch` 当成过期，会顺手删掉该账户全部离线缓存。两处同批修才算闭合。
- 安全合格面（审计确认）：后端全参数化 SQL、scrypt N16384、登录限流 10/15min、CSRF（Sec-Fetch-Site+Origin/Host）、路径穿越防护、body≤100000B、幂等键两端一致、发布单写者串行。

## 相关经验

- 错误复盘：[2026-11-27-MemSearch 记忆目录写进代码仓库.md](../../02-错误复盘/2026-11-27-MemSearch记忆目录写进代码仓库.md)（可复现：插件默认在项目根生成 `.memsearch/`，被仓库结构门禁拦截；已验证修复＝profile 侧覆盖表重定向，仓库零改动）。审计本身的 83 项问题在仓库台账，不单列。
- 模式：无新增通用模式（单次项目审计不升通用模式，遵知识库 README）。
- 备注：**未来任何 AI 接手 CodeWeave，先读 `G:\CodeWeave\工程文件\实况审计-20261126\00_实况总账.md` 与对应端明细，再读各端总工程；16 份过时文档顶部已加可 grep 标记 `特注·实况2026-11-26`。** 命令/版本最后验证 2026-11-26；不写凭据。

## 首次接入完成条件

- [x] 已读取仓库文档、`AGENTS.md` 和贡献指南。
- [x] 已确认技术栈、版本文件、包管理器和锁文件。
- [x] 已核对关键目录、配置示例、测试和部署入口。
- [x] 已实际执行可用的检查/测试/构建命令并记录未执行项（移动构建未重跑、应用未重新部署、POST 未实测以免污染数据）。
- [x] 已记录特殊约束、环境依赖、剩余风险和最后验证日期。