# 修复IDEA插件市场并装CCGUI

- 开工日期：2026-12-15
- 标签：IntelliJ IDEA、插件市场、CC GUI、hosts、DNS、JBR、CloudFront
- 验证状态：【部分验证】（插件已加载、市场超时消失有日志与进程证据；IDEA 面板 UI 未截图复核）
- 一句话总结：IDEA 插件市场「无法加载插件详情」的真因是 JBR 单 IP 直连落到网关 DNS 返回的不通 CloudFront IP；hosts 把 `plugins.jetbrains.com` 与 `downloads.marketplace.jetbrains.com` 一起钉到可用 IP 后重启 IDEA，并把 CC GUI 0.6.9 装入插件目录加载成功。

## 目标与结论

- 用户原话：「为什么坏掉了？帮我修好，然后把它安装好」（附 IDEA 插件市场截图：搜索 `gui`，选中 CC GUI (Claude, Codex and More)，点安装弹「无法加载插件 … 的详情。请稍后再试」）。
- 结论：**不是插件不兼容**，是 IDEA 连不上插件市场。`idea.log` 12:07–12:15 大量 `MarketplaceRequests - Cannot load data from https://plugins.jetbrains.com/...` + `java.net.SocketTimeoutException: Connect timed out`。市场接口对 IDEA build `IU-263.7307.200` 正常返回兼容包 `idea-claude-code-gui-0.6.9.zip`。
- 真凶：网关 DNS 对 `downloads.marketplace.jetbrains.com` 解析到不通的 CloudFront IP（netstat 里 idea64 对它长期 `SYN_SENT`）；curl 会自己换 IP 所以看着能通，IDEA（JBR）单地址直连卡死。
- 结果：hosts 钉 `3.160.150.57` 后重启 IDEA，市场请求不再超时；CC GUI 0.6.9 已解压进 IDEA 插件目录并被加载。

## 核心方案与决策

1. **诊断（只读）**
   - 运行中的 IDE：IntelliJ IDEA 2026.3（`D:\JAVA\IntelliJ IDEA 2026.3`，build `IU-263.7307.200`），配置目录 `%APPDATA%\JetBrains\IntelliJIdea2026.3`。
   - `options\proxy.settings.xml` 只有 `USE_PROXY_PAC=true`，启动日志 `IdeProxySelector - unable to autodetect proxy settings; using NO_PROXY` → 实际直连。
   - `nslookup downloads.marketplace.jetbrains.com` → CNAME `d3kdv2x2np28ys.cloudfront.net` → 一个不通的 CloudFront IP；`plugins.jetbrains.com` 的 A 记录随查询在 `3.173.197.x` / `13.35.190.x` / `3.160.150.x` 间轮换。
   - 用 IDEA 自带 JBR 跑最小 `HttpURLConnection` 请求 `plugins.jetbrains.com` 能拿到响应（`code=400` 即已连通，约 0.5–1.3 s），排除「IDEA 整体没网」。
   - 插件目录 `%APPDATA%\JetBrains\IntelliJIdea2026.3\plugins\` 下当时没有 `idea-claude-code-gui`（11-28 曾装 0.6.7，现已被移除），需要重装。
   - 插件依赖的 node 配置仍有效：`options\other.xml` 的 `claude.code.node.path` 与 `options\nodejs.xml` 均指向 `D:\nodejs-current\node.exe`（文件存在）。
2. **修网络：hosts 钉 IP（最小可回滚）**
   - 备份 `C:\Windows\System32\drivers\etc\hosts` → `03_备份\hosts_20261215_before_jetbrains.bak`。
   - 当前 shell 非管理员，用 `Start-Process pwsh -Verb RunAs` 提权（弹 UAC）追加两行（ASCII 编码）：
     ```
     3.160.150.57 plugins.jetbrains.com
     3.160.150.57 downloads.marketplace.jetbrains.com
     ```
   - 两个域名必须都钉：只钉 `plugins.jetbrains.com` 能看详情，但安装包下载会 301 到 `downloads.marketplace.jetbrains.com` 再卡死。
3. **安装插件**
   - 用 curl（清掉代理环境变量）下载 `pluginManager?action=download&id=com.github.idea-claude-code-gui&build=IU-263.7307.200`（301 → `idea-claude-code-gui-0.6.9.zip`，29,248,427 字节，`unzip -tq` 无错）。
   - 解压到 `%APPDATA%\JetBrains\IntelliJIdea2026.3\plugins\idea-claude-code-gui\`（含 `lib\idea-claude-code-gui-0.6.9.jar`、`ai-bridge.zip`）。
   - 结束原 IDEA 进程（优雅关闭被模态弹窗挡住，等待 ~50 s 未退，改 `taskkill /F`）后重启。
   - 第一次重启继承了我们 shell 的代理环境变量，IDEA 走了本机代理端口（可用但端口随会话漂移）；为验证 hosts 直连方案，清掉 `HTTPS_PROXY/HTTP_PROXY/ALL_PROXY` 等环境变量后再重启一次。

## 验证记录

- [通过] `hosts` 两行已写入，`ping` 显示解析到 `3.160.150.57`；JBR 直连测试 `code=400 in 2243ms`。
- [通过] 下载 zip：`curl -sL` 直连成功，29,248,427 字节，`unzip -tq` → `No errors detected`。
- [通过] 重启后 `idea.log`：`Loaded custom plugins: Docker …, Kubernetes …, CC GUI (Claude, Codex and More) (com.github.idea-claude-code-gui, 0.6.9)`；`BridgePreloader - Bridge preload completed for project: carbon`。
- [通过] 重启后 `idea.log` 无 `MarketplaceRequests - Cannot load data`；`netstat` 显示 idea64 直连 `3.160.150.57:443` ESTABLISHED。
- [通过] 插件目录存在 `idea-claude-code-gui\lib\idea-claude-code-gui-0.6.9.jar`。
- [未验证] IDEA 右侧 CC GUI 面板 UI 未打开截图（重启后窗口处于非前台/最小化状态，按「不抢前台」只做了日志与进程核对）；node 路径配置未改，仍指向 `D:\nodejs-current\node.exe`。
- [基线失败] 重启后日志仍有 2 条非市场超时：`IdeVersionedDataUpdater`（Gradle 兼容数据）与 `DatabaseArtifactManager`（数据库驱动）——与插件市场无关，未处理。

## 踩坑记录

- **问题**：插件市场能列出搜索结果，但点开插件一直转圈、点安装报「无法加载插件详情」。
  - 根因：IDEA 直连单 IP，网关 DNS 把下载域名解析到不通的 CloudFront IP（`SYN_SENT` 卡死）；curl 多 IP 重试所以误判「网络没问题」。
  - 解法：hosts 同时钉 `plugins.jetbrains.com` 与 `downloads.marketplace.jetbrains.com` → `3.160.150.57`，重启 IDEA。
  - 边界：CDN 换 IP 后可能再坏，删 hosts 两行或更新 IP 即可；或改系统 DNS。
- **问题**：`Add-Content -Encoding ASCII` 写入中文注释变 `????`。
  - 解法：hosts 注释用英文，重写该行。
- **问题**：curl 走环境里的本机代理（`HTTPS_PROXY`）下载插件包时，`downloads.marketplace.jetbrains.com` 返回 `502 Bad Gateway`。
  - 解法：`env -u HTTPS_PROXY -u HTTP_PROXY -u ALL_PROXY …` 清环境变量后直连下载。
- **问题**：`taskkill` 优雅关闭 IDEA 不退出（模态弹窗挡住）。
  - 解法：确认后 `taskkill /F`，重启后日志显示插件正常加载、VFS 无严重错误。
- **问题**：从带代理环境变量的 shell 启动 IDEA 时，IDEA 会走 `HTTPS_PROXY` 指向的本机代理端口（端口随会话漂移，不能当持久方案）。
  - 解法：清掉代理环境变量再启动，验证 hosts 直连路径。

## 可复用内容

- 判据：`idea.log` 里 `MarketplaceRequests - Cannot load data … Connect timed out` + netstat 里 idea64 `SYN_SENT` 目标 IP = 市场网络问题，不是插件版本问题。
- hosts 钉 IP 模板（英文注释）：
  ```
  3.160.150.57 plugins.jetbrains.com  # IDEA plugin marketplace CDN pin 2026-12-15
  3.160.150.57 downloads.marketplace.jetbrains.com  # IDEA plugin download CDN pin 2026-12-15
  ```
- 手动装插件兜底：`curl -sL`（清代理环境变量）下载 `pluginManager?action=download&id=com.github.idea-claude-code-gui&build=IU-263.7307.200` → `unzip` 到 `%APPDATA%\JetBrains\IntelliJIdea2026.3\plugins\` → 重启 IDEA。

## 交付物与关联路径

- 主报告：`01_任务归档\2026-12-15_修复IDEA插件市场并装CCGUI\01_报告\2026-12-15_修复IDEA插件市场并装CCGUI.md`
- 系统改动：`C:\Windows\System32\drivers\etc\hosts`（追加两行）
- 回滚备份：`03_备份\hosts_20261215_before_jetbrains.bak`（已登记进 `03_备份\README.md`）
- 插件安装位置：`%APPDATA%\JetBrains\IntelliJIdea2026.3\plugins\idea-claude-code-gui\`（CC GUI 0.6.9）
- 手册记录：`本地AI使用手册\03-通用\03-调试与验证\踩坑-IDEA插件市场详情加载失败是下载CDN域名解析到不通IP-hosts钉IP修复.md`（原任务已回写，并已补该目录 `README.md` 索引）

## 风险与下一步

- hosts 钉的是 CDN 的单个 IP；CloudFront 换 IP 或该 IP 不可达时市场会再超时，需更新或删除这两行。
- 当前 IDEA 由清掉代理环境变量的 shell 启动（与最初由 DeskBox 启动的直连方式一致）；若以后从带代理环境变量的终端启动 IDEA，会走本机会话代理端口。
- 未打开 CC GUI 面板做 UI 复核；如面板仍报 node 路径问题，按手册 `踩坑-IDEA里CC-GUI插件保存的Node路径失效-IDE与插件各存一份须同改` 处理。
- 是否建议回写手册：已在原任务中回写（无需后续再写）。
