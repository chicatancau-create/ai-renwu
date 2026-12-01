# -*- coding: utf-8 -*-
"""签到目标基类

想新增一个产品：在 providers/ 目录下新建一个 .py，写一个继承 Provider 的类，
在文件末尾写 `PROVIDER = 你的类()`。程序会自动发现，不需要改任何其它文件。

各字段含义见注释，最简实现只需要填 5 项 + 实现 run()。
"""

import time


class CheckResult:
    """一次签到的结果。status 取值：
       signed  —— 本次真的签到了
       already —— 今天已经签过，没重复签
       skipped —— 配置里关掉了 / 不满足条件
       failed  —— 出错
    """

    def __init__(self, key, name):
        self.key = key
        self.name = name
        self.status = "failed"
        self.detail = ""
        self.evidence = {}

    def ok(self, status_, detail, **evidence):
        self.status = status_
        self.detail = detail
        self.evidence.update(evidence)
        return self

    def fail(self, detail, **evidence):
        self.status = "failed"
        self.detail = detail
        self.evidence.update(evidence)
        return self

    def __repr__(self):
        return f"<{self.name} {self.status}: {self.detail}>"


class Ctx:
    """跑一个 provider 时传进去的上下文。"""

    def __init__(self, provider, logger=None, dry_run=False):
        self.provider = provider
        self.port = provider.port
        self.dry_run = dry_run
        self._logger = logger

    def log(self, msg):
        if self._logger:
            self._logger(msg)
        else:
            print(msg, flush=True)

    def cdp(self, *substrings, prefer_type=None, timeout=30.0):
        """连上页面返回 CDP 对象（调用方负责 close），找不到返回 None。

        给了 substrings 就按 url/title 片段找；没给就用第一个 page/webview 目标。
        """
        import cdp as cdp_mod

        def _find():
            if substrings:
                return cdp_mod.find_target(self.port, *substrings, prefer_type=prefer_type)
            ts = cdp_mod.list_targets(self.port)
            for t in ts:
                if t.get("type") in ("page", "webview"):
                    return t
            return ts[0] if ts else None

        t = _find()
        if not t:
            deadline = time.time() + timeout
            while time.time() < deadline and not t:
                time.sleep(0.5)
                t = _find()
        if not t:
            return None
        return cdp_mod.CDP.attach(t)


class Provider:
    # ---- 必填 ----------------------------------------------------------
    key = "base"            # 唯一标识，用于配置与日志文件名，英文小写
    name = "基类"           # 中文显示名
    exe = ""                # 主程序绝对路径
    port = 9222             # 调试端口，每个产品要不一样
    proc_names = ()         # 进程名（不带 .exe），用于判断是否已在运行 / 收尾关闭
    main_proc = ""          # 主窗口进程名；留空则用 proc_names[0]。
                            # 用途：像 Qoder 那样有常驻子进程的产品，别被孤儿进程误判成「正在运行」

    # ---- 可选 ----------------------------------------------------------
    args = ()               # 额外启动参数（调试端口等会自动补，不用写）
    start_timeout = 120     # 等程序起来 + 页面就绪的总超时（秒）
    keep_alive = False      # True = 签到后即使是我启动的也不关
    enabled = True          # 默认是否参与，config.json 里可以覆盖
    silent = False          # True = 启动后立刻隐藏它的窗口（不抢前台、不弹浏览器壳子）

    # ---- 可选钩子（不实现也行） ----------------------------------------
    _port_locked = False    # 内部标记：resolve_port 已经定过端口，别再覆盖

    def prepare(self, ctx):
        """启动之前的准备工作（清旧状态文件之类）。默认什么都不做。"""
        return None

    def resolve_port(self, ctx):
        """账号/端口不是固定值时，在这里解析真实调试端口并返回整数。"""
        return self.port

    # ---- 必须实现 ------------------------------------------------------
    def wait_ready(self, ctx):
        """等客户端界面真正可用。返回 True 表示就绪，False 超时。"""
        raise NotImplementedError

    def run(self, ctx):
        """执行签到，返回 CheckResult。ctx.port 是调试端口，ctx.cdp(...) 用来连目标。"""
        raise NotImplementedError

    # ---- 一般不用改 ----------------------------------------------------
    @property
    def debug_args(self):
        base = ("--remote-debugging-port=%d" % self.port, "--remote-allow-origins=*")
        return tuple(base) + tuple(self.args)

    # ---- 进程判断 ------------------------------------------------------
    @property
    def alive_check(self):
        """只关心「主窗口还在不在」，孤儿子进程不算。"""
        m = getattr(self, "main_proc", "") or (self.proc_names[0] if self.proc_names else "")
        return (m,) if m else tuple(self.proc_names)

    def __repr__(self):
        return f"<Provider {self.key}>"
