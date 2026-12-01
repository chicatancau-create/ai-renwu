# -*- coding: utf-8 -*-
"""极简 CDP 客户端（纯标准库，不需要 websockets / requests）

本机没装 websockets，为了避免"换个 Python 就跑不起来"，这里用 socket 手写
WebSocket 客户端 + Chrome DevTools Protocol 的最小封装。

只用得到三件事：
  1. 列端口上的调试目标        -> http_endpoint()
  2. 连上某个目标的 ws         -> CDP(...)
  3. 发一条 CDP 命令拿结果     -> CDP.call(method, params)
"""

import base64
import json
import os
import socket
import struct
import time
import urllib.request
from urllib.parse import urlparse


# --------------------------------------------------------------------------
# HTTP 端点（CDP 自带的 /json/* 接口）
# --------------------------------------------------------------------------

def http_json(port, path, timeout=10):
    """读 http://127.0.0.1:<port><path> 并解析 JSON。"""
    url = f"http://127.0.0.1:{int(port)}{path}"
    with urllib.request.urlopen(url, timeout=timeout) as r:
        return json.loads(r.read().decode("utf-8", "replace"))


def wait_port(port, timeout=60.0, interval=0.4):
    """等某个端口上的 CDP 服务真的应答。返回 True/False。"""
    deadline = time.time() + timeout
    while time.time() < deadline:
        try:
            http_json(port, "/json/version", timeout=2)
            return True
        except Exception:
            time.sleep(interval)
    return False


def list_targets(port, timeout=10):
    """列出所有调试目标。"""
    try:
        return http_json(port, "/json/list", timeout=timeout)
    except Exception:
        return []


def find_target(port, *substrings, prefer_type=None):
    """按 url/title 里包含的片段找目标，命中返回目标 dict，否则 None。"""
    for t in list_targets(port):
        if prefer_type and t.get("type") != prefer_type:
            continue
        blob = (t.get("url") or "") + " " + (t.get("title") or "")
        if all(s.lower() in blob.lower() for s in substrings):
            return t
    return None


def wait_target(port, *substrings, timeout=45.0, prefer_type=None, interval=0.5):
    """轮询等待某个目标出现（弹窗/iframe 打开需要时间）。"""
    deadline = time.time() + timeout
    while time.time() < deadline:
        t = find_target(port, *substrings, prefer_type=prefer_type)
        if t:
            return t
        time.sleep(interval)
    return None


# --------------------------------------------------------------------------
# WebSocket（RFC 6455 客户端最小实现）
# --------------------------------------------------------------------------

class _WebSocket:
    def __init__(self, url, timeout=60):
        u = urlparse(url)
        host = u.hostname or "127.0.0.1"
        port = u.port or 80
        path = u.path or "/"
        if u.query:
            path += "?" + u.query

        self.sock = socket.create_connection((host, port), timeout=timeout)
        self.sock.settimeout(timeout)

        key = base64.b64encode(os.urandom(16)).decode()
        req = (
            f"GET {path} HTTP/1.1\r\n"
            f"Host: {host}:{port}\r\n"
            "Upgrade: websocket\r\n"
            "Connection: Upgrade\r\n"
            f"Sec-WebSocket-Key: {key}\r\n"
            "Sec-WebSocket-Version: 13\r\n"
            "\r\n"
        )
        self.sock.sendall(req.encode())

        self.buf = b""
        while b"\r\n\r\n" not in self.buf:
            chunk = self.sock.recv(65536)
            if not chunk:
                raise IOError("WebSocket 握手时连接被关闭")
            self.buf += chunk

        head, self.buf = self.buf.split(b"\r\n\r\n", 1)
        status_line = head.split(b"\r\n")[0].decode("latin-1")
        if "101" not in status_line:
            raise IOError("WebSocket 握手失败: " + status_line)

    # -- 内部 ---------------------------------------------------------------
    def _read_exact(self, n):
        while len(self.buf) < n:
            chunk = self.sock.recv(65536)
            if not chunk:
                raise IOError("WebSocket 连接已关闭")
            self.buf += chunk
        out, self.buf = self.buf[:n], self.buf[n:]
        return out

    def _read_frame(self):
        hdr = self._read_exact(2)
        b1, b2 = hdr[0], hdr[1]
        fin = bool(b1 & 0x80)
        opcode = b1 & 0x0F
        masked = bool(b2 & 0x80)
        length = b2 & 0x7F
        if length == 126:
            length = struct.unpack("!H", self._read_exact(2))[0]
        elif length == 127:
            length = struct.unpack("!Q", self._read_exact(8))[0]
        mask = self._read_exact(4) if masked else None
        payload = self._read_exact(length)
        if mask:
            payload = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
        return fin, opcode, payload

    def _send_frame(self, opcode, payload):
        header = bytearray([0x80 | opcode])
        n = len(payload)
        if n < 126:
            header.append(0x80 | n)
        elif n < 65536:
            header.append(0x80 | 126)
            header += struct.pack("!H", n)
        else:
            header.append(0x80 | 127)
            header += struct.pack("!Q", n)
        mask = os.urandom(4)
        masked = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
        self.sock.sendall(bytes(header) + mask + masked)

    # -- 对外 ---------------------------------------------------------------
    def send_text(self, text):
        self._send_frame(0x1, text.encode("utf-8"))

    def recv_text(self):
        """收一整条文本消息（自动处理分片与 ping）。"""
        chunks = []
        while True:
            fin, opcode, payload = self._read_frame()
            if opcode == 0x9:  # ping -> pong
                self._send_frame(0xA, payload)
                continue
            if opcode == 0x8:  # close
                raise IOError("WebSocket 收到关闭帧")
            if opcode == 0xA:  # pong
                continue
            chunks.append(payload)
            if fin:
                return b"".join(chunks).decode("utf-8", "replace")

    def close(self):
        try:
            self._send_frame(0x8, b"")
        except Exception:
            pass
        try:
            self.sock.close()
        except Exception:
            pass


# --------------------------------------------------------------------------
# CDP 封装
# --------------------------------------------------------------------------

class CDP:
    """连到一个调试目标，call() 发命令。支持当作上下文管理器用。"""

    def __init__(self, ws_url, timeout=90):
        self.ws = _WebSocket(ws_url, timeout=timeout)
        self._id = 0
        self.timeout = timeout
        self.browser_target = None   # 浏览器级连接时记下版本信息

    @classmethod
    def attach(cls, target, timeout=90):
        """target 是 /json/list 里的一项。"""
        return cls(target["webSocketDebuggerUrl"], timeout=timeout)

    @classmethod
    def attach_browser(cls, port, timeout=90):
        """连浏览器级 ws（可以做 Target.createTarget 这类全局操作）。"""
        ver = http_json(port, "/json/version")
        return cls(ver["webSocketDebuggerUrl"], timeout=timeout)

    def call(self, method, params=None):
        self._id += 1
        mid = self._id
        self.ws.send_text(json.dumps({"id": mid, "method": method, "params": params or {}}))
        while True:
            msg = json.loads(self.ws.recv_text())
            if msg.get("id") == mid:
                if "error" in msg:
                    raise RuntimeError(f"{method} 失败: {msg['error']}")
                return msg.get("result", {})

    # -- 鼠标 -------------------------------------------------------------
    def click(self, x, y, button="left", clicks=1):
        """在 CSS 像素坐标点一下（注意：不是截图里的设备像素）。"""
        for _ in range(clicks):
            self.call("Input.dispatchMouseEvent", {
                "type": "mouseMoved", "x": x, "y": y, "button": "none", "buttons": 0,
            })
            time.sleep(0.05)
            self.call("Input.dispatchMouseEvent", {
                "type": "mousePressed", "x": x, "y": y, "button": button,
                "buttons": 1, "clickCount": 1,
            })
            time.sleep(0.08)
            self.call("Input.dispatchMouseEvent", {
                "type": "mouseReleased", "x": x, "y": y, "button": button,
                "buttons": 0, "clickCount": 1,
            })
            time.sleep(0.15)

    def click_element(self, selector_or_js):
        """执行一段 JS 找到元素并派发真实的鼠标事件（比 el.click() 更靠近真人操作）。

        selector_or_js 可以是 CSS 选择器，也可以是返回元素的 JS 表达式。
        """
        js = selector_or_js
        if not js.lstrip().startswith(("document", "(")):
            js = f"document.querySelector({json.dumps(selector_or_js)})"
        expr = f"""
        (() => {{
          const el = {js};
          if (!el) return null;
          el.scrollIntoView({{block: 'center'}});
          const r = el.getBoundingClientRect();
          return JSON.stringify({{x: r.left + r.width / 2, y: r.top + r.height / 2,
                                  w: r.width, h: r.height, text: (el.innerText || '').slice(0, 60)}});
        }})()
        """
        raw = self.eval(expr)
        if not raw:
            return False
        info = json.loads(raw)
        if info["w"] <= 0 or info["h"] <= 0:
            return False
        self.click(info["x"], info["y"])
        return info

    # -- 常用快捷方法 -------------------------------------------------------
    def eval(self, expression, await_promise=True, by_value=True):
        r = self.call("Runtime.evaluate", {
            "expression": expression,
            "returnByValue": by_value,
            "awaitPromise": await_promise,
        })
        res = r.get("result", {})
        if res.get("subtype") == "error" or r.get("exceptionDetails"):
            det = r.get("exceptionDetails", {})
            raise RuntimeError("JS 执行出错: " + json.dumps(det, ensure_ascii=False)[:600])
        return res.get("value")

    def eval_json(self, expression):
        """让 JS 返回 JSON 字符串，这里解析成对象。"""
        raw = self.eval(expression)
        if raw is None:
            return None
        if isinstance(raw, (dict, list)):
            return raw
        return json.loads(raw)

    def screenshot(self, path):
        r = self.call("Page.captureScreenshot", {"format": "png"})
        with open(path, "wb") as f:
            f.write(base64.b64decode(r["data"]))
        return path

    def close(self):
        self.ws.close()

    def __enter__(self):
        return self

    def __exit__(self, *a):
        self.close()


# --------------------------------------------------------------------------
# 浏览器级操作（新建/关闭标签页）
# --------------------------------------------------------------------------

def browser_call(port, method, params=None, timeout=30):
    """连浏览器级 ws 执行一条命令后断开。用于 Target.createTarget / closeTarget。"""
    ver = http_json(port, "/json/version", timeout=timeout)
    c = CDP(ver["webSocketDebuggerUrl"], timeout=timeout)
    try:
        return c.call(method, params)
    finally:
        c.close()


def new_tab(port, url):
    """新开一个标签页，返回 targetId。"""
    return browser_call(port, "Target.createTarget", {"url": url}).get("targetId")


def close_tab(port, target_id):
    try:
        browser_call(port, "Target.closeTarget", {"targetId": target_id}, timeout=15)
    except Exception:
        pass


def wait_js(port, target, expression, timeout=45.0, interval=1.0, want_truthy=True):
    """反复在目标里跑一段 JS，直到返回真值或超时。返回最后一次的值。"""
    deadline = time.time() + timeout
    last = None
    while time.time() < deadline:
        try:
            with CDP.attach(target) as c:
                last = c.eval(expression)
            if (bool(last) if want_truthy else not bool(last)):
                return last
        except Exception:
            pass
        time.sleep(interval)
    return last
