---
title: "vite build 报 esbuild 临时文件 Access is denied：改 terser + 双 target esnext"
date: 2026-12-12
domain: frontend
category: "构建与工程化"
status: verified
severity: medium
stack: [vite, esbuild, terser, windows]
tags: [vite, esbuild, terser, windows-temp, build]
---

# 问题：`npm run build` 报 `[vite:esbuild-transpile] remove ...esbuild-xxx: Access is denied`

> `verified`：三套 vite 4.5.3 工程（双碳 Vue3 重置版）同机连续复现，改配置后三套构建全部通过。

## 一句话结论

vite 构建在 `rendering chunks` 阶段抛 `[vite:esbuild-transpile] remove C:\Users\<用户>\AppData\Local\Temp\esbuild-xxx: Access is denied`，与代码无关，是 esbuild 的 transform/transpile 服务在 Windows Temp 建临时文件做 IPC、删除时被（杀毒/索引/权限）占用；解法是让构建链路**不再走 esbuild 的转译与压缩**：`minify:'terser'` + `build.target:'esnext'` + `esbuild.target:'esnext'` 三处同设。

## 触发条件与影响

- 项目或功能：vite 4 + vue3 项目 `npm run build`
- 环境与版本：vite 4.5.x、esbuild 0.18.x、Windows 11（Temp 在 C 盘用户目录）
- 触发条件：构建进入 `rendering chunks`（esbuild 压缩/语法降级阶段）；重试偶发可过但大概率复现
- 影响范围：构建中断，`dist` 不产出或半产出；`npm run dev` 不受影响

## 复现步骤

1. 前置条件：本机 Windows，工程正常
2. 操作或命令：`npm run build`
3. 预期结果：`✓ built in x.xs`
4. 实际结果：`✓ 2608 modules transformed` → `[vite:esbuild-transpile] remove C:\Users\...\Temp\esbuild-xxx: Access is denied` → `error during build`（注意 `✓ built` 也会打出来，但随后报错）

## 证据

- 连续两次构建在同一类文件名上报错（esbuild-<hash> 临时文件），换 `TEMP=/tmp TMP=/tmp` 环境变量仍复现（esbuild 的 Windows 服务仍用系统 API 落盘 Temp）。
- 单独 `node -e "require('esbuild').buildSync(...)"` 与 `esbuild.transform` 直测正常，说明是 vite 调 esbuild 服务时的临时文件删除链路，不是 esbuild 二进制损坏。
- 证据归档：`G:\AIrenwu\01_任务归档\2026-12-12_双碳Vue3系统菜单复刻\01_报告\2026-12-12_双碳Vue3系统菜单复刻.md`。

## 根因分析

- 已确认的根因：esbuild 服务进程在 Windows 用户 Temp 写临时 JS 做 IPC/转译产物，Windows 对该句柄的删除被拒（典型：Defender 实时扫描、索引服务、句柄未释放）。
- 排除过的假设：不是磁盘满、不是权限 ACL 损坏（同目录其他工具写删正常）、不是项目代码（换工程同样复现）。
- 问题归属：环境或依赖（esbuild 与本机 Temp 权限/杀软的组合）。

## 最小修复

`vite.config.js` 三处同设 + 装依赖：

```js
build: {
  outDir: 'dist1',
  minify: 'terser',     // 压缩改走 terser
  target: 'esnext'      // 不做 esbuild 语法降级
},
esbuild: {
  target: 'esnext'      // 关键：这是另一个独立入口，只改 build.target 不够
}
```

```powershell
npm i -D terser
```

**坑**：只改 `build.minify:'terser'` 不够——`esbuild.target` 仍会触发 `[vite:esbuild-transpile]` 插件（即便 target 相同也会走一遍转译并落临时文件），必须两处 target 都设且一致。

## 验证记录

- [x] 构建：三套工程（02/03/04）改后 `npm run build` 全部 `✓ built`（约 12-26s，含 terser 压缩）
- [x] 启动或手动回归：`npm run dev` 正常，页面无回归
- [ ] 单元、集成或端到端测试：不适用（构建链路问题）

## 可复用规则

Windows 上 vite build 报 esbuild 临时文件 `Access is denied` / `EPERM` 时，直接改 `vite.config.js` 三处（`build.minify:'terser'`、`build.target:'esnext'`、`esbuild.target:'esnext'`）并 `npm i -D terser`，不要反复重试构建、也不要折腾 Temp 权限（适用条件：vite 4.x + Windows + 报错带 `[vite:esbuild-transpile]` 前缀；不适用：报错来自 rollup 自身或磁盘满）。

## 适用范围与不适用范围

- 适用：vite 4.x，Windows 本机构建，报错含 `esbuild-transpile` / `esbuild-<hash> ... Access is denied`。
- 不适用：CI/Linux（无此环境组合）；esbuild 二进制损坏（那要重装依赖）。

## 剩余风险

terser 压缩比 esbuild 稍慢（本机 12s vs 9s 量级）且不消除 chunk >500kB 告警；若项目需要 esbuild 的低 target 降级（兼容旧浏览器），本方案用 `esnext` 等于放弃降级，需确认目标浏览器支持范围。

## 关联

- 相关记录：[[01-前端/08-构建与工程化/踩坑-Node17以上跑vue-cli4报ERR_OSSL_EVP_UNSUPPORTED-用fnm双版本并在项目内固化16|Node17+ 跑 vue-cli4 报 ERR_OSSL_EVP_UNSUPPORTED]]（同项目的另一类构建报错）
- 相关分类：[[01-前端/04-框架与组件/踩坑-Vue2迁Vue3隐藏雷清单-slot语法与消失的实例API|Vue2→Vue3 隐藏雷清单]]（同一次迁移）
- 相关代码、命令或文档：`G:\AIrenwu\01_任务归档\2026-12-12_双碳Vue3系统菜单复刻\01_报告\2026-12-12_双碳Vue3系统菜单复刻.md`；`G:\工程师教学方案\01-总览\04-踩坑清单.md` 坑 29
