# -*- coding: utf-8 -*-
"""Qoder 国际版每日签到（每天领 100 Credits）

真实流程（全走 UI，接口直调不通）：
   1. 主页面左下角「Chica Tancau」用户按钮 -> 弹出菜单
   2. 菜单里点「权益中心」          -> 打开 growth-page 活动页（独立 iframe 目标）
   3. 活动页里点「领取」            -> 变成「已领取」，+100 Credits

踩过的坑：
   * qoderDesktop.openCampaignSurface() 报「活动打开参数无效」，
     openCampaignDeepLink() 报 DEEP_LINK_URL_INVALID —— 只能点 UI。
   * 活动页是独立 iframe 调试目标，必须连它自己的 ws，主页面里操作不到。
   * 坐标是 CSS 像素，不是截图设备像素（dpr=1.25，截图 2200x1340 = CSS 1760x1072）。
   * 领取后按钮文本变成「已领取」，30 天后过期，每天 10:00（UTC+8）刷新。
"""

import json
import time

import cdp
import launcher
from providers.base import CheckResult, Provider

MAIN_PAGE = "qoder-app://renderer/index.html"
IFRAME_HINT = "growth-page"

# 主页面：查有没有可领取的签到
JS_STATUS = """
(() => {
  if (!window.qoderDesktop || !window.qoderDesktop.getCampaignStatus)
    return JSON.stringify({__err: 'qoderDesktop 未就绪'});
  return window.qoderDesktop.getCampaignStatus()
    .then(r => JSON.stringify({ok: true, data: r}))
    .catch(e => JSON.stringify({__err: String(e)}));
})()
"""

# 主页面：菜单是否已经开着 / 找到「权益中心」
JS_FIND_BENEFITS = r"""
(() => {
  const hit = [...document.querySelectorAll('button,div,span,a,li,section')]
    .filter(el => {
      const t = (el.innerText || '').trim();
      return t === '权益中心' || (t.length < 20 && t.startsWith('权益中心'));
    });
  if (!hit.length) return JSON.stringify({__err: 'menu-closed'});
  const el = hit[hit.length - 1];
  el.scrollIntoView({block: 'center'});
  const r = el.getBoundingClientRect();
  return JSON.stringify({ok: true, text: el.innerText.trim(),
                         x: r.left + r.width / 2, y: r.top + r.height / 2});
})()
"""

# 主页面：找左下角的用户菜单按钮（最底部那个）
JS_FIND_USER_BTN = r"""
(() => {
  const H = innerHeight;
  const btns = [...document.querySelectorAll('button')]
    .map(el => ({el, r: el.getBoundingClientRect()}))
    .filter(o => o.r.width > 40 && o.r.height > 20 && o.r.left < 400 && o.r.top > H - 130);
  if (!btns.length) return JSON.stringify({__err: '找不到用户按钮'});
  btns.sort((a, b) => b.r.top - a.r.top);   // 最靠下的
  const o = btns[0];
  return JSON.stringify({ok: true, text: (o.el.innerText || '').trim().slice(0, 30),
                         x: o.r.left + o.r.width / 2, y: o.r.top + o.r.height / 2});
})()
"""

# iframe 里：找领取按钮 / 判断是否已领取
JS_CLAIM_STATE = r"""
(() => {
  const btns = [...document.querySelectorAll('button')].map(b => (b.innerText || '').trim());
  const body = (document.body && document.body.innerText || '').replace(/\s+/g, ' ');
  if (btns.includes('\u5df2\u9886\u53d6')) return JSON.stringify({state: 'claimed', btns: btns});
  const target = [...document.querySelectorAll('button')].filter(b => {
    const t = (b.innerText || '').trim();
    return t === '\u9886\u53d6' || t === '\u7acb\u5373\u9886\u53d6';
  });
  const el = target[target.length - 1];
  if (!el) return JSON.stringify({state: 'none', btns: btns, body: body.slice(0, 300)});
  el.scrollIntoView({block: 'center'});
  const r = el.getBoundingClientRect();
  return JSON.stringify({state: 'claimable', text: el.innerText.trim(),
                         x: r.left + r.width / 2, y: r.top + r.height / 2});
})()
"""

JS_IFRAME_TEXT = r"(() => (document.body && document.body.innerText || '').replace(/\s+/g, ' ').slice(0, 400))()"


class Qoder(Provider):
    key = "qoder"
    name = "Qoder 国际版"
    exe = r"C:\Users\Admin\AppData\Local\Qoder\Qoder Launcher\Qoder Launcher.exe"
    port = 9555
    proc_names = ("Qoder", "Qoder Browser Connector", "Qoder Launcher")
    main_proc = "Qoder"           # 只有主程序算「开着」；Connector 可能是浏览器插件残留
    start_timeout = 180

    def prepare(self, ctx):
        r"""启动前先把残留的 Connector 清掉。

        注意「清不掉是正常的」：实测 `Qoder Browser Connector.exe` 的老爹是
        `cmd.exe /d /s /c ""<hosts>\...\Qoder Browser Connector.exe"
        chrome-extension://<id>/ --parent-window=0" < \\.\pipe\chrome.nativeMessaging...`
        —— 也就是 Chrome 原生消息宿主（native messaging host），只要浏览器扩展
        唤它一次，杀掉后几秒内会被重新拉起。这不是 Qoder 主程序，不影响签到，
        所以这里只顺手清一次、不追求「彻底」，更不要为它反复补杀。
        """
        names = tuple(n for n in self.proc_names if n != self.main_proc)
        if launcher.is_running(names):
            killed, ok = launcher.kill(names)
            ctx.log(f"  已清理残留 Connector：{len(killed)} 个（浏览器插件宿主，会自行重启，属正常）")

    # ------------------------------------------------------------------
    def wait_ready(self, ctx):
        deadline = time.time() + self.start_timeout
        while time.time() < deadline:
            t = cdp.find_target(self.port, MAIN_PAGE)
            if t:
                try:
                    with cdp.CDP.attach(t) as c:
                        probe = c.eval(
                            "JSON.stringify({qd: !!window.qoderDesktop,"
                            " fn: !!(window.qoderDesktop && window.qoderDesktop.getCampaignStatus)})"
                        )
                        ctx.log(f"  页面探测：{probe}")
                        info = json.loads(probe) if probe else {}
                        if info.get("fn"):
                            return True
                except Exception:
                    pass
            time.sleep(3)
        return False

    # ------------------------------------------------------------------
    def _status(self, ctx):
        t = cdp.find_target(self.port, MAIN_PAGE)
        if not t:
            return None
        with cdp.CDP.attach(t) as c:
            raw = c.eval(JS_STATUS)
        return json.loads(raw) if raw else None

    def _hold_main(self):
        """连上主页面（调用方负责 close）。"""
        t = cdp.find_target(self.port, MAIN_PAGE)
        return cdp.CDP.attach(t) if t else None

    # ------------------------------------------------------------------
    def _open_benefits(self, ctx):
        """打开权益中心：菜单没开先点用户按钮，再点「权益中心」。"""
        c = self._hold_main()
        if not c:
            return False
        try:
            found = c.eval_json(JS_FIND_BENEFITS)
            if not found or found.get("__err"):
                btn = c.eval_json(JS_FIND_USER_BTN)
                if not btn or not btn.get("ok"):
                    ctx.log("  ! 找不到左下角用户按钮")
                    return False
                ctx.log(f"  点用户按钮「{btn.get('text')}」@({btn['x']:.0f},{btn['y']:.0f})")
                c.click(btn["x"], btn["y"])
                # 等菜单出来
                deadline = time.time() + 15
                found = None
                while time.time() < deadline:
                    time.sleep(0.8)
                    found = c.eval_json(JS_FIND_BENEFITS)
                    if found and found.get("ok"):
                        break
                if not found or not found.get("ok"):
                    ctx.log("  ! 菜单里没出现「权益中心」")
                    return False
            ctx.log(f"  点「{found.get('text')}」@({found['x']:.0f},{found['y']:.0f})")
            c.click(found["x"], found["y"])
            return True
        finally:
            c.close()

    def _close_dialog(self):
        """ESC 关掉活动弹窗，免得下次点菜单没反应。"""
        c = self._hold_main()
        if not c:
            return
        try:
            for _ in range(2):
                c.call("Input.dispatchKeyEvent", {
                    "type": "keyDown", "key": "Escape", "code": "Escape",
                    "windowsVirtualKeyCode": 27, "nativeVirtualKeyCode": 27,
                })
                c.call("Input.dispatchKeyEvent", {
                    "type": "keyUp", "key": "Escape", "code": "Escape",
                    "windowsVirtualKeyCode": 27, "nativeVirtualKeyCode": 27,
                })
                time.sleep(0.6)
        except Exception:
            pass
        finally:
            c.close()

    # ------------------------------------------------------------------
    def run(self, ctx):
        res = CheckResult(self.key, self.name)

        st = self._status(ctx)
        if st is None:
            return res.fail("连不上 Qoder 主页面")
        if st.get("__err"):
            return res.fail("查询活动状态失败：" + st["__err"])
        data = st.get("data") or {}

        if not data.get("hasClaimableCampaign"):
            return res.ok("already", "今天没有可领取的签到奖励（今天已经领过了）", campaign=data)

        if ctx.dry_run:
            return res.ok("skipped", "试运行：检测到有可领取奖励，未实际领取", campaign=data)

        # 打开活动面板
        if not self._open_benefits(ctx):
            return res.fail("打不开权益中心")

        t_if = cdp.wait_target(self.port, IFRAME_HINT, timeout=45)
        if not t_if:
            return res.fail("活动面板（growth-page）没打开")

        # 等 iframe 渲染完，看是「领取」还是「已领取」
        state = None
        deadline = time.time() + 60
        while time.time() < deadline:
            try:
                with cdp.CDP.attach(t_if) as c:
                    raw = c.eval(JS_CLAIM_STATE)
                state = json.loads(raw) if raw else None
                if state and state.get("state") in ("claimable", "claimed"):
                    break
            except Exception:
                pass
            time.sleep(2)

        if not state:
            return res.fail("活动页没加载出来")

        if state.get("state") == "claimed":
            self._close_dialog()
            return res.ok("already", "活动页显示「已领取」，今天已经领过了",
                          buttons=state.get("btns"))

        if state.get("state") != "claimable":
            self._close_dialog()
            return res.fail("活动页里既没有「领取」也没显示「已领取」", page=state)

        # 点「领取」
        ctx.log(f"  点「{state.get('text')}」@({state['x']:.0f},{state['y']:.0f})")
        with cdp.CDP.attach(t_if) as c:
            c.click(state["x"], state["y"])

        # 等变成「已领取」
        ok_claim = False
        page_text = ""
        deadline = time.time() + 45
        while time.time() < deadline:
            time.sleep(2)
            try:
                with cdp.CDP.attach(t_if) as c:
                    raw = c.eval(JS_CLAIM_STATE)
                    page_text = c.eval(JS_IFRAME_TEXT) or ""
                s2 = json.loads(raw) if raw else {}
                if s2.get("state") == "claimed":
                    ok_claim = True
                    break
            except Exception:
                pass
            # iframe 可能已经关掉，用主页面状态复查
            st2 = self._status(ctx) or {}
            if not (st2.get("data") or {}).get("hasClaimableCampaign"):
                ok_claim = True
                break

        self._close_dialog()

        if not ok_claim:
            return res.fail("点了「领取」但页面没变成已领取", page_text=page_text)

        return res.ok("signed", "签到成功，100 Credits 已到账（按钮已变「已领取」）",
                      page_text=page_text[:300])


PROVIDER = Qoder()
