---
title: "magpie 账号显示「暂停使用·502 失败·X 恢复」：长退避窗口只能点「立即重试」清，改文件无效"
date: 2026-12-16
domain: common
category: 调试与验证
status: verified
severity: medium
stack: [magpie, Go, Wails, WebView2, 华为云CodeArts]
tags: [magpie, 暂停使用, 502, 退避窗口, 立即重试, CodeArts, APIG.0602, Wails隐藏窗口]
---

# 问题：magpie 账号卡片显示「暂停使用·502 失败·12月24日 07:46 恢复」，签到报 APIG.0602 security token has expired

## 一句话结论

这是 magpie 的**账号级长退避窗口**，不是账号失效：开机后第一轮签到抢在 DNS 就绪前跑，各域名 `ENOTFOUND` 被记成 502 失败，连续 3 次触发 `rest.until` 一路退到 8 天后。暂停状态存在**进程内存**里、不落任何配置文件，所以改配置/重启都不该做，正解是点账号卡片上的「**立即重试**」。

## 触发条件与影响

- 项目或功能：magpie（`D:\magpie\magpie.exe`）「供应商 → CodeArts」账号卡片的签到与路由参与
- 环境与版本：Windows 11，magpie 桌面端（Wails + WebView2）；`%USERPROFILE%\.config\magpie\` 存配置
- 触发条件：①夜里 Bun 插件宿主未启动，token 续期连续失败（退避 1m→2m→4m→8m）；②开机后首轮签到早于网络/DNS 就绪，域名全部 `getaddrinfo ENOTFOUND`；③连续失败累计到阈值触发长退避
- 影响范围：**只影响该账号参与签到与路由**，不影响其他账号、不影响网关本身；界面显示「暂停使用·502 失败·X 恢复」，toast 可能残留旧 token 的 `APIG.0602`

## 复现步骤

1. 前置条件：magpie 账号被 502 失败累计到阈值（本次 `failures:3`）
2. 观察点（全部只读）：
   - `%USERPROFILE%\.config\magpie\routing\YYYY-MM-DD.jsonl` 搜 `codearts`，可见
     `"rest": {"why":"other","status":502,"until":"2026-12-24T07:46:55","by":"window","failures":3,...}`
   - `%USERPROFILE%\.config\magpie\plugin-checkin.json` 中该账号 `outcome:"failed"`、`msg:"活动列表读取失败：HTTP 400: APIG.0602 Bad request: the security token has expired"`
   - `%USERPROFILE%\.config\magpie\plugin-auth.json` 中该账号 `access` 内的 `expires_at` 仍在未来 → token 其实有效
3. 预期结果：点「立即重试」后清退避、正常签到
4. 实际结果：见证据

## 证据

- 日志 `%LOCALAPPDATA%\magpie\logs\app.log`：
  - `2026/12/15 23:15` 起 `codearts: couldn't renew an idle sign-in ahead of its expiry: no Bun to run the plugins on`，退避 1m0s→2m0s→4m0s→8m0s
  - `2026/12/16 07:46` 开机首轮：`auth.refresh (codearts): CodeArts token request failed: 502`、`活动列表读取失败：HTTP 502: No system proxy route succeeded (direct: getaddrinfo ENOTFOUND snap-access.cn-north-4.myhuaweicloud.com)`（同时 autoglm / api.trae.cn / xiaohuanxiong 全部 ENOTFOUND）
  - `2026/12/16 07:49` `APIG.0602 ... security token has expired`（用旧 token 的残留报错）
- 网络与 token 事后实测：`snap-access.cn-north-4.myhuaweicloud.com` DNS 正常、HTTPS 返回 404/401（网关活着）；`plugin-auth.json` 的 `access.expires_at` 为当日 09:50（北京时间），即 token 已刷新成功
- 点「立即重试」后：`plugin-checkin.json` 两账号 `outcome:"claimed"`、`credit:50`、`msg:"+50 积分"`；界面「暂停使用」横条消失，其中一账号转为「1/3 运行中」

## 根因分析

- 已确认的根因：magpie 对「连续失败」的账号启用**指数退避长窗口**（`rest.by:"window"`），窗口内不参与签到/路由；窗口状态仅存在于运行内存与 routing 日志快照，不写进可编辑的配置文件
- 已排除：账号失效（token `expires_at` 在未来、刷新成功）；网络仍断（华为云 DNS/HTTPS 实测通）；签到文件格式错误（与 `plugin-checkin.json` 双重转义那条是不同问题）
- 问题归属：环境/时序问题（开机网络未就绪）叠加 magpie 的退避设计，非代码缺陷

## 最小修复

在 magpie「供应商 → CodeArts」弹窗里，对每个显示「暂停使用」的账号点「**立即重试**」一次即可清窗口，随后自动补签到。

- **不要**为清暂停去改 `plugin-auth.json` / `providers.json` / 重启 magpie 进程——自己走 magpie 网关的 Agent 退出 magpie 会自断线
- 点之前先确认两件事：网络已恢复（`nslookup` 目标域名能解析）、token 未过期（`plugin-auth.json` 的 `access.expires_at` 在未来）；否则重试会再记一次失败

## 验证记录

- [x] 只读定位：routing jsonl 的 `rest.until`/`failures` 与 checkin 的 failed 记录对得上
- [x] 网络复测：华为云域名 DNS 解析正常、HTTPS 可达
- [x] token 复测：`plugin-auth.json` 的 `access.expires_at` 为当日 09:50，未过期
- [x] 端到端：点「立即重试」后 `plugin-checkin.json` 两账号 `claimed +50`，界面横条消失

## 可复用规则

### 规则 1：判「暂停使用」先读 routing 日志，别先怀疑账号

`%USERPROFILE%\.config\magpie\routing\YYYY-MM-DD.jsonl` 里搜账号 id，`"rest"` 字段给出 `status`、`until`、`failures`、`by`。`by:"window"` 即退避窗口。对照 `plugin-auth.json` 的 `access.expires_at` 与一次 `nslookup`，能立刻区分「账号/网络问题」还是「退避窗口」。

### 规则 2：清退避只走 UI「立即重试」，不碰配置、不重启

窗口状态不落可编辑配置，改文件无效；重启 magpie 会断开正在走它网关的 Agent 会话。

### 规则 3：开机后首轮签到失败多半是 DNS 未就绪

日志出现成片 `getaddrinfo ENOTFOUND`（华为云、智谱、Trae、小浣熊同时）＝网络栈/代理还没起，不是各服务商同时挂了。等网络就绪后点重试即可。

### 规则 4：magpie 关窗是隐藏不是退出，恢复要用 ShowWindow

Wails 主窗口关闭后 `IsWindowVisible=False`（进程仍在，`D:\magpie\magpie.exe` 多实例常驻）。要操作界面需 `ShowWindow(hwnd, 9)` 恢复；WebView2 内容对 UIA 可读的前提是窗口**可见并置前**渲染过一次，否则 `snapshot` 只拿到标题栏（`Chrome Legacy Window` 下的内容树为空），截图为纯黑。先用 `EnumWindows` 按 `class=WailsWebviewWindow` + 标题 `magpie` 找 hwnd，恢复后截图确认渲染再操作。

## 适用范围与不适用范围

- 适用：magpie 任一 provider 账号显示「暂停使用·502 失败·X 恢复」，且 routing 日志有 `rest.by:"window"`；Wails 应用窗口隐藏后需恢复 UI 操作
- 不适用：业务性失败——积分耗尽（`TM.00001050`）、captcha 拦截、账号被封（如 AutoClaw「多次违规，账号已被停用」）；这些点重试无效，需在服务商侧处理

## 剩余风险

- 退避窗口的具体阈值（几次失败、退多久）来自日志与 routing 快照的观察，未在 magpie 源码定位实现；不同版本可能不同
- 若开机网络长期未就绪，可能反复触发窗口，需在 magpie 设置里调签到时点或确保开机先联网

## 关联

- 相关记录：[[踩坑-magpie签到parse失败-plugin-checkin时间戳双重转义]]（同对象不同根因，那是签到状态文件格式）、[[踩坑-magpie插件更新失败-404是未发布真断点是jsdelivr与raw被重置]]（同对象，更新链网络问题）、[[经验-magpie隐藏未设置Agent用agentsHidden设置]]（同对象设置项）
- 相关分类：`03-通用/03-调试与验证`
- 相关代码、命令或文档：magpie `D:\magpie\magpie.exe`；状态目录 `%USERPROFILE%\.config\magpie\`（`plugin-auth.json` / `plugin-checkin.json` / `routing\`）；日志 `%LOCALAPPDATA%\magpie\logs\app.log`
