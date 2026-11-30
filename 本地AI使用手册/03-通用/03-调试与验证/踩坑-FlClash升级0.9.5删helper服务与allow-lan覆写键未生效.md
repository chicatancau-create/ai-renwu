---
title: "FlClash 升级 0.9.5：安装器删 helper 服务改 sidecar；allow-lan 覆写键不在列表则不生效"
date: 2026-11-26
domain: common
category: 03-调试与验证
status: verified
severity: medium
stack: [Windows, FlClash, Inno Setup, Clash]
tags: [FlClash, 升级, 服务, sidecar, allow-lan, 覆写, 开放代理]
---

# 问题：升级后服务「消失」＋ allow-lan=false 写了却不生效

## 一句话结论

FlClash 0.9.5 的 Windows 安装器会删除 `FlClashHelperService` 且不再重建——TUN 关时核心改为 GUI 的 sidecar 子进程（命名管道通信），无服务是正常态；另 `patchClashConfig.allow-lan=false` 必须配合把 `'allow-lan'` 加进 `general-override-keys` 才生效，否则订阅 profile 自带的 `allow-lan: true` 获胜，7890 绑 `::` 全网卡可连（防火墙全关时＝热点内开放代理）。

## 触发条件与影响

- 环境：Windows AMD64，FlClash 0.9.3→0.9.5（Inno 安装，`D:\FlClash`），系统代理模式、TUN 关，手机热点 WLAN。
- 触发：①静默升级后按旧经验找 helper 服务 → `sc start` 报 1060「指定的服务未安装」，误判升级失败；②只改 prefs 的 `allow-lan=false` 重启 → 运行时 `config.yaml` 仍 `allow-lan: true`，LAN 地址真 TCP 可连。

## 证据（2026-11-26 实测）

- 升级 worker 日志：installer exit=0、版本 0.9.5+2026112607；`sc start FlClashHelperService` 报 1060；`Get-CimInstance Win32_Service` 按 clash/FlClash 过滤为空；Inno 日志无服务安装条目。
- 启动后：`FlClashCore.exe` 父进程＝FlClash GUI，CommandLine 形如 `D:\FlClash\FlClashCore.exe \\.\pipe\FlClashCore_<hash>` ⇒ sidecar 托管，GUI 退出核心跟着死。若将来开 TUN，应用会自行按需装服务（本机 UAC 静默）。
- prefs 迁移 `flutter.upgradeVersion` 4→5；`autoRun=true`、`autoLaunch=true`、`systemProxy=true` 幸存；FlClash 启动时自行把 `ProxyEnable` 写回 1（两次启动均观察到）。
- allow-lan：修前 `general-override-keys=['unified-delay','tcp-concurrent','ipv6','geodata-loader']`（无 allow-lan），运行时 config.yaml `allow-lan: true`，LAN 10.149.175.18:7890 真 TCP 可连；把 `'allow-lan'` 加进列表并置 false、受控重启后 config.yaml `allow-lan: false`，LAN 真 TCP=False、127.0.0.1 可连、走代理 baidu 200 / google204 204。

## 根因分析

- 服务消失：0.9.5 架构变更（sidecar），不是升级失败。旧「升级后必须恢复 helper 服务」的经验对 0.9.5 失效。
- allow-lan 不生效：FlClash 的 patch 只覆写 `general-override-keys` 列出的键；未列出的键以订阅 profile 原值为准。

## 最小修复

1. 静默升级流程（可复用）：校验安装包 size/sha256 → 先关系统代理（防悬空）→ 结束 FlClash/FlClashCore → `sc stop` 旧服务 → installer `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /LOG /DIR="D:\FlClash"` → 验版本号 → 经 explorer 非提权启动 → 验核心/端口/代理开关/连通性。提权用 `Start-Process -Verb RunAs -WindowStyle Hidden`，worker 逐行写日志，状态用轮询日志文件（对 RunAs 子进程 `Wait-Process` 会因句柄权限静默提前返回）。
2. allow-lan：停机窗口把 `'allow-lan'` 加进 `patchClashConfig.general-override-keys` 且 `allow-lan=false`，再启动。脚本见任务夹 `03_工具脚本\fix_allow_lan.py`。

## 验证记录

- [x] 升级后版本 0.9.5+2026112607，核心/端口/系统代理/出境全恢复。
- [x] allow-lan 修后 LAN 真 TCP=False、回环可用、代理功能正常。
- [x] 强杀端到端：守卫 19s 清悬空、重启 8s 恢复（见关联守卫记录）。

## 可复用规则

- Inno 静默升级会删旧服务时，先查新版架构再判失败；`sc start` 1060≠升级坏。
- FlClash 覆写类设置（allow-lan 等）必须同时进对应 override-keys 列表，否则订阅原值获胜；改完必须看运行时 config.yaml 而不是只看 prefs。
- 代理端口绑 `::`＋allow-lan:true＋防火墙全关＝局域网开放代理；热点/公共网络下应收紧 allow-lan。防火墙全局开关属用户决策，不擅自改。
- 改 Flutter 应用的 shared_preferences.json 必须在进程停机窗口，运行时改会被内存缓存整表回写覆盖。

## 适用范围与不适用范围

- 适用：FlClash 0.9.5 Windows Inno 安装版、系统代理模式。
- 不适用：TUN 模式（会按需装服务，语义不同）、便携版（无安装器行为）。

## 剩余风险

- 将来开 TUN 时应用自行装服务，守卫的进程判定语义仍成立（端口活即健康），但服务名/路径需重新核对。
- 订阅更新可能再次带入 allow-lan:true，但 override-keys 已含 allow-lan，覆写持续生效。

## 关联

- 相关记录：[[修复-FlClash关闭后悬空系统代理的常驻守卫与自动运行]]、[[踩坑-FlClash强杀后停未运行不自动起核心且系统代理悬空致全机断网]]、[[规则-本机管理员提权可静默完成不要推给用户]]、[[踩坑-Stop-Service默认确认提示在隐藏提权控制台里把脚本卡死]]
- 相关分类：03-通用/03-调试与验证
- 相关代码、命令或文档：任务夹 `G:\AIrenwu\01_任务归档\2026-11-26_梯子关闭断网检测\`（04_升级备份 含旧版整目录与配置备份；03_工具脚本 含 upgrade_worker.ps1 / fix_allow_lan.py）

## 补充（2026-11-26 22:14 实测）：`general-override-keys` 里的 `allow-lan` 会被周期性打掉，真正该锁的是 profile 本身

前文给的修法「把 `allow-lan` 加进 `general-override-keys`」**不持久**。实测两次被打回：

- 21:38 写进 `general-override-keys` → 21:47:39 FlClash 整表回写 prefs 时被打掉（回到 4 个原始键）
- 21:53:56 再次写进（停机窗口，确认写入成功）→ 22:12:58 又被整表回写打掉

原因：`shared_preferences.json` 的 `windowGeometry` 等高频项会让 FlClash 周期性把**内存里的**整份配置写回磁盘；而 `general-override-keys` 我们只是改了文件，FlClash 内存模型里没有这个键，回写时以内存为准 ⇒ 我们的改动被抹掉。**改 prefs 文件对这类「内存优先」的键无效。**

### 正解：把 `allow-lan: false` 落到每个订阅 profile

生成的 `config.yaml` 的 `allow-lan` 最终来自订阅 profile 自身（实测 `profiles\*.yaml` 里 4 个旧订阅写着 `allow-lan: true`，当前在用的 `379584859506479104.yaml` 是 `false`）。所以：

```python
# 逐个 profiles/*.yaml 把 ^allow-lan: true 改成 false（先备份）
# 脚本：03_工具脚本\harden_allow_lan_profiles.py（--check / --apply）
```

改完 5 个 profile 全部 `allow-lan: false`，此后无论 FlClash 内存里的 override-keys 是什么、无论切到哪个订阅，都不会开放局域网代理。实测终态：`7890` 只绑 `127.0.0.1`（不再绑全网卡 `*`）、LAN `10.149.175.18:7890` 真 TCP 不可连。

### 判据速查

| 想确认的事 | 看哪里 |
|---|---|
| 当前运行时是否对外开放代理 | `Get-NetTCPConnection -LocalPort 7890` 的 Listen 行地址（`127.0.0.1` 才对；`0.0.0.0`/`::` 是开放） |
| 局域网能否用到这个代理 | 从另一台机器或本机用**自己的 LAN IP** 连（不能用回环代替） |
| 覆写键是否还生效 | prefs → `flutter.config`（字符串）内层 → `patchClashConfig.general-override-keys` 是否含 `allow-lan` |
| 改了 prefs 会不会被打回 | 看 prefs 文件 mtime 是否在你改完之后又被刷新（`windowGeometry` 高频写） |

### 另一个坑：prefs 结构在 0.9.5 变了两次

0.9.3 时代是**扁平**结构（顶层直接 `appSettingProps` / `patchClashConfig`）；0.9.5 迁移后变成 `flutter.config` 里塞一个 **JSON 字符串**。旧脚本按扁平结构读会静默拿到 `None`（不报错，最容易误判成「配置丢了」）。读之前先看顶层键：

```python
top = json.load(open(prefs, encoding='utf-8'))
cfg = json.loads(top['flutter.config']) if isinstance(top.get('flutter.config'), str) else top.get('flutter.config') or top
```

本次修复脚本：`03_工具脚本\fix_allow_lan_v2.py`（适配新结构，`--check`/`--apply`）。
