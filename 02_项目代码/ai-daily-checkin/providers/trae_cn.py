# -*- coding: utf-8 -*-
"""TRAE CN（字节跳动出品）每日签到

踩坑记录（2026-12-01 实测）：
  * 签到**不在 HTTP 接口里**，而是 Electron 主进程的 IPC 通道。
    渲染进程暴露了 window.vscode.ipcRenderer，可以 invoke 主进程的
    `vscode:sandbox::main-invoke-*` 系列通道，其中：
        fetchCheckinCreditsStatus   查状态（无参）
        claimCheckinCredits         签到（参数是来源字符串）
  * 所以**不需要点任何 UI、不需要打开账号面板**，天然静默。
  * 只有两个页面目标：solo-lite.html（主工作台）和 floatingButton.html（悬浮球）。
  * 进程名带空格：`Trae CN.exe`，proc_names 必须写完整空格形式。
  * 附带一个 aha_doctor.exe 常驻子进程，同一 exe 目录，收尾按 exe_dir 兜底清。
"""

import json
import time

import cdp
from providers.base import CheckResult, Provider

# 页面里能拿到的 IPC 通道名（反编译 bundle 得到，见 keys.js / grep 结果）
IPC_FETCH_STATUS = "vscode:sandbox::main-invoke-fetchCheckinCreditsStatus"
IPC_CLAIM = "vscode:sandbox::main-invoke-claimCheckinCredits"

# UI 里签到按钮用的 source 标识，照抄，保证服务端认得出是哪个入口
SOURCE = "credits.dailyCheckIn.ideAccountMenu"

JS_WAIT = r"""
(() => {
  const ipc = window.vscode && window.vscode.ipcRenderer;
  return JSON.stringify({ready: !!(ipc && ipc.invoke)});
})()
"""

JS_STATUS = r"""
(async () => {
  const ipc = window.vscode && window.vscode.ipcRenderer;
  if (!ipc || !ipc.invoke) return JSON.stringify({__err: 'window.vscode.ipcRenderer 还没准备好'});
  try {
    const r = await ipc.invoke('%s');
    return JSON.stringify({ok: true, r: r});
  } catch (e) {
    return JSON.stringify({__err: String(e)});
  }
})()
""" % IPC_FETCH_STATUS

JS_CLAIM = r"""
(async () => {
  const ipc = window.vscode && window.vscode.ipcRenderer;
  if (!ipc || !ipc.invoke) return JSON.stringify({__err: 'window.vscode.ipcRenderer 还没准备好'});
  const out = {};
  try {
    out.claim = await ipc.invoke('%s', '%s');
  } catch (e) {
    out.claimErr = String(e);
  }
  try {
    out.after = await ipc.invoke('%s');
  } catch (e) {
    out.afterErr = String(e);
  }
  return JSON.stringify(out);
})()
""" % (IPC_CLAIM, SOURCE, IPC_FETCH_STATUS)


class TraeCN(Provider):
    key = "trae_cn"
    name = "TRAE CN"
    exe = r"D:\Trae CN\Trae CN.exe"
    port = 9777
    proc_names = ("Trae CN", "aha_doctor")
    main_proc = "Trae CN"
    start_timeout = 180
    silent = True   # 走 IPC 签到，不需要窗口可见，隐藏起来不抢前台

    def wait_ready(self, ctx):
        """等 solo-lite 页面里的 ipcRenderer 可用。"""
        deadline = time.time() + self.start_timeout
        while time.time() < deadline:
            t = cdp.find_target(self.port, "solo-lite")
            if t:
                try:
                    with cdp.CDP.attach(t) as c:
                        raw = c.eval(JS_WAIT)
                        info = json.loads(raw) if raw else {}
                        if info.get("ready"):
                            return True
                except Exception:
                    pass
            time.sleep(2)
        return False

    def run(self, ctx):
        res = CheckResult(self.key, self.name)
        t = cdp.find_target(self.port, "solo-lite")
        if not t:
            return res.fail("找不到 TRAE CN 的 solo-lite 页面")

        with cdp.CDP.attach(t) as c:
            raw = c.eval(JS_STATUS)
            st = json.loads(raw) if raw else {}
            if st.get("__err"):
                return res.fail("查询签到状态失败：" + st["__err"])

            body = st.get("r") or {}
            data = body.get("data") or {}
            if body.get("status") != 200:
                return res.fail("查询签到状态返回异常：" + json.dumps(body, ensure_ascii=False)[:300],
                                response=body)
            if not data.get("enable"):
                return res.fail("签到活动当前不开放（enable=false）", status=data)

            credits = data.get("credits")
            extra = data.get("extra_credits")

            if data.get("checked_in"):
                return res.ok("already",
                              f"今天已经签过，当前 {credits} 积分"
                              + (f"（含额外 {extra}）" if extra else ""),
                              credits=credits, extra_credits=extra, status=data)

            # 真签到
            raw2 = c.eval(JS_CLAIM)
            r2 = json.loads(raw2) if raw2 else {}
            ck = r2.get("claim") or {}
            if r2.get("claimErr"):
                return res.fail("签到调用失败：" + r2["claimErr"], response=ck)
            inner = ck.get("data") or {}
            if ck.get("status") != 200:
                return res.fail("签到接口 HTTP 异常：" + json.dumps(ck, ensure_ascii=False)[:300],
                                response=ck)
            if inner.get("code") not in (0, None):
                return res.fail("签到业务失败：" + str(inner.get("message") or inner), response=ck)

            after = ((r2.get("after") or {}).get("data")) or {}
            return res.ok("signed",
                          f"签到成功，当前 {after.get('credits')} 积分"
                          + (f"（含额外 {after.get('extra_credits')}）" if after.get("extra_credits") else ""),
                          gained=inner.get("credits"),
                          credits=after.get("credits"),
                          extra_credits=after.get("extra_credits"))


PROVIDER = TraeCN()
