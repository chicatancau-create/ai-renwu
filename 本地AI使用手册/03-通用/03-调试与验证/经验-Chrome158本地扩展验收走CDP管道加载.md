# 经验-Chrome158本地扩展验收走CDP管道加载

> 类型：经验；关联目录：`经验-跨云...` | 记录日期：2026-12-04 | 状态：verified（Chrome 158 单项目验收，未测 Chromium/Edge 全部版本）
> 一句话：**新版正式版 Chrome 可能忽略 `--load-extension`；独立配置 + `--remote-debugging-pipe` + 官方 `Extensions.loadUnpacked` 可在不接管用户浏览器的情况下做真实扩展验收。**

## 适用场景
本地 Chrome / Chromium Manifest V3 扩展的自动化加载、内容脚本、弹窗、设置和截图验收。

## 问题 / 目标
Chrome 158 的隔离无头与可见测试中，`--load-extension=<目录>` 和兼容启动参数均未让目标扩展出现在 `Target.getTargets`，测试页面没有内容脚本状态。直接反复等待只能得到假超时。

## 有效方案

1. 使用全新的 `--user-data-dir`，不加日常配置，不关闭用户正在运行的 Chrome。
2. 启动 `--remote-debugging-pipe`，Node `spawn` 的 stdio 增加 fd3/fd4；向 fd3 写 NUL 分隔 JSON，从 fd4 读响应。
3. 发送 `--enable-unsafe-extension-debugging` 后调用：

   ```text
   Extensions.loadUnpacked { "path": "<扩展绝对路径>", "enableInIncognito": false }
   ```

4. 保存返回的扩展 ID；查找 Service Worker 时必须匹配 `chrome-extension://<本次ID>/`，不能取第一个扩展 Worker（隔离配置也可能有注册表带入的其他扩展）。
5. 内容脚本在隔离世界，页面主环境 `Runtime.evaluate` 读不到它的 `MidnightPalette` 一类全局变量；断言应读取 DOM、最终计算样式，或附加到扩展自己的执行上下文。

可运行实现：[`02_项目代码/midnight-palette/tests/browser.test.js`](../../../02_项目代码/midnight-palette/tests/browser.test.js)。

## 验证记录

- **环境**：Google Chrome 158.0.8127.91，Windows，Node.js 22；独立临时 profile。
- **失败形态**：仅使用 `--load-extension` 时目标列表没有本次扩展，页面 `data-midnight-palette` 不存在；无头与可见窗口均复现。
- **修复后**：`Extensions.loadUnpacked` 返回本次 ID，内容脚本和 Service Worker 均可附加。
- **回归**：15 项单元测试 + 10 项端到端验收全绿；覆盖亮色转换、布局不变、动态节点、设置恢复、原生深色、弹窗、控制台和剑桥词典真实页面。
- **证据**：`01_任务归档/2026-12-04_Chrome深夜配色插件/02_证据日志/browser-results.json`。
- **交付报告**：`01_任务归档/2026-12-04_Chrome深夜配色插件/01_报告/2026-12-04_Chrome深夜配色插件.md`。

## 不适用 / 风险

- `Extensions.loadUnpacked` 是供本地开发验收使用的接口，需要显式调试权限；不要用于向用户浏览器静默安装扩展。
- 只验证了本机 Chrome 158；其他 Chrome/Chromium 版本仍应先用 `Browser.getVersion` 和目标列表确认实际加载结果。
- 测试运行目录必须由调用方提供，结束后只删除本次唯一 `run-*` 目录；不得递归清理共享浏览器缓存。
- 页面控制台无错误不代表扩展一定能加载；必须同时确认扩展目标存在和页面行为发生。
- 真机测试若包含第三方网站，外部控制台消息应与受控测试错误分开记录，不能把广告或网站自身错误冒充扩展错误。

## 官方依据

- Chrome for Testing 说明 `--load-extension` 被正式版忽略，并记录 `Extensions.loadUnpacked` 需要 pipe 与 `--enable-unsafe-extension-debugging`：<https://goo.gle/chrome-for-testing>。
- CDP `Extensions.loadUnpacked` 协议说明：<https://chromedevtools.github.io/devtools-protocol/tot/Extensions/>。
- 内容脚本隔离世界与页面主环境的区别：<https://developer.chrome.com/docs/extensions/content_scripts>。
