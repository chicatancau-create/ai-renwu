---
title: "TRAE CN 签到走渲染进程 IPC 直调，不必点 UI 面板"
date: 2026-12-01
domain: common
category: 调试与验证
status: verified
severity: low
stack: ["Windows", "Electron", "Trae CN", "CDP", "JavaScript"]
tags: ["TraeCN", "签到", "IPC", "CDP", "Electron", "自动化"]
---

# 经验：TRAE CN 的签到接口在渲染进程 IPC 里，直接 invoke 就能签

## 一句话结论

TRAE CN（`D:\Trae CN\Trae CN.exe`，Electron 39.2.7 / Chrome 142，`applicationName="trae-cn"`）的每日签到**不是 HTTP 请求，而是走渲染进程的 `window.vscode.ipcRenderer.invoke`**。带调试端口启动后在 `solo-lite` 页面里直接调这两个通道即可完成签到与查询，**完全不用点开账号面板**：

```
vscode:sandbox::main-invoke-fetchCheckinCreditsStatus     // 查状态，无参
vscode:sandbox::main-invoke-claimCheckinCredits           // 签到，参数 = source 字符串
```

## 触发条件与影响

- 项目或功能：`G:\AIrenwu\02_项目代码\ai-daily-checkin\providers\trae_cn.py`（每日签到新增 TRAE CN）
- 环境与版本：Windows 11 / Trae CN 1.107.1（`product.json` 里 `app-user-model-id=ByteDance.TraeCN`）/ 数据目录 `C:\Users\Admin\AppData\Roaming\Trae CN`
- 触发条件：想自动化完成 TRAE CN 的每日 100 积分签到
- 影响范围：走 UI 点击时账号面板默认收起、按钮找不到，脚本会假失败；走 IPC 则对窗口是否可见无依赖，天然静默

## 复现步骤

1. 前置条件：TRAE CN 已登录（账号 scope 为 MARSCODE 个人版）
2. 操作或命令：
   ```powershell
   Start-Process 'D:\Trae CN\Trae CN.exe' -ArgumentList '--remote-debugging-port=9777','--remote-allow-origins=*'
   # 等端口起来后，在 solo-lite 页面 evaluate：
   ```
   ```javascript
   await window.vscode.ipcRenderer.invoke('vscode:sandbox::main-invoke-fetchCheckinCreditsStatus')
   ```
3. 预期结果：返回签到状态
4. 实际结果：返回
   ```json
   {"status":200,"data":{"checked_in":true,"did_checked_in":true,"enable":true,
    "extra_credits":100,"credits":100,"code":0,"message":"success"}}
   ```

## 证据

- 带 `--remote-debugging-port=9777 --remote-allow-origins=*` 启动后 CDP 正常，但只有 2 个 target：
  - `file:///D:/Trae%20CN/resources/app/out/vs/platform/iCubeFloatingChat/electron-main/media/floatingButton.html`
  - `vscode-file://vscode-app/d:/Trae%20CN/resources/app/out/vs/code/electron-browser/solo/solo-lite.html`
- 页面全局 `window.vscode` 存在，keys = `["ipcRenderer","ipcMessagePort","webFrame","webUtils","process","context","ahaReporter","ahaIpc"]`；`ipcRenderer` 有 `send / invoke / on / once / removeListener`，**无 `sendSync`**；`window` 上没有 `require` / `monaco` / `electron` / `module`。
- 签到相关通道全清单：
  ```
  vscode:sandbox::main-invoke-fetchCheckinCreditsStatus
  vscode:sandbox::main-invoke-claimCheckinCredits
  vscode:sandbox::main-invoke-getCheckinLottery
  vscode:sandbox::main-invoke-participateCheckinLottery
  vscode:sandbox::main-invoke-queryCommercialActivityInfo
  vscode:sandbox::main-invoke-handleCommercialActivity
  vscode:main::sandbox-send-checkinCreditsInvalidated
  ```
- 抽奖活动 id 常量 `checkin_1024`，配置键 `iCubeApp.commercialActivities.checkin_1024`；跨天判断用返回体里的 `beijingDayKey`。
- 对应命令 ID：`workbench.action.icubeClaimCheckinCredits`、`icubeGetCheckinCreditsSnapshot`、`icubeGetCheckinLotteryEntry`、`icubeParticipateCheckinLottery`、`icubeRefreshCheckinCreditsStatus`、`icubeReportCheckinCreditsShown`。
- bundle 里 `claimCheckinCredits(e){return ht.invoke(ti.SANDBOX_TO_MAIN_INVOKE_CLAIM_CHECKIN_CREDITS,e)}`，UI 调用来源之一是 `credits.dailyCheckIn.ideAccountMenu`；业务失败码 `9095`。
- 反证：同一账号在界面上账号面板默认收起，`document.querySelector('[class*="accountCheckin"]')` 返回 not found、按文本找「签到」按钮也找不到——说明靠点 UI 不可靠。

## 根因分析

- 已确认的根因：TRAE CN 把签到逻辑放在主进程，渲染进程通过 `icube` 的 IPC 桥调用；UI 只是这层 IPC 的一个消费者。
- 排除过的假设：
  - ✗ 「有 HTTP 签到接口可以直接打」——抓到的都是 IPC 通道名，没有可复用的 REST 端点
  - ✗ 「要用 `sendSync`」——`ipcRenderer` 上根本没有 `sendSync`
  - ✗ 「必须先打开账号/会员面板」——面板收起时 DOM 里没有签到元素，但 IPC 照样可调
- 问题归属：环境或依赖（产品架构如此）

## 最小修复

`providers/trae_cn.py` 的 `run()` 判断顺序：

```python
IPC_FETCH_STATUS = "vscode:sandbox::main-invoke-fetchCheckinCreditsStatus"
IPC_CLAIM = "vscode:sandbox::main-invoke-claimCheckinCredits"
SOURCE = "credits.dailyCheckIn.ideAccountMenu"

# 1. 查状态
st = c.eval_json(f"await window.vscode.ipcRenderer.invoke('{IPC_FETCH_STATUS}')")
if st.get("status") != 200:              return res.fail(...)
data = st["data"]
if not data.get("enable"):               return res.fail("签到活动当前不开放")
if data.get("checked_in"):               return res.ok("already", f"今天已经签过，当前 {data['credits']} 积分")

# 2. 签到（再查一次状态确认）
ck = c.eval_json(f"await window.vscode.ipcRenderer.invoke('{IPC_CLAIM}', '{SOURCE}')")
if ck.get("status") != 200 or ck["data"].get("code") not in (0, None):
    return res.fail(...)
```

影响：不点 UI、不依赖窗口可见，启动即可签；`silent = True` 时全程不露脸。

## 验证记录

- [x] 格式化或静态检查：`python -m py_compile providers\trae_cn.py` 通过
- [x] 类型检查或编译：同上
- [x] 单元、集成或端到端测试：`checkin.py --only trae_cn` 6 秒完成，返回「今天已经签过，当前 100 积分（含额外 100）」；四端全量跑中 TRAE CN 同样通过
- [x] 构建：不适用（纯脚本）
- [x] 启动或手动回归：跑完 `D:\Trae CN\*` 进程数为 0，无残留

## 可复用规则

1. **遇到 Electron 应用找不到 HTTP 接口时，先看渲染进程有没有 `window.vscode` / `window.electron` / 自定义 IPC 桥**，`ipcRenderer.invoke` 往往就是产品自己的业务 API。
2. **`ipcRenderer.invoke` 是 Promise，CDP 里 evaluate 必须 `await`**，否则拿到 `{}` 空对象误判失败。
3. **别假设菜单/面板已经渲染**：这类 IDE 面板默认收起，DOM 里压根没有元素；能用 IPC 就别点 UI。
4. **`sendSync` 不一定存在**：TRAE CN 的 `ipcRenderer` 只有异步方法，探测时先列 keys 再决定。
5. **签到类接口一律先查状态再签**，用返回的 `checked_in` / `beijingDayKey` 判断是否跨天，别只看积分变化（积分可能被其他行为改动）。

## 适用范围与不适用范围

- 适用：TRAE CN 桌面端（`applicationName="trae-cn"`）；同类基于 VS Code 内核、暴露 `window.vscode.ipcRenderer` 的国产 IDE。
- 不适用：TRAE 国际版（`providerCode` 不同，`isIdeCheckinAvailable()` 要求 `providerCode==="cn"` 且账号 `scope===MARSCODE`）；企业版账号（`isEnterprise` 为真时不开放签到）。

## 剩余风险

- 通道名是打包产物里的字符串常量，产品升级可能改名；脚本失败时先 dump `window.vscode.ipcRenderer` 可达的常量再改。
- 抽奖（`getCheckinLottery` / `participateCheckinLottery`）本次只列出通道、未接入自动化。

## 关联

- 相关记录：[[踩坑-Electron客户端静默自动化只能靠STARTUPINFO加浮窗挪屏外]]、[[规则-Electron的app.asar可直接按头解析取文件无需asarCLI]]
- 相关分类：[[03-通用/03-调试与验证/README]]
- 相关代码、命令或文档：`G:\AIrenwu\02_项目代码\ai-daily-checkin\providers\trae_cn.py`、`D:\AI-Tool-State\_probe_checkin\probe_trae_ipc.py`
