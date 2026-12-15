# 经验-CodexUsageMonitor安装与跟随启动机制

> 类型:经验
> 日期:2026-12-15
> 来源任务:`01_任务归档/2026-12-15_Codex用量监视器安装/`
> 适用:给本机 Codex 桌面版装用量监视面板、选主题、理解其「跟随启动 + 零常驻」机制

## 是什么

`Codex Usage Monitor`(github.com/fitocl-W/Codex-Usage-Monitor,当前 v1.3):给 Codex 桌面客户端加统计面板,显示上下文占用 % 与 Token 用量,数据来自本地 Codex 会话日志。10 套配色 × 4 布局。**仅 Windows、仅 Codex 桌面版**(不支持 ChatGPT 客户端/网页版)。

## 依赖

Node 22+、PowerShell 7(pwsh)、官方 Codex 客户端(Store 版或普通版均可)。本机已具备 Node v26 + pwsh 7.7。

## 安装

```powershell
# 克隆(本机到 GitHub 直连常被重置,走本机代理)
git -c http.sslBackend=openssl -c http.proxy=http://127.0.0.1:<代理端口> -c http.sslVerify=false clone --depth 1 https://github.com/fitocl-W/Codex-Usage-Monitor.git
# 安装到 D 盘(非交互);默认装 %LOCALAPPDATA%\Programs\CodexUsageMonitor
pwsh -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -InstallRoot 'D:\Tools\CodexUsageMonitor' -NonInteractive
```

- 装到 `<InstallRoot>\<版本号>\`,文件清单由 `config\package-files.json` 决定。
- 主脚本不改 Codex 文件、不动 app.asar;桌面建快捷方式 `Codex Usage Monitor.lnk`。
- 无卸载逻辑。

## 主题(橄榄荧光 = olive)

配置文件 `%LOCALAPPDATA%\CodexUsageMonitor\ui-settings.json`,预写可免首次手点:

```json
{"schemaVersion":2,"layout":"default","theme":"olive"}
```

- 主题(数组顺序即界面顺序):white 简洁白色 / glass 暖橙磨砂 / **olive 橄榄荧光** / sketch 纸上粉彩 / trail 山野晨光 / graphite 石墨仪表 / mist 雾绿透光 / chalk 白岩留白 / botanic 青叶生长 / smoke 暮色琥珀。
- 布局:default / terminal / blueprint / editorial。
- 界面入口:点模型名左侧圆环开面板 → 右下角实心圆开外观菜单,点击即存、同步多窗口。

## 跟随启动 + 轻量化(插件原生,无需另做)

- **零常驻**:无计划任务、无注册表 Run 项、无开机自启。
- **跟随启动**:仅双击监视器图标才拉起 Codex(带 CDP 调试端口)+ 一个 node 注入器(`injector.mjs --watch`)。`launch-codex-monitor.ps1` 的启动决策:已有 CDP 则复用;Codex 原生运行(无 CDP)则弹提示要求先正常退出;未运行则拉起。
- **随 Codex 退出**:node 注入器靠 CDP 连 Codex 渲染进程,Codex 关即断线退出。
- **单实例**:命名互斥体 `Local\CodexUsageMonitor`;状态文件 `%LOCALAPPDATA%\CodexUsageMonitor\state.json` 记录 injectorPid/port/startupPhase。
- 端口默认 9335,冲突时 `-Port` 换或启动器自动选后续可用端口。

## 使用铁律

**必须从监视器图标(或等效 vbs 调用)启动 Codex,面板才会在**;用普通方式开 Codex 没有 CDP 调试端口,注不进去。首次启动前须彻底退出 Codex(含托盘)。

图标被移走后绕过 .lnk 直调:

```powershell
Start-Process wscript.exe -ArgumentList '"D:\Tools\CodexUsageMonitor\1.3\scripts\launch-codex-monitor-hidden.vbs"','"C:\Program Files\PowerShell\7\pwsh.exe"','9335'
```

## 风险

- Store 版 Codex 自动更新后可能需重装并重验注入兼容性。
- 面板数据为 0 属正常(等 Codex 写新日志自动刷新)。
- 若本机另有 Codex 界面补丁(如 Fast 闪电 asar 补丁的 D 盘修改版),与本插件叠加可能互顶,须分开验证。
