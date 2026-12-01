# -*- coding: utf-8 -*-
"""WorkBuddy 中国版（www.workbuddy.cn）每日签到

判断版本别看文件夹名！D:\\WorkBuddyAIguonei 那个其实是国际版。
中国版是 D:\\WorkBuddyAI\\WorkBuddy.exe，它的 product.json 里 endpoint 是 www.workbuddy.cn。
"""

import json
import time

import cdp
from providers.base import CheckResult, Provider


JS_STATUS = r"""
(async () => {
  if (!window.wb || !window.wb.http) return JSON.stringify({__err: 'window.wb.http 还没准备好'});
  try {
    const r = await window.wb.http.post('/billing/meter/checkin-activity-status', {});
    return JSON.stringify({ok: true, data: r});
  } catch (e) {
    return JSON.stringify({__err: String(e), status: e && e.response && e.response.status});
  }
})()
"""

JS_CHECKIN = r"""
(async () => {
  if (!window.wb || !window.wb.http) return JSON.stringify({__err: 'window.wb.http 还没准备好'});
  const out = {};
  try {
    out.checkin = await window.wb.http.post('/billing/meter/daily-checkin', {});
  } catch (e) {
    out.checkinErr = String(e);
  }
  try {
    out.after = await window.wb.http.post('/billing/meter/checkin-activity-status', {});
  } catch (e) {
    out.afterErr = String(e);
  }
  return JSON.stringify(out);
})()
"""


class WorkBuddyCN(Provider):
    key = "workbuddy_cn"
    name = "WorkBuddy 中国版"
    exe = r"D:\WorkBuddyAI\WorkBuddy.exe"
    port = 9444
    proc_names = ("WorkBuddy",)
    start_timeout = 150

    def wait_ready(self, ctx):
        """等渲染进程里 window.wb.http 可用。"""
        deadline = time.time() + self.start_timeout
        while time.time() < deadline:
            t = cdp.find_target(self.port, "renderer/index.html")
            if t:
                try:
                    with cdp.CDP.attach(t) as c:
                        probe = c.eval(
                            "JSON.stringify({wb: !!(window.wb && window.wb.http),"
                            " market: window.wb && window.wb.env && window.wb.env.product && window.wb.env.product.market})"
                        )
                        ctx.log(f"  页面探测：{probe}")
                        info = json.loads(probe) if probe else {}
                        if info.get("wb"):
                            m = info.get("market")
                            if m and m not in ("china", "unknown"):
                                ctx.log(f"  ! 警告：这个客户端 market={m}，不是中国版")
                            return True
                except Exception:
                    pass
            time.sleep(2)
        return False

    def run(self, ctx):
        res = CheckResult(self.key, self.name)
        t = cdp.find_target(self.port, "renderer/index.html")
        if not t:
            return res.fail("找不到 WorkBuddy 页面")

        with cdp.CDP.attach(t) as c:
            raw = c.eval(JS_STATUS)
            st = json.loads(raw) if raw else {}
            if st.get("__err"):
                return res.fail("查询签到状态失败：" + st["__err"])
            data = (st.get("data") or {}).get("data") or {}

            if not data.get("active"):
                return res.fail("签到活动当前不开放（active=false）", activity=data)

            streak = data.get("streak_days")
            total = data.get("total_credits")

            if data.get("today_checked_in"):
                return res.ok("already",
                              f"今天已经签过，连登 {streak} 天，累计 {total} Credits",
                              streak_days=streak, total_credits=total)

            # 真签到
            raw2 = c.eval(JS_CHECKIN)
            r2 = json.loads(raw2) if raw2 else {}
            ck = (r2.get("checkin") or {})
            if ck.get("code") != 0:
                return res.fail("签到接口返回异常：" + json.dumps(ck, ensure_ascii=False)[:300], response=ck)

            gained = (ck.get("data") or {}).get("credit")
            after = ((r2.get("after") or {}).get("data")) or {}
            return res.ok("signed",
                          f"签到成功 +{gained} Credits，连登 {(ck.get('data') or {}).get('streak_days')} 天，"
                          f"累计 {after.get('total_credits')} Credits",
                          gained=gained,
                          streak_days=(ck.get("data") or {}).get("streak_days"),
                          total_credits=after.get("total_credits"))


PROVIDER = WorkBuddyCN()
