---
date: 2026-11-27
project: "CodeWeave"
stack: [Windows, DSH, MemSearch-plugin, Node]
status: verified
tags: [engineering-retrospective]
---

# 错误：MemSearch 记忆目录默认写进代码仓库根，触发仓库结构门禁

> 只有可复现、有证据、根因已定位、修复已完成且验证通过的问题才能将 `status` 设为 `verified`。

## 背景、复现与影响

DSH 的 MemSearch 插件（`@zilliz/memsearch-dsh` 0.1.10）会为每个会话所属项目在**项目根目录**创建 `.memsearch/`（内含 `memory/*.md` 与 `.index-state.json`），用于跨会话记忆。

CodeWeave 这类有严格目录门禁的仓库（根目录白名单校验）会因此直接变红：`check-layout.mjs` 报 `根目录禁止新增散落内容：.memsearch`。这不是仓库的问题，是宿主工具往仓库里写数据造成的噪声，但它会**长期掩盖真实的结构违规**，且每次会话结束后都可能再生成。

### 复现步骤

1. 前置条件：Windows + DSH，desktop profile 安装了 `@zilliz/memsearch-dsh`（本项目为 0.1.10）；工作目录为任意受门禁保护的仓库 `G:\CodeWeave`。
2. 操作或命令：在该仓库内正常进行一次需要记忆的会话，然后执行 `node 工程文件/工具/check-layout.mjs`。
3. 预期结果：门禁只反映仓库自身结构。
4. 实际结果：`AssertionError: 根目录禁止新增散落内容：.memsearch`；`git status` 多出 `?? .memsearch/`。

## 现象与证据

- 报错点：`工程文件/工具/check-layout.mjs:7:40`；白名单在 `:6`；`.gitignore` 87 行内无 `.memsearch`。
- 插件源码根因点：`D:\DevCache\.dsh\profiles\desktop\node_modules\@zilliz\memsearch-dsh\index.js` 中

  ```js
  function memsearchDirFor(projectDir) {
    return process.env.MEMSEARCH_DIR || join(projectDir, '.memsearch');
  }
  ```

  即只认全局环境变量，或回落「项目根 + `.memsearch`」，没有「按项目指定目录」的入口。
- 复发证据：就地改完磁盘文件后，仍观察到该目录被重新写回仓库根（两次，跨会话），证明**运行中的插件进程不会重载磁盘上的模块**——必须重启 DSH。

## 问题归属判断

- [ ] 修改前已有问题
- [ ] 本次修改引入的问题
- [x] 环境、依赖或外部服务问题
- 判断依据：`.memsearch/` 由宿主插件生成，非仓库内容、非构建产物，也不受仓库配置控制。

## 根因

插件把「记忆目录」硬编码为「项目根下 `.memsearch`」，只留了一个**全局**环境变量出口（`MEMSEARCH_DIR`，改了会影响本机所有项目）。因此对「需要把记忆数据放到仓库之外、又不想全局生效」的场景没有可用手段，只能在插件侧补一个**按项目覆盖**的出口。

## 最小修复

不改仓库任何文件（仓库侧零改动），改宿主插件侧：

1. 在插件 `index.js` 增加覆盖表读取：`<profile>/memsearch-dir-overrides.json`，profile 由 `process.env.DSH_PROFILE_DIR` 或 `resolve(PLUGIN_DIR,'..','..','..')` 推导；键值都 `resolve()` 后去尾斜杠、转小写比较。
2. `memsearchDirFor` 改为三级：`MEMSEARCH_DIR` > 覆盖表命中（返回绝对路径）> `join(projectDir,'.memsearch')`；任何解析异常回退默认，保证不影响其他项目。
3. 覆盖表内容：

   ```json
   { "G:/CodeWeave": "D:/DevCache/.dsh/profiles/desktop/project-memory/G--CodeWeave" }
   ```

4. 用 profile 内同步脚本把补丁推到 `node_modules`（逐文件 SHA-256 校验），并把源补丁留在 `local-patches/`，重装插件后重跑一次即可恢复。
5. 迁移已有记忆正文（逐个 SHA-256 比对一致后）删除仓库内的旧目录。

## 验证记录

- 格式/Lint：`node --check` 通过（插件 `index.js` 语法）。
- 类型/编译：不适用（纯 JS 插件）。
- 单元/集成/端到端测试：临时探针导入改后的 `index.js`，实测 `f('G:\\CodeWeave')` → `D:/DevCache/.dsh/profiles/desktop/project-memory/G--CodeWeave`；`f('G:\\AIrenwu')` → 仍回落 `G:\AIrenwu\.memsearch`（不影响其他项目）；反斜杠/大小写/尾斜杠写法均能命中。
- 构建：不适用。
- 启动/手动回归：`[通过] node 工程文件/工具/check-layout.mjs` — 输出 `Layout passed: three products, one shortcut each, internal tooling, no external project copies.`；仓库内搜索无 `.memsearch` 目录；`git diff` 仅文档。

## 预防规则

- **适用**：本机任何「宿主工具默认往项目根写数据」的场景（记忆目录、缓存、日志、索引）。
- **动作**：先在宿主 profile 侧找「按项目覆盖」的口子；没有就补一个覆盖表式的出口，而不是改仓库白名单、加 `.gitignore` 例外、或塞一个根级配置文件——后两者会把环境问题固化进仓库，换机器就复发。
- **例外**：若该目录本就是仓库产物（如 `dist/`、`build/`），按仓库既有规则处理，不要外迁。
- **必须记住**：改完宿主插件磁盘文件后**要重启对应进程/宿主**，否则旧模块仍在内存里继续按老逻辑写；出现「明明改了还在写」先怀疑这一点。

## 剩余风险

- 插件升级会覆盖 `node_modules` 内的补丁；重装/升级后需重跑 profile 内同步脚本（源补丁保留在 `local-patches/`）。
- 覆盖表是机器级配置，不随仓库走；换机器需在新机器的 profile 内重建同样的表项。
- 若未来多人共用同一 profile，覆盖表需按项目逐条登记，避免互相干扰。

## 关联

- 项目：CodeWeave（`G:\CodeWeave`），台账 `工程文件/实况审计-20261126/`，问题编号 B2。
- 相关模式：无（单项目事故，暂不升通用模式）。
- 相关提交或文件：插件 `@zilliz/memsearch-dsh/index.js`（本地补丁）、`D:\DevCache\.dsh\profiles\desktop\memsearch-dir-overrides.json`、`工程文件/工具/check-layout.mjs:6-7`。
