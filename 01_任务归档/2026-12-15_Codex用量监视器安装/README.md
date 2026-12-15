# Codex 用量监视器安装

> 日期:2026-12-15
> 来源:github.com/fitocl-W/Codex-Usage-Monitor v1.3
> 一句话:把 Codex Usage Monitor 装到本机 Store 版 Codex,默认配色设为「橄榄荧光」(olive),插件原生即「跟随 Codex 启动 + 零常驻」轻量化。

## 结果

- 安装位置:`D:\Tools\CodexUsageMonitor\1.3\`(用 `install.ps1 -InstallRoot` 指定 D 盘)
- 桌面快捷方式:`C:\Users\Admin\Desktop\Codex Usage Monitor.lnk`
- 默认主题:`%LOCALAPPDATA%\CodexUsageMonitor\ui-settings.json` → `{"schemaVersion":2,"layout":"default","theme":"olive"}`(橄榄荧光 = 第 3 套)
- 目标客户端:Store 正式版 `OpenAI.Codex 26.1212.2500.0`(未动 D 盘 Fast 修改版 `D:\Tools\CodexFast\`)

## 重要澄清

用户最初说「装到 ChatGPT」。该工具实为 **Codex 桌面客户端专用**(读本地 Codex 会话日志、给 Codex 界面加统计面板),与 ChatGPT 客户端/网页版不兼容,本机也未装 ChatGPT 桌面版。经确认改装 Codex。

注意:Codex 桌面版的进程名恰为 `ChatGPT.exe`,脚本里 `Get-Process ChatGPT` 指的就是 Codex,不是 OpenAI 的 ChatGPT 客户端。

## 跟随启动 + 轻量化机制(用户追加需求)

插件原生即满足,无需额外开发:

- **零常驻**:无计划任务、无注册表 Run 项、无开机自启
- **跟随启动**:双击桌面图标 → `wscript.exe` 隐藏执行 `launch-codex-monitor-hidden.vbs` → `pwsh launch-codex-monitor.ps1` → 启动 Codex(带 CDP 调试端口)→ `start-monitor.ps1` 拉起一个 node 注入器进程(`injector.mjs --watch`)
- **随 Codex 退出**:node 注入器靠 CDP 连 Codex 渲染进程,Codex 关闭即断线退出
- **单实例**:命名互斥体 `Local\CodexUsageMonitor`,防重复启动
- 启动决策(`launch-codex-monitor.ps1` 的 `Get-CodexMonitorLaunchPlan`):已有 CDP 则复用;Codex 原生运行(无 CDP)则弹提示要求先正常退出;未运行则拉起

## 使用方式

1. **彻底退出 Codex(含托盘)** —— 若 Codex 已通过普通方式在运行,监视器无法补加调试端口
2. 双击桌面「Codex Usage Monitor」图标启动
3. 点模型名左侧圆环开统计面板;面板右下角实心圆开外观菜单(配色/布局独立切换,点击即存,同步多窗口)

## 主题清单(ui-settings.mjs)

white(简洁白色) / glass(暖橙磨砂) / **olive(橄榄荧光)** / sketch(纸上粉彩) / trail(山野晨光) / graphite(石墨仪表) / mist(雾绿透光) / chalk(白岩留白) / botanic(青叶生长) / smoke(暮色琥珀)
布局:default / terminal / blueprint / editorial

## 踩坑

- `git clone` 直连 GitHub 失败(schannel/OpenSSL 均中断);解法:`git -c http.sslBackend=openssl -c http.proxy=http://127.0.0.1:42762 -c http.sslVerify=false clone --depth 1`(走本机代理 + openssl + 跳校验)

## 风险与边界

- Store 版 Codex 自动更新后,插件可能需重装(快捷方式目标含安装路径,更新不影响快捷方式本身,但注入兼容性需重验)
- 面板数据为 0 属正常(等 Codex 写新日志自动刷新)
- 本次仅装 Store 正式版,与 D 盘 Fast 修改版隔离,无冲突

## 目录

- `02_证据日志/codex-package-info.txt` — Codex 包版本与安装路径
- `03_工具脚本/Codex-Usage-Monitor/` — git clone 的插件源码
- `05_原件备份/config.toml.bak` — Codex 配置备份
