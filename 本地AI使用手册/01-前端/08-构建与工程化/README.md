# 构建与工程化

适合记录包管理器、依赖、脚本、环境变量、打包、代码规范和开发工具链问题。

## 记录

- [[踩坑-HBuilderX-Vue3项目根目录缺index.html致停止运行]]（verified，2026-11-02）— Vue 3 的 HBuilderX 工程根目录必须有 `index.html` 且入口指向 `/main.js`；清理构建产物时不要误删，Vue 2 无此文件属正常。
- [[踩坑-模块URL失败被负缓存且importmap不支持fallback数组-CDN单文件]]（verified，2026-11-15）— Chromium 里 `"three": ["A","B"]` **整条规则失效**（报 Failed to resolve specifier），改字符串立刻好；同一 URL 失败一次就被**负缓存**，同 specifier 重试必然再失败 → 兜底只能换 URL；但 addon 内部 `import 'three'` 走 importmap，**核心换源会得到两份 three 实例**；同步 XHR 探测镜像在本机因 DNS 超时把首屏拖慢十几秒，属反效果

- [[踩坑-npm-install不跑electron-postinstall且改主进程须重启-Electron]]（verified，2026-11-15）— `npm install` 退出码 0 也可能**根本没下 electron 二进制**（唯一判据是 `dist/electron.exe` + `path.txt` 在不在）；补法 `ELECTRON_MIRROR=https://npmmirror.com/mirrors/electron/ node node_modules/electron/install.js`，并且要把它写成启动脚本里的 `if not exist` 自愈判断，**不要**只写进文档——写进文档的那次一定被跳过。主进程/preload 改动 Vite HMR 接不住，验收前先确认进程是新起的。

- [[踩坑-Node17以上跑vue-cli4报ERR_OSSL_EVP_UNSUPPORTED-用fnm双版本并在项目内固化16]]（verified，2026-11-27）— `ERR_OSSL_EVP_UNSUPPORTED` 是 Node 17+ 的 OpenSSL 3 不再默认加载 MD4、而 webpack 4 / vue-cli 4 仍调 md4，不是项目代码问题；判据一行 `node -e "require('crypto').createHash('md4')"`。修法＝fnm 双版本共存 + 项目内 `.node-version` + `.vscode/settings.json` 的 `terminal.integrated.env.windows` 前置 16 的 PATH；**单纯写 `.node-version` 不够**，因为 VSCode 集成终端是以项目目录为 cwd 直接启动、不执行 `cd`，fnm 的 use-on-cd 不触发，必须让 profile 额外调 `Set-FnmOnLoad`。机器级默认版本仍留 26（本机 DSH 插件要求 engines≥20 且带原生模块）。

- [[踩坑-PATH设Node16无效须绝对值直跑vue-cli-service且老项目加legacy-peer-deps]]（verified，2026-12-12）— 前一条讲「为什么」，本条讲「怎么稳」：**`export PATH=<node16>:$PATH` 常无效**，`npm run build:prod` 仍走默认 Node26（看报错里的 `Node.js vXX` 行确认），改用 Node16 的 `node.exe` 绝对路径直跑 `node_modules/@vue/cli-service/bin/vue-cli-service.js build` 即稳；老 vue-cli4 项目 `npm install` 报 ERESOLVE 时加 `--legacy-peer-deps`，`@vue/` 目录为空是「被高版本 node 装成残缺」的典型，须删 node_modules 重装。

- [[经验-Vite必须设strictPort防止端口被占时自动跳端口]]（verified，2026-12-12）— 多前端并行时 `strictPort: true`，被占直接失败，不再出现「8081 打开却是大屏」这类错位

- [[踩坑-vite构建报esbuild临时文件Access-is-denied-改terser加双esnext|vite build 报 esbuild 临时文件 Access is denied：改 terser + 双 target esnext]]（verified，2026-12-12）— Windows 本机 esbuild transform 服务在 Temp 写删临时文件被拒致构建中断；`build.minify:'terser'` + `build.target:'esnext'` + `esbuild.target:'esnext'` 三处同设 + `npm i -D terser`，只改 minify 不够。

- [[踩坑-Vite下jsencrypt子路径导入报Missing-specifier-新版包有exports字段须从主入口导入|Vite 下 jsencrypt 子路径导入报 Missing specifier：新版包有 exports 字段，须从主入口导入]]（verified，2026-12-15）— 从 webpack 工程照抄的 `import JSEncrypt from 'jsencrypt/bin/jsencrypt.min'` 在装了 3.5.4（带 `exports` 字段）的 Vite 工程里构建失败，报 `Missing "./bin/jsencrypt.min" specifier`；旧版 3.0.0-rc.1 没有 `exports` 所以原写法可用。改成 `import JSEncrypt from 'jsencrypt'` 即可，功能不变。

