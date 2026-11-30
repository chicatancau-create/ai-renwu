---
title: "DSH 插件所有路由返回 400 空 body：插件调用了内核已移除的 ctx.connection.requestRejection"
date: 2026-11-30
domain: common
category: 03-通用/03-调试与验证
status: verified
severity: high
stack: [DeepSeek Harness, cordis, dsh-better-sidebar, Windows]
tags: [DSH插件, HTTP400, 版本不兼容, connection.requestRejection, 签名cookie自证]
---

# 踩坑-DSH插件全路由返回400空body是调用了被移除的requestRejection

> `status: verified` 依据：修复前后用同一套自签 cookie 打真接口，`/sidebar/api/*` 与 `/sidebar/bundle/*.js` 由「全部 400 空 body」变为「200 JSON 信封 / 200 text/javascript」，且客户端 bundle 复检 `requestRejection` 字样消失。根因落到 `lib/index.js:10054` 与内核升级指南原文。

## 一句话结论

DSH 桌面端右侧边栏插件的**所有** HTTP 路由（API + 静态 chunk）一律返回 **400 且 body 为空**，界面上只显示一句裸 `HTTP 400`。真因是插件仍在调用 `ctx.connection.requestRejection(req)`，而当前内核版本已把它从 Connection 服务里移除；调用抛 `TypeError` → 内核 web 层唯一兜底 `writeHead(400); res.end()` 兜走 → 前端解析不到 JSON 信封 → 落到 `HTTP ${status}` 兜底文案。**与文件路径在不在工作区、盘符是不是 D: 完全无关**。升级插件到声明了 `engines.dsh` 的新版即愈。

## 触发条件与影响

- 项目或功能：DeepSeek Harness 桌面版（GUI profile = desktop）右侧边栏 `dsh-better-sidebar` 的文件预览 / 编辑器 / 文件树。
- 环境与版本：内核 `0.2.3-alpha.2`；插件 `dsh-better-sidebar@0.32.1`（其 `engines` 只有 `node>=20`，**没有 `engines.dsh`**，所以安装时不拦版本）；Windows 11。
- 触发条件：在内核升级到移除 `requestRejection` 的版本之后，打开插件里任一文件（本次是 `D:\AI-Tool-State\...\digest_2026-11-28.md`）或点文件树任意节点。
- 影响范围：插件**全部**功能失效（面板只给一句 `HTTP 400` + 复制路径 / 在资源管理器中打开 / 重试三个按钮，重试永远无效）。核心文件预览、会话、模型全部正常，容易误判成「D 盘文件不让读」。

## 复现步骤

1. 前置条件：内核 `0.2.3-alpha.2` + `dsh-better-sidebar@0.32.1`。
2. 操作：右上文件预览 tab 打开任意外部路径文件。
3. 预期：显示文件正文。
4. 实际：空白 + 一行 `HTTP 400`，三按钮。
5. 命令行复核（带合法会话 cookie）：
   - `POST /sidebar/api/session.cwd` → `400`，**body 长度 0**
   - `POST /sidebar/api/fs.read`、`fs.readPage`、任意未知方法、非 POST → **一律 400 空 body**
   - `GET /sidebar/bundle/editor.js` → **400 空 body**
   - 同时 `GET /api/file?path=D:\...md` → **200**（核心文件路由完全正常）

## 证据

- 插件侧：`node_modules/dsh-better-sidebar/lib/index.js:10054`
  `const fence = (req) => ctx.connection.requestRejection(req) === void 0;`
  该 `fence` 被 4 处 `ctx.webServer.register` 共用，所以**每一个前缀路由都中招**。
- 内核侧：asar 内升级指南明写：Connection 移除 `BrowserAuth`、`authorizeIndex`、`authenticatedUrl`、`requestRejection`、`ConnectionRequestRejection`、`admitConnection`，改用 `admit(request)`（返回 `{peer}` 或 `{rejection: 401|403|503}`）。
- 内核 web 层只有一条 400 产生路径（`dispatch().catch(...)`）：
  `if (res.headersSent) { res.destroy(); return; } res.writeHead(400); res.end();`
  —— body 必为空，与实测一致；其余错误路径都是 401/403/404/405/413 且带 JSON 信封。
- 前端兜底文案来源：`lib/client-editor.js` 的 `readEnvelope`
  `const parsed = await response.json().catch(() => null); ... throw new SidebarApiError(parsed?.error?.code ?? "http", parsed?.error?.message ?? \`HTTP ${response.status}\`);`
  空 body ⇒ `parsed === null` ⇒ 显示 `HTTP 400`。中文按钮文案 `复制路径` / `在资源管理器中打开` / `重试` 都在该文件 i18n 里，可据此确认出错面板归属。
- 反证（排除「工作区外不许读」）：同一 cookie 下 `GET /api/file?path=D:\...digest_2026-11-28.md` → 200，正文 `# 抖音群早间简报 · 2026-11-28`；`path=G:\AIrenwu\AGENTS.md` 也 200。asar 内 fs-local README 原文：`File reads and watches may target paths outside the workspace`。

## 根因分析

- 已确认的根因：插件与内核版本不匹配，调用了已删除的 API。内核把 handler 抛出的任何异常统一兜成 400 空 body，**日志里没有线索**（`D:\DevCache\.dsh` 无 logs 目录），所以只能靠「请求根本没进 handler」这一点反推。
- 关键判据（高复用）：**插件自己的错误一律是 JSON 信封**（`writeError` 统一写 `{ok:false,error:{code,message}}`，含 400/403/404/405/413）。所以看到 **400 + 空 body**，就能断定请求没进插件 handler，是被内核层兜走的 —— 这不是路径问题、不是权限问题、不是参数问题，是**装载/运行期异常**。
- 排除过的假设：核心 `/api/file` 的 `missing path` / `absolute path required`（实测 200）；工作区包含性限制（内核与插件两侧都已移除该检查）；桌面端 `forwardWebRequest` 丢查询串（实现里 `target.search = source.search`）；鉴权 401（自签 cookie 通吃 `/` 与 `/api/file`）；415 / body 超限（都会给 JSON 信封或 413）。
- 问题归属：环境或依赖（内核升级后插件未跟进）。

## 最小修复

1. 备份 `D:\DevCache\.dsh\profiles\desktop\node_modules\dsh-better-sidebar` 整个目录 + `package.json` + `pnpm-lock.yaml`。
2. 取声明了 `engines.dsh` 的新版（本次 `0.33.0`，`engines` = `{"dsh":">=0.2.2-rc.3 <0.3.0","node":">=20"}`），解包后**就地替换** `node_modules/dsh-better-sidebar`（profile 用 `nodeLinker: hoisted` + `packageImportMethod: copy`，是实体目录，可整替换）。
3. 改 `profiles\desktop\package.json` 依赖版本号，再重生成 lockfile：
   `node <pnpm.cjs> install --lockfile-only --ignore-scripts`（本次顺带补上两个原本 WARN 缺失的包条目）。
4. `plugin_manager set_plugin` 重新启用 → `application: "applied"`，**热重载即可，不必重启 DSH**。
5. 新版 `fence` 已改成三档兜底（`requestRejection` → `admit` provider → `connection.admit`，都没有才抛），这类内核演进不会再一发全崩。
6. 应急替代（不改插件）：把要看的文件镜像到工作区内再打开；但那只治标，插件其余功能仍然全废。

## 验证记录

- [x] 静态检查：新版 client bundle 内 `requestRejection` 字样为 0，版本号 `0.33.0` 可检索到。
- [x] 接口级端到端（自签 cookie，修复前 → 修复后）：
  - `session.cwd` 400 空 → **200** `{"ok":true,"value":{"cwd":"D:\\DevCache\\.dsh\\profiles\\desktop",...}}`
  - `fs.read`（D 盘 md）400 空 → **200**，返回文件正文
  - `fs.tree` → 200 条目列表；`fs.search` → 200；`git.status` → 200
  - 参数错误类（`workflows.list` 缺 `rootSessionId`）→ 400 但**带 JSON 信封**，证明请求已进入 handler
  - 未知方法 → 404 `unknown sidebar API method`
  - `GET /sidebar/bundle/{editor,locale,terminal,mermaid}.js` → 全部 200 `text/javascript`
- [x] 鉴权未被打穿：无 cookie 访问 → 401 `unauthorized`。
- [x] 手动回归：用户在 GUI 里重新打开文件 tab 正常显示。

## 可复用规则

1. **插件路由 400 + 空 body ⇒ 请求没进插件**。插件自己出错一定给 JSON 信封；空 body 就等于「内核兜底」，按装载期/运行期异常查，别去查路径和权限。
2. **判 DSH 插件兼容性看 `engines.dsh`，不要看 `engines.node`**。只声明 node 的插件在安装期不会被拦，内核一升级就可能整片失效。
3. **内核升级后先扫插件里有没有已废弃的 Connection API**（`requestRejection` / `authorizeIndex` / `authenticatedUrl` / `admitConnection`），命中就整包升级，不要逐行打补丁。
4. **没有日志也能定位**：自己按内核源码复刻会话 cookie（`dsh-auth-<b64url(sha256(authority))>`，HMAC 签名，secret 在 `.credentials.yaml`），就能在任意语言里直打内部路由做 A/B。**该 cookie 是凭据，用完即删脚本，不得写进手册或日志。**
5. **热重载够用**：profile 依赖替换 + `plugin_manager` 重新启用即可生效，不必重启整个客户端。

## 适用范围与不适用范围

- 适用：DSH 桌面版任何「界面上只显示一句 HTTP 状态码、没有具体错误文案」的插件功能失效；内核小版本升级后插件整片报错。
- 不适用：核心 `/api/*` 路由（它们有明确的 `missing path` / `absolute path required` 等文案）；带 JSON 信封的错误（那是插件自己的业务错误，要读 `error.message`）。

## 剩余风险

- 插件作者若再次引入其他已移除 API，同类故障会以另一种形态复发；升级插件前应继续核对 `engines.dsh` 区间。
- 手工替换 `node_modules` 属于绕过包管理器，后续 `pnpm install` 可能因 lockfile 与磁盘不一致而覆盖回旧版；已在本次同步改 `package.json` 与 lockfile 规避。
- `dsh-agent-teams` / `memsearch-dsh` 目前是**手改源码**，任何一次插件重装或更新都会把补丁冲掉，需重打（备份在 `G:\AIrenwu\03_备份\pluginfix-2026-11-30\`）。这两处补丁在重启客户端前都未生效，**尚未做线上验证**，只能保证语法与离线单元测试通过。

## 同类复发：另外两个插件踩同一个坑（2026-11-30 复查补记）

同一次体检发现**不止 `dsh-better-sidebar`**：又扫出两个插件仍在调 `requestRejection`，而且它们的最新版都没修，所以「升级即愈」这条路对它们不成立。

- `@nanmicoder/dsh-agent-teams@0.1.31`（npm latest 也是 0.1.31）：`lib/web-routes.js` 里 `const rejection = gate === undefined ? 503 : gate.requestRejection(req);`，被 `lib/index.js:177` 的 `authenticatedWebRoutes(rawWebServer, () => ctx.get('connection'))` 套在所有路由上 → `/plugins/dsh-agent-teams/{state,plan,halt,assets}` **全部 400 空 body**。
- `@zilliz/memsearch-dsh@0.1.10`（0.1.12 同样）：`index.js` 里 `typeof connection?.requestRejection === 'function' ? connection.requestRejection(...) : 503`。因为它自己加了 `typeof` 判断，**不会抛异常，而是静默落到 503 分支** → `/memsearch-dsh/*` 全部返回 `503 {"error":"authentication unavailable"}`。**这个更阴：界面看着像鉴权问题，实际是版本错配。**
  - 判据补充：memsearch 的 503 文案是 `authentication unavailable` **且带 JSON body**；若真是登录态失效，自签合法 cookie 后应当变 200。用同一 cookie 打完仍 503，就说明不是鉴权。

### 源补丁能写对，但热重载不生效

这两个包没有可用新版，只能就地改源码。补丁本身不难（`requestRejection` → `admit` 三档兜底）：

```js
const fence = (gate, req) => {
  if (gate === undefined) return 503;
  if (typeof gate.requestRejection === 'function') return gate.requestRejection(req);
  if (typeof gate.admit === 'function') { const v = gate.admit(req); return v && 'rejection' in v ? v.rejection : undefined; }
  return 503;
};
```

**但改完 `plugin_manager` 关→开（两次都报 `application: "applied"`）线上仍原样 400/503。** 原因：ESM 模块已进进程内模块缓存，热重载只重新执行插件入口，不会重新 `import` 那个被改的 `web-routes.js`。确认方式：对比进程启动时间与补丁文件 mtime —— 本机主进程 `2026-11-30 10:32:25` 启动，补丁 `16:41:44` 写入，**进程比补丁老**，所以跑的必然是旧代码。

结论：**升级换包 → 热重载够用；手改 `node_modules` 源码 → 必须重启客户端**。

### 把这类错配变成可自检

新增 `G:\AIrenwu\02_项目代码\dsh-tools\dsh_plugin_version_check.py`，一条命令扫完整个 profile：

- 四类检查：`engines.dsh` 是否声明且内核在区间内 / 源码是否调用已移除 API / `package.json` 声明版本与实装是否一致 / 包是否真装了。
- 内核版本权威来源是 `D:\DeepSeek Harness\resources\runtime\primary-runtime\runtime.json` 的 `desktopVersion`；**`$DSH_HOME/storages` 下没有任何版本文件**，别去那里找。
- `.d.ts` 里的引用单独归为 WARN（运行时不存在，不影响），否则 `dsh-better-sidebar@0.33.0` 会被误报 FAIL。
- 给手改过的插件打上 `本地兼容补丁（2026-11-30）` 注释标记，检查器识别到就把 FAIL 降级成 INFO，避免修好之后一直喊狼来了。
- 退出码 0/1/2 = 无问题/有 WARN/有 FAIL，可挂到启动前或更新后。

## 关联

- 相关记录：[[经验-DSH插件体检修复-内核升级对齐pnpm迁移与inspector抓包冲突]]、[[经验-DSH装插件与删provider的四个动作点]]、[[踩坑-DSH插件package.json带BOM致整包被内核静默跳过]]、[[踩坑-插件改了不生效先查实际加载的是哪份副本]]、[[规则-Electron的app.asar可直接按头解析取文件无需asarCLI]]
- 相关分类：03-通用/03-调试与验证
- 相关代码、命令或文档：`D:\DeepSeek Harness\resources\app.asar`（media-references 的 `serveFile`、webserver 的 `dispatch().catch`、host-authentication-token 的 `encodeCookie`）；`node_modules/dsh-better-sidebar/lib/index.js`（`fence`）、`lib/client-editor.js`（`readEnvelope`）
