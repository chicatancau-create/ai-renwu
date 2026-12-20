---
title: "Node 26 起官方包不再自带 corepack，指向它的包装器必坏——绕开 corepack 改用运行时自带 pnpm"
date: 2026-12-16
domain: common
category: 调试与验证
status: verified
severity: medium
stack: [Node.js, fnm, corepack, pnpm, Windows, Python 标准库]
tags: [corepack缺失, fnm, 包装器死链, 应用内置pnpm, 版本对齐守卫, DSH]
---

# 问题：`corepack pnpm@x` 报 Cannot find module corepack.js，导致依赖版本对齐永远失败

> `needs-review` 表示尚未完成验证；只有复现、定位、修复和验证都完成后，才改为 `verified`。

## 一句话结论

**Node.js 26.x 的官方安装包已经不带 corepack**（`node_modules` 里只剩 `npm`，16.x 还带 `corepack`）。
本机 `D:\node-global\corepack.cmd` 是硬编码指向 `D:\nodejs-current\node_modules\corepack\dist\corepack.js` 的手写包装器，
而 `D:\nodejs-current` 是 junction → `D:\fnm\aliases\default` → `v26.13.1`，该路径不存在 corepack ⇒ 每次调用都 `MODULE_NOT_FOUND`。
凡是靠 `corepack pnpm@x install` 拉依赖的脚本（本例 DSH 的启动守卫）都会**静默失败**，表现为"配置已改对但包永远是旧的"。

## 触发条件与影响

- 项目或功能：DeepSeek Harness 启动守卫 `D:\DSH-Guard\dsh_kernel_sync.py`，用 `corepack pnpm@<ver> install` 对齐 profile 里 `@deepseek-ai/*` 的版本。
- 环境与版本：Windows 11 + fnm 管理 Node（`D:\nodejs-current` junction → `D:\fnm\aliases\default` → **v26.13.1**）；`D:\node-global\corepack{,.cmd}` 为手写包装器。
- 触发条件：内核自更新（0.2.3-alpha.2 → 0.3.0-rc.2）后，profile 的 overrides 钉旧版被判为"降级"、旧包遮蔽新内核；守卫尝试自动修。
- 影响范围：守卫每次 install 退出码 1，`node_modules` 里 8 个 `@deepseek-ai/dsh-*` 仍停在旧版；每次启动弹「内核/插件版本对齐失败」；直接调用 `corepack pnpm --version` 报 `Cannot find module 'D:\nodejs-current\node_modules\corepack\dist\corepack.js'`。

## 复现步骤

1. 前置条件：fnm 默认版本为 26.x；`D:\node-global\corepack.cmd` 内 `SET "_cli=D:\nodejs-current\node_modules\corepack\dist\corepack.js"`。
2. 操作或命令：`cmd /c "corepack pnpm --version"`，或跑 `python D:\DSH-Guard\dsh_kernel_sync.py`。
3. 预期结果：pnpm 正常报版本；守卫装包成功、版本对齐。
4. 实际结果：`Error: Cannot find module 'D:\nodejs-current\node_modules\corepack\dist\corepack.js'`；守卫 `[安装] 退出码=1`，`[失败] 装完仍有包不对`。

## 证据

- `D:\fnm\node-versions\v26.13.1\installation\node_modules` 只有 `npm`；`v16.20.2\installation\node_modules` 有 `corepack` 和 `npm`。⇒ 26 起官方不带 corepack。
- `Get-Item D:\nodejs-current` → Junction → `D:\fnm\aliases\default`；`D:\fnm\aliases\default` → Junction → `D:\fnm\node-versions\v26.13.1\installation`。
- `Test-Path D:\nodejs-current\node_modules\corepack\dist\corepack.js` = False。
- `node -v` = v26.13.1；`npm -v`（用 npm-cli.js）= 11.20.0（npm 本身正常，坏的只有 corepack）。
- `D:\node-global\corepack.cmd` 正文：`SET "_cli=D:\nodejs-current\node_modules\corepack\dist\corepack.js"`。

## 根因分析

- 已确认的根因：**corepack 从 Node 官方发行包里被移除了**（26.x 不再随附），而包装器仍按 16.x/24.x 时代的布局硬编码绝对路径指向它。不是路径写错，是**目标文件本身不再存在**。
- 排除过的假设：①不是 junction 坏了——`D:\nodejs-current`、`D:\fnm\aliases\default` 两层 junction 都正常解析到 v26.13.1；②不是 npm 坏了——npm 11.20.0 可正常执行；③不是 PATH 问题——corepack 能解析到 `D:\node-global\corepack.cmd`，是它内部指向的 js 缺失。
- 问题归属：环境或依赖（Node 大版本升级带来的发行包构成变化）。

## 最小修复

**绕开 corepack，直接用运行时自带的 pnpm。** 本例应用（DeepSeek Harness）在
`D:\DeepSeek Harness\resources\runtime\primary-runtime\dependencies\pnpm\bin\pnpm.mjs` 自带 pnpm 11.28.5。
把守卫里的 `corepack pnpm@<ver> install` 改为：

```python
BUNDLED_PNPM = os.path.join(APP, "resources", "runtime", "primary-runtime",
                            "dependencies", "pnpm", "bin", "pnpm.mjs")
subprocess.run(["node", BUNDLED_PNPM, "install", "--no-frozen-lockfile"],
               cwd=PROFILE, capture_output=True)
```

为什么这样改：应用升级时自带 pnpm 会跟着升级，版本天然与内核匹配，不依赖任何全局包装器；也不再受 Node 大版本是否带 corepack 影响。
影响面：只改守卫这一处调用，不动应用、不动全局 npm、不动 profile 配置。

> 也可 `npm i -g corepack` 重新装回 corepack，但那是"给一台 Node 已经不带它的机器再补一层"，且仍受包装器硬编码路径约束；对"应用自带 pnpm"这类场景，直接用自带 pnpm 更稳、更少依赖。

## 验证记录

- [x] 格式化或静态检查：改后 `python -m py_compile dsh_kernel_sync.py` 通过。
- [x] 类型检查或编译：不涉及。
- [x] 单元、集成或端到端测试：`python dsh_kernel_sync.py --check` 退出码 0，「全部对齐，无需修复」。
- [x] 构建：`node <内置pnpm.mjs> install --no-frozen-lockfile` 退出码 0；8 个 `@deepseek-ai/dsh-*` 实装全部回到 0.3.0-rc.2。
- [x] 启动或手动回归：**造漂移**——把 `pnpm-workspace.yaml` 的 overrides 临时改回 `0.2.3-alpha.2`，跑守卫，退出码 1（=检测到并已修好），版本全部修回 0.3.0-rc.2；重启应用无「版本对齐失败」弹窗、无崩溃日志。

## 可复用规则

- **Node 大版本升级后，先确认官方发行包还带不带某个工具**：`ls <node>\node_modules` 看有没有 `corepack`。26.x 起没有 corepack，只有 npm。任何指向 `node_modules/corepack/...` 的包装器/脚本都会随之失效。
- **优先用「运行时/应用自带的 pnpm」而不是全局 corepack**：路径写进脚本常量、从宿主的 `versions.json` 或固定相对位置读，升级时天然跟版本走。
- **诊断「包装器报 Cannot find module」先 `Test-Path` 目标文件**：目标不存在 ≠ 路径拼错；要先判断是"文件被删/从未存在"还是"路径变了"。
- **改完守卫必须造漂移验一遍**：把配置改回旧值再跑，确认它真能自动修，而不是只测"当前已对齐返回 0"。

## 适用范围与不适用范围

- 适用：fnm/nvm 等版本管理器下 Node 大版本切换；任何依赖 corepack 拉 pnpm/yarn 的脚本；应用自带运行时依赖（Electron 应用的 bundled pnpm）的场景。
- 不适用：仍用 Node ≤ 24 且 corepack 完好、且没有自带 pnpm 可用的环境——那种情况修 corepack 包装器路径或 `npm i -g corepack` 即可。

## 剩余风险

- 若应用更新改了 runtime 目录结构，`BUNDLED_PNPM` 常量需重新核对路径（守卫会 `[失败] 找不到应用自带的 pnpm` 并退出码 2，属安全失败，不会误装）。
- `corepack.cmd` 包装器本身仍是坏的死链，未修（本次选择绕开而非修复）。若将来有其它脚本仍调 `corepack`，会继续报同样的错，需一并改为内置 pnpm 或补装 corepack。

## 关联

- 相关记录：[[规则-宿主自更新时钉版要用启动守卫按宿主自带版本自动对齐]]（守卫本体的设计与语义）、
  [[踩坑-钉死内核同名包版本遇宿主自更新即降级致启动fatal]]（本条的上游现象）、
  [[踩坑-卸载MSI版Node24后npm包装器死链与全局前缀丢失]]（同族：包装器硬编码 `D:\Node.js` 死链，本次是 `node_modules/corepack` 随 26 移除）
- 相关分类：`03-通用/03-调试与验证`、`03-通用/04-工程规范与安全`
- 相关代码、命令或文档：`D:\DSH-Guard\dsh_kernel_sync.py`、`D:\DeepSeek Harness\resources\runtime\primary-runtime\dependencies\pnpm\bin\pnpm.mjs`、
  `D:\node-global\corepack.cmd`、任务报告 `01_任务归档\2026-12-16_DSH统一安装与清理补丁\01_报告\2026-12-16_DSH统一安装与清理补丁.md`
