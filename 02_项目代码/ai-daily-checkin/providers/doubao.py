# -*- coding: utf-8 -*-
"""豆包（本地客户端）每日签到 —— 「每日签到 +200 额度」

2026-12-01 实测结论（推翻早期记录，早期写的 +400 已过时）：
  签到入口有两处，最终都以「每日签到」卡片为准：
    1) 首页左下角悬浮气泡：「今日签到领 200 额度 / 额度可用于完成工作任务 / [立即签到]」
       —— 点完按钮气泡就消失，之后本地 localStorage 记
       `agent_explore_checkin_bubble_shown_at:<uid>:pc_incentive_task_mvp_v3` 为今天。
    2) 首页左下角账号按钮（文本 = 账号名 + 「免费体验」）→ 弹出菜单
       「设置 / 外观设置 / 检查更新 / 帮助与更多 / 免费用豆包工作 / 可用额度 / 添加账号 / 退出登录」
       → 点「免费用豆包工作」→ 新开 webview
       `https://www.doubao.com/pc/agent-explore?enter_method=fixed_entry`
       → 里面才有 `[data-reward-code="daily_signin"]` 卡片。

  卡片两种形态（同一 DOM，靠子节点区分）：
    已签：<div class="rewarded-nPpEuG"> 里是个对勾 SVG，没有按钮，截图上是 ✓
    未签：卡片右侧是「立即签到」按钮

  所以脚本先试气泡（快路径），气泡不在就走菜单进 agent-explore 看卡片（权威路径）。

启动注意：D:\\Doubao\\Doubao.exe 只是 1.8MB 的启动器，传调试端口无效，
         必须直接启动 D:\\Doubao\\app\\Doubao.exe。
"""

import os
import time

import cdp
from providers.base import CheckResult, Provider

DEVTOOLS_FILE = r"C:\Users\Admin\AppData\Local\Doubao\User Data\DevToolsActivePort"

# ---- 首页：一次拿全（按钮 / 气泡 / toast / 本地记录） -------------------
JS_HOME_STATE = r"""
(() => {
  const out = {btn: null, bubble: '', toast: '', shownToday: false, shownAt: ''};

  for (const b of document.querySelectorAll('button')) {
    const t = (b.innerText || '').trim();
    if (t === '立即签到' || t === '去签到' || t === '签到') {
      const r = b.getBoundingClientRect();
      if (r.width > 4 && r.height > 4) {
        out.btn = {text: t, x: r.left + r.width / 2, y: r.top + r.height / 2};
        break;
      }
    }
  }

  for (const el of document.querySelectorAll('div,section')) {
    const t = (el.innerText || '').trim();
    if (t.indexOf('今日签到') === 0 && t.length < 80) {
      out.bubble = t.replace(/\s+/g, ' ').slice(0, 80);
      break;
    }
  }

  const body = (document.body && document.body.innerText) || '';
  const m = body.match(/\u7b7e\u5230\u6210\u529f|\u5df2\u7b7e\u5230|\u660e\u5929\u518d\u6765/);
  if (m) out.toast = m[0];

  const now = new Date();
  try {
    for (const k of Object.keys(localStorage)) {
      if (k.indexOf('agent_explore_checkin_bubble_shown_at') === 0) {
        const v = parseInt(localStorage.getItem(k), 10);
        if (v > 0) {
          const d = new Date(v);
          out.shownAt = d.getFullYear() + '-' + (d.getMonth() + 1) + '-' + d.getDate() +
                        ' ' + d.getHours() + ':' + d.getMinutes();
          if (d.getFullYear() === now.getFullYear() &&
              d.getMonth() === now.getMonth() &&
              d.getDate() === now.getDate()) {
            out.shownToday = true;
          }
        }
      }
    }
  } catch (e) {}

  return JSON.stringify(out);
})()
"""

# ---- 首页：找左下角账号按钮（文本含账号名 + 免费体验） ------------------
JS_ACCOUNT_BTN = r"""
(() => {
  const H = innerHeight;
  let best = null;
  for (const b of document.querySelectorAll('button,[role="button"]')) {
    const r = b.getBoundingClientRect();
    if (r.width < 40 || r.height < 20) continue;
    if (r.left > 260) continue;
    if (r.bottom < H - 40) continue;
    if (best === null || r.width * r.height < best.a) {
      best = {x: r.left + r.width / 2, y: r.top + r.height / 2, a: r.width * r.height,
              t: (b.innerText || '').replace(/\s+/g, '|').slice(0, 40)};
    }
  }
  return JSON.stringify(best ? {ok: true, x: best.x, y: best.y, text: best.t}
                             : {err: '找不到左下角账号按钮'});
})()
"""

JS_MENU_ITEM = r"""
(() => {
  for (const el of document.querySelectorAll('button,[role="button"],div,span,li,a')) {
    const t = (el.innerText || '').trim();
    if (t === '\u514d\u8d39\u7528\u8c46\u5305\u5de5\u4f5c') {
      const r = el.getBoundingClientRect();
      if (r.width > 4 && r.height > 4) {
        return JSON.stringify({ok: true, x: r.left + r.width / 2, y: r.top + r.height / 2});
      }
    }
  }
  return JSON.stringify({err: '菜单里没有「免费用豆包工作」'});
})()
"""

# ---- agent-explore：签到卡片 ------------------------------------------
JS_SIGNIN_CARD = r"""
(() => {
  const el = document.querySelector('[data-reward-code="daily_signin"]');
  if (!el) {
    const b = (document.body && document.body.innerText || '').replace(/\s+/g, ' ').slice(0, 160);
    return JSON.stringify({found: false, body: b});
  }
  el.scrollIntoView({block: 'center'});
  const r = el.getBoundingClientRect();
  const rewardedDiv = el.querySelector('[class*="rewarded"]');
  let btn = null;
  for (const b of el.querySelectorAll('button,[role="button"]')) {
    const br = b.getBoundingClientRect();
    if (br.width > 4 && br.height > 4) {
      btn = {text: (b.innerText || '').trim().slice(0, 16),
             x: br.left + br.width / 2, y: br.top + br.height / 2};
      break;
    }
  }
  return JSON.stringify({
    found: true,
    text: (el.innerText || '').replace(/\s+/g, ' ').slice(0, 60),
    rewarded: !!rewardedDiv,
    btn: btn,
    x: r.left + r.width / 2, y: r.top + r.height / 2
  });
})()
"""


class Doubao(Provider):
    key = "doubao"
    name = "豆包"
    exe = r"D:\Doubao\app\Doubao.exe"
    port = 25351
    proc_names = ("Doubao", "Doubao_proxy")
    main_proc = "Doubao"
    start_timeout = 150
    silent = True   # 启动后隐藏所有窗口（含 52×52 签到浮窗），不抢前台

    # ------------------------------------------------------------------
    def prepare(self, ctx):
        """启动前删掉旧的 DevToolsActivePort，否则可能读到上次的端口。"""
        try:
            if os.path.exists(DEVTOOLS_FILE):
                os.remove(DEVTOOLS_FILE)
                ctx.log("  已删除旧的 DevToolsActivePort")
        except Exception as e:
            ctx.log(f"  ! 删除 DevToolsActivePort 失败：{e}")

    def resolve_port(self, ctx):
        """固定端口优先；不行再读 DevToolsActivePort 第一行。"""
        deadline = time.time() + 90
        while time.time() < deadline:
            if cdp.wait_port(self.port, timeout=1):
                return self.port
            try:
                with open(DEVTOOLS_FILE, "r", encoding="utf-8", errors="replace") as f:
                    first = f.readline().strip()
                if first.isdigit() and int(first) > 0:
                    p = int(first)
                    if cdp.wait_port(p, timeout=2):
                        return p
            except Exception:
                pass
            time.sleep(1.5)
        return self.port

    # ------------------------------------------------------------------
    def _chat_target(self):
        for t in cdp.list_targets(self.port):
            if t.get("type") == "page" and "doubao-chat/chat" in (t.get("url") or ""):
                return t
        for t in cdp.list_targets(self.port):
            u = t.get("url") or ""
            if t.get("type") == "page" and "background" not in u and "new-tab" not in u:
                return t
        return None

    def _agent_target(self):
        for t in cdp.list_targets(self.port):
            if "agent-explore" in (t.get("url") or ""):
                return t
        return None

    def wait_ready(self, ctx):
        deadline = time.time() + self.start_timeout
        while time.time() < deadline:
            try:
                if self._chat_target():
                    return True
            except Exception:
                pass
            time.sleep(2)
        return False

    # ------------------------------------------------------------------
    def _poll_home(self, tgt, seconds=8, want=("btn", "bubble", "toast", "shownToday")):
        """反复探测首页，直到拿到想要的信息或超时。

        没签到的那天气泡 2~3 秒就出来；已经签过的日子首页什么都不会有，
        这里必然等满超时，所以超时不宜太长（原来 20 秒，全是白等）。
        """
        state = None
        deadline = time.time() + seconds
        while time.time() < deadline:
            try:
                with cdp.CDP.attach(tgt) as c:
                    state = c.eval_json(JS_HOME_STATE)
            except Exception:
                state = None
            if state and any(state.get(k) for k in want):
                break
            time.sleep(2)
        return state

    def _card_state(self, tgt, seconds=30):
        card = None
        deadline = time.time() + seconds
        while time.time() < deadline:
            try:
                with cdp.CDP.attach(tgt) as c:
                    card = c.eval_json(JS_SIGNIN_CARD)
            except Exception:
                card = None
            if card and card.get("found"):
                break
            time.sleep(2)
        return card

    def _open_agent_page(self, ctx, tgt):
        """走「账号按钮 → 免费用豆包工作」打开签到页。

        坑（2026-12-01 实测）：菜单不是立刻渲染出来的，固定等 2 秒偶尔会碰上
        还没出来就去找，报「菜单里没有免费用豆包工作」。这里改成轮询等待
        （最多 10 秒），失败再点一次账号按钮重来，最多 3 轮。
        """
        for attempt in range(3):
            if attempt:
                ctx.log(f"  菜单没出来，第 {attempt + 1} 次重试")
            with cdp.CDP.attach(tgt) as c:
                # 上一轮可能把菜单留下了，先按 Esc 收起来，避免点到别处
                if attempt:
                    try:
                        c.eval("document.body.click()")
                        time.sleep(0.8)
                    except Exception:
                        pass
                acc = c.eval_json(JS_ACCOUNT_BTN)
                if not acc.get("ok"):
                    ctx.log(f"  ! {acc.get('err')}")
                    time.sleep(1.5)
                    continue
                ctx.log(f"  点左下角账号按钮「{acc.get('text', '')[:24]}」")
                c.click(acc["x"], acc["y"])

                mi = None
                deadline = time.time() + 10
                while time.time() < deadline:
                    time.sleep(0.5)
                    try:
                        mi = c.eval_json(JS_MENU_ITEM)
                    except Exception:
                        mi = None
                    if mi and mi.get("ok"):
                        break
                if not mi or not mi.get("ok"):
                    time.sleep(1.0)
                    continue

                ctx.log("  点菜单「免费用豆包工作」")
                c.click(mi["x"], mi["y"])

            t = cdp.wait_target(self.port, "agent-explore", timeout=45)
            if t:
                return t
        return None

    # ------------------------------------------------------------------
    def run(self, ctx):
        res = CheckResult(self.key, self.name)

        tgt = self._chat_target()
        if not tgt:
            return res.fail("找不到豆包首页窗口（doubao-chat/chat）")
        ctx.log(f"  首页：{(tgt.get('url') or '')[:60]}")

        # ---------- 快路径：左下角签到气泡 ----------
        home = self._poll_home(tgt)
        if home is None:
            return res.fail("页面没有响应 JS 探测")

        if home.get("btn"):
            btn = home["btn"]
            ctx.log(f"  点首页气泡的「{btn.get('text')}」@({btn['x']:.0f},{btn['y']:.0f})")
            with cdp.CDP.attach(tgt) as c:
                c.click(btn["x"], btn["y"])
            after = None
            for _ in range(12):
                time.sleep(1.5)
                try:
                    with cdp.CDP.attach(tgt) as c:
                        after = c.eval_json(JS_HOME_STATE)
                except Exception:
                    after = None
                if not after:
                    continue
                if after.get("toast") in ("签到成功", "已签到"):
                    break
                if not after.get("btn") and not after.get("bubble"):
                    break
            after = after or {}
            if after.get("toast") in ("签到成功", "已签到"):
                return res.ok("signed", f"签到成功（页面提示：{after['toast']}）",
                              path="首页气泡", toast=after["toast"])
            if not after.get("btn") and not after.get("bubble"):
                return res.ok("signed", "签到成功（首页签到气泡已消失）", path="首页气泡")

        # ---------- 权威路径：进 agent-explore 看「每日签到」卡片 ----------
        ctx.log("  首页没有可点的签到气泡，改走「账号菜单 → 免费用豆包工作」核对")
        agent = self._agent_target() or self._open_agent_page(ctx, tgt)
        if not agent:
            if home.get("shownToday"):
                return res.ok("already",
                              f"今天已经签过（本地记录：气泡今天 {home.get('shownAt')} 已展示过）",
                              path="本地记录")
            return res.fail("打不开签到页（免费用豆包工作）", home=home)

        ctx.log(f"  签到页：{(agent.get('url') or '')[:70]}")
        card = self._card_state(agent)
        if not card or not card.get("found"):
            if home.get("shownToday"):
                return res.ok("already",
                              f"今天已经签过（本地记录：气泡今天 {home.get('shownAt')} 已展示过）",
                              path="本地记录")
            return res.fail("签到页里找不到「每日签到」卡片", card=card)

        ctx.log(f"  卡片：{card.get('text')}（已签={card.get('rewarded')}）")

        if card.get("rewarded"):
            return res.ok("already", f"今天已经签过（卡片已打勾：{card.get('text')}）",
                          path="签到卡片")

        # 未签：点按钮，没按钮就点卡片
        target = card.get("btn") or {"x": card["x"], "y": card["y"], "text": "卡片"}
        ctx.log(f"  点「{target.get('text')}」@({target['x']:.0f},{target['y']:.0f})")
        with cdp.CDP.attach(agent) as c:
            c.click(target["x"], target["y"])

        after = None
        for _ in range(12):
            time.sleep(1.5)
            after = self._card_state(agent, seconds=8)
            if after and after.get("rewarded"):
                break

        if after and after.get("rewarded"):
            return res.ok("signed", f"签到成功（卡片变为已打勾：{after.get('text')}）",
                          path="签到卡片")
        return res.fail("点了签到卡片但没有变成已签", before=card.get("text"),
                        after=(after or {}).get("text"))


PROVIDER = Doubao()
