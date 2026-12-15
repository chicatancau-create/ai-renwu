---
title: "Vite 下 import jsencrypt/bin/jsencrypt.min 报 Missing specifier：包新版有 exports 字段，改从主入口导入"
date: 2026-12-15
domain: frontend
category: "构建与工程化"
status: verified
severity: medium
stack: [Vite, Rollup, jsencrypt, js-cookie, Vue3, vue-cli]
tags: [jsencrypt, exports, Missing specifier, Vite, Rollup, 登录记住密码]
---

# 问题：Vite 构建报 `Missing "./bin/jsencrypt.min" specifier in "jsencrypt" package`

> `verified`：三套 Vue3 工程复现报错 → 改导入路径 → 三套 `npm run build` 通过。

## 一句话结论

从 webpack 工程照抄来的 `import JSEncrypt from 'jsencrypt/bin/jsencrypt.min'`，在装了 **3.x 正式版（带 `exports` 字段）** 的 Vite 工程里会构建失败；改成从主入口导入 `import JSEncrypt from 'jsencrypt'` 即可，功能不变。

## 触发条件与影响

- 项目或功能：把官方 vue-cli（webpack）工程的 `src\utils\jsencrypt.js` 复制到 Vite 工程，用于登录页「记住密码」的密码加密。
- 环境与版本：Vite 4 + Rollup；`jsencrypt` 3.5.4（`npm install jsencrypt@^3.3.2` 实际装到的版本）；Node 16.20.2。
- 触发条件：源码里出现 `jsencrypt/bin/jsencrypt.min` 或 `jsencrypt/bin/jsencrypt.min.js` 这类子路径导入，且安装的 `jsencrypt` 版本在 `package.json` 里带 `"exports"` 字段。
- 影响范围：整个前端 `npm run build` 失败，报 `[vite]: Rollup failed to resolve import`。

## 复现步骤

1. 前置条件：Vite 工程已执行 `npm install jsencrypt`，`node_modules\jsencrypt\package.json` 含 `"exports"`。
2. 操作或命令：在源码中写 `import JSEncrypt from 'jsencrypt/bin/jsencrypt.min'`，执行 `npm run build`。
3. 预期结果：构建通过。
4. 实际结果：
   ```
   Error: [vite]: Rollup failed to resolve import "jsencrypt/bin/jsencrypt.min" from ".../src/utils/jsencrypt.js".
   ```
   加上 `.js` 后缀后报错变为：
   ```
   [commonjs--resolver] Missing "./bin/jsencrypt.min.js" specifier in "jsencrypt" package
   ```

## 证据

- 同一台机器两个工程的 `node_modules\jsencrypt\package.json` 对照：

  | 工程 | 构建工具 | jsencrypt 版本 | 是否含 `exports` | 子路径导入结果 |
  |---|---|---|---|---|
  | 官方 Vue2 完成版 | vue-cli（webpack） | 3.0.0-rc.1 | 否 | 可用 |
  | Vue3 重置版 | Vite | 3.5.4 | 是 | 构建失败 |

- 3.5.4 的 `exports` 只有两项：`.`（指向 `./lib/index.js`、`./bin/jsencrypt.min.js` 等）和 `./package.json`，没有 `./bin/*`。
- 磁盘上 `node_modules\jsencrypt\bin\jsencrypt.min.js` 文件确实存在，所以不是文件缺失。

## 根因分析

- 已确认的根因：新版 `jsencrypt` 的 `package.json` 声明了 `exports`，按 Node 规范，带 `exports` 的包只允许导入该字段列出的路径，`./bin/jsencrypt.min` 不在其中。旧版 3.0.0-rc.1 没有 `exports`，任意子路径都能导入，所以原写法在 webpack 工程里一直可用。
- 排除过的假设：
  - 不是没装依赖——安装后文件存在。
  - 不是少了 `.js` 后缀——加后缀后报错从「解析失败」变成「缺少 specifier」，说明是 `exports` 限制。
- 问题归属：环境或依赖（依赖版本升级导致）。

## 最小修复

把导入改为包的主入口：

```js
import JSEncrypt from 'jsencrypt'
```

`encrypt`、`decrypt` 两个函数的写法不用改。只改导入语句，不涉及接口、数据或配置。

## 验证记录

- [ ] 格式化或静态检查：未执行。
- [ ] 类型检查或编译：未单独执行。
- [ ] 单元、集成或端到端测试：未执行；登录后「记住密码」写入 Cookie 的浏览器操作也未执行。
- [x] 构建：三套 Vue3 管理端 `npm run build` 均输出 `built`（24.74s / 21.10s / 20.67s）。改之前三套均失败。
- [ ] 启动或手动回归：登录页可在浏览器打开并显示；「记住密码」勾选后登录未操作。

## 可复用规则

- Vite（或任何使用 Node `exports` 解析规则的打包器）工程里，依赖导入报 `Missing "./xxx" specifier in "yyy" package` 时，先打开 `node_modules\yyy\package.json` 看 `exports` 字段，改用其中列出的入口。前提是该字段存在；没有 `exports` 的包不受此限制。
- 把 webpack 工程的源码迁到 Vite 时，凡是导入 `包名/子路径` 的语句都要检查一遍，尤其是 `xxx.min.js` 这类压缩文件路径。
- 报错文字的区别：`Rollup failed to resolve import` 多半是路径写错或文件不存在；`Missing "./..." specifier` 则是包的 `exports` 没放行该路径。

## 适用范围与不适用范围

- 适用：安装了带 `exports` 字段的 `jsencrypt`（本例为 3.5.4）且使用 Vite/Rollup 的工程。
- 不适用：仍安装 3.0.0-rc.1 这类无 `exports` 旧版的工程；webpack 4 对 `exports` 的支持情况本轮未验证，官方 Vue2 工程里原写法可用，但原因可能是版本旧而不是 webpack 不检查。

## 剩余风险

- 本轮只验证到「构建通过」，加密后的密码能否在登录时正确解密回填没有操作验证。
- 只在一台机器的两个版本上对照过，其它版本的行为未测。

## 关联

- 相关记录：[[02-后端/10-部署与运维/踩坑-代码生成器勾选丢失是模板缺edit与required判断且IDE与jar双份生成器|代码生成器勾选丢失是模板缺 edit 与 required 判断]]
- 相关分类：[[01-前端/08-构建与工程化/README|构建与工程化]]
- 相关代码：`G:\工程师教学方案\06-练习工程\00-四套工程\02-Vue3重置-完成版\双碳管理系统\carbon-ui\src\utils\jsencrypt.js`（03、04 两套为同一文件）
- 任务报告：`G:\AIrenwu\01_任务归档\2026-12-13_双碳第5套7题生成器冲刺交付\01_报告\2026-12-13_双碳第5套7题生成器冲刺交付.md`
