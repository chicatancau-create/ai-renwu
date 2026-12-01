# -*- coding: utf-8 -*-
"""三款 AI 客户端的启动与收尾

注意事项（都是踩过的坑）：
  * 启动前必须清掉 ELECTRON_RUN_AS_NODE，否则 Electron 客户端会当成 Node 跑，
    带参数直接 bad option 退出，表现为「双击没反应」。
  * 关闭时按进程名杀，并核对杀干净，不要留后台进程占内存。
"""

import ctypes
import ctypes.wintypes
import os
import shutil
import subprocess
import threading
import time

import cdp


def sanitize_env(env=None):
    """返回一个移除了 ELECTRON_RUN_AS_NODE 的环境变量副本。"""
    e = dict(env or os.environ)
    e.pop("ELECTRON_RUN_AS_NODE", None)
    # Windows 上不弹黑框
    return e


def _run(cmd, timeout=30):
    """跑一个系统命令，返回 (返回码, 输出文本)。

    中文 Windows 的 tasklist/taskkill 输出是 GBK，直接 text=True 会 UTF-8 解码爆炸，
    所以这里自己收 bytes 再按 locale 猜编码。
    """
    try:
        p = subprocess.run(
            cmd, capture_output=True, timeout=timeout,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
        )
    except Exception:
        return -1, ""
    raw = (p.stdout or b"") + (p.stderr or b"")
    for enc in ("utf-8", "gbk", "mbcs", "latin-1"):
        try:
            return p.returncode, raw.decode(enc)
        except Exception:
            continue
    return p.returncode, raw.decode("utf-8", "replace")


def list_pids(names):
    """按进程名（不带 .exe）列出 PID。"""
    pids = []
    for n in names:
        if not n:
            continue
        rc, out = _run(["tasklist", "/FI", f"IMAGENAME eq {n}.exe", "/FO", "CSV", "/NH"])
        if rc != 0:
            continue
        for line in out.splitlines():
            line = line.strip()
            if not line.startswith('"'):
                continue
            parts = [p.strip('"') for p in line.split('","')]
            if len(parts) >= 2 and parts[1].isdigit():
                pids.append(int(parts[1]))
    return pids


PS_LIST_BY_PATH = (
    "$p='{0}';"
    "Get-CimInstance Win32_Process -Filter \"Name like '%.exe'\" |"
    " Where-Object {{ $_.ExecutablePath -and $_.ExecutablePath -like $p }} |"
    " ForEach-Object {{ $_.ProcessId }}"
)


def list_pids_by_path(dir_prefix):
    """按可执行文件所在目录反查 PID。

    tasklist 只能按进程名筛，Electron 客户端常常从同一目录拉出好几个不同
    进程名的子进程（还可能是自动重启的），光按名字杀会漏。这里用
    Win32_Process 的 ExecutablePath 兜底扫一遍。没权限读路径的进程会返回
    空 ExecutablePath，自然被跳过 —— 那只可能是别人的进程，不该杀。
    """
    if not dir_prefix:
        return []
    script = PS_LIST_BY_PATH.format(dir_prefix.replace("'", "''") + "*")
    rc, out = _run(["powershell", "-NoProfile", "-NonInteractive",
                    "-ExecutionPolicy", "Bypass", "-Command", script], timeout=30)
    if rc != 0:
        return []
    pids = []
    for line in out.splitlines():
        line = line.strip()
        if line.isdigit():
            pids.append(int(line))
    return pids


def is_running(names):
    return bool(list_pids(names))


def _kill_pids(pids):
    for pid in pids:
        _run(["taskkill", "/PID", str(pid), "/T", "/F"], timeout=20)


# --------------------------------------------------------------------------
# 静默：把窗口藏起来（不抢前台）
# --------------------------------------------------------------------------

_user32 = ctypes.windll.user32 if os.name == "nt" else None
_kernel32 = ctypes.windll.kernel32 if os.name == "nt" else None
EnumWindowsProc = ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)

PROCESS_QUERY_LIMITED_INFORMATION = 0x1000
SW_HIDE = 0
SWP_NOSIZE = 0x0001
SWP_NOZORDER = 0x0004
SWP_NOACTIVATE = 0x0010
OFFSCREEN = -32000


def _pid_image(pid):
    """取进程的可执行文件全路径，取不到返回空串。"""
    if not _kernel32:
        return ""
    h = _kernel32.OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, int(pid))
    if not h:
        return ""
    try:
        buf = ctypes.create_unicode_buffer(1024)
        size = ctypes.c_ulong(1024)
        if _kernel32.QueryFullProcessImageNameW(h, 0, buf, ctypes.byref(size)):
            return buf.value
        return ""
    finally:
        _kernel32.CloseHandle(h)


def list_visible_windows():
    """[(hwnd, pid)]：当前所有可见的顶层窗口。"""
    out = []

    def _cb(hwnd, _lparam):
        if _user32.IsWindowVisible(hwnd):
            pid = ctypes.c_ulong(0)
            _user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
            out.append((int(hwnd), int(pid.value)))
        return True

    _user32.EnumWindows(EnumWindowsProc(_cb), 0)
    return out


def _win_rect(hwnd):
    try:
        r = ctypes.wintypes.RECT()
        _user32.GetWindowRect(hwnd, ctypes.byref(r))
        return r.left, r.top, r.right - r.left, r.bottom - r.top
    except Exception:
        return 0, 0, 0, 0


def hide_windows_once(exe_dir, done=None):
    """把 exe_dir 目录下进程的可见顶层窗口藏起来，返回本次新处理的个数。

    坑（2026-12-01 实测）：豆包是「AI 助手 + Chromium 浏览器」二合一，启动后
    除了主窗口，还会冒出一个 52×52 的签到悬浮气泡（WS_POPUP）。
      * 只隐藏标题为「豆包」的那个窗口不够，浮窗照样在屏幕右下角；
      * **浮窗不能用 ShowWindow(SW_HIDE)**——程序发现它被隐藏会立刻再显示，
        实测形成「隐藏→重现」每 2 秒一次的闪烁，比不藏还难受；
      * 正确做法：主窗口 SW_HIDE，**小浮窗用 SetWindowPos 挪到屏幕外**，
        实测挪走后程序不会把它挪回来，也不会闪。

    done 是已处理过的 hwnd 集合，传进来就只处理新出现的窗口（避免日志刷屏）。
    """
    if not _user32 or not exe_dir:
        return 0
    prefix = os.path.normcase(os.path.abspath(exe_dir)) + os.sep
    handled = 0
    for hwnd, pid in list_visible_windows():
        if done is not None and hwnd in done:
            continue
        img = _pid_image(pid)
        if not img or not os.path.normcase(img).startswith(prefix):
            continue
        left, top, w, _h = _win_rect(hwnd)
        if w and w < 200:
            if left <= OFFSCREEN + 8 and top <= OFFSCREEN + 8:
                continue          # 已经在屏幕外了，不用管
            # 小浮窗：挪到屏幕外（不隐藏，避免被程序反复弹回来）
            _user32.SetWindowPos(hwnd, 0, OFFSCREEN, OFFSCREEN, 0, 0,
                                 SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE)
        else:
            _user32.ShowWindow(hwnd, SW_HIDE)
        if done is not None:
            done.add(hwnd)
        handled += 1
    return handled


class WindowHider:
    """后台线程：持续把某个目录下进程新冒出来的可见窗口藏起来。

    客户端启动后窗口是陆陆续续冒出来的（浮窗会晚几秒），只隐藏一次会漏，
    所以用轮询；已处理过的窗口记在集合里，不会重复折腾、不会刷日志。
    stop() 之后就交还控制权，不再改动窗口。
    """

    def __init__(self, exe_dir, interval=0.2, log=None):
        self.exe_dir = exe_dir
        self.interval = interval
        self.log = log
        self._stop = threading.Event()
        self._thread = None
        self._done = set()
        self.total = 0

    def start(self):
        if not _user32:
            return self
        self._thread = threading.Thread(target=self._loop, daemon=True)
        self._thread.start()
        return self

    def _loop(self):
        while not self._stop.is_set():
            try:
                n = hide_windows_once(self.exe_dir, self._done)
                if n:
                    self.total += n
                    if self.log:
                        self.log(f"  已收起 {n} 个窗口（累计 {self.total}）")
            except Exception:
                pass
            self._stop.wait(self.interval)

    def stop(self):
        self._stop.set()
        if self._thread:
            self._thread.join(timeout=2)
        return self.total


def graceful_close(port, log=None):
    """让 Chromium 内核自己优雅退出（写 exit_type=Normal）。

    坑（2026-12-01 实测）：豆包是 Chromium 壳，被 taskkill /F 硬杀会把
    User Data/Default/Preferences 里的 profile.exit_type 写成 "Crashed"，
    下次启动就会弹「要恢复页面吗？」并额外打开一个浏览器窗口。
    在 taskkill 之前先发一条 Browser.close，exit_type 会被写成 "Normal"，
    再硬杀就不会留下崩溃痕迹。
    """
    try:
        cdp.browser_call(port, "Browser.close", {}, timeout=10)
        if log:
            log("  已发出优雅关闭指令（Browser.close）")
        return True
    except Exception:
        return False


def _wait_gone(names, wait):
    deadline = time.time() + wait
    while time.time() < deadline:
        if not is_running(names):
            return True
        time.sleep(0.4)
    return not is_running(names)


def kill(names, wait=8.0, exe_dir="", port=None, log=None):
    """杀掉指定进程名，返回 (杀掉的PID列表, 是否彻底没了)。

    三步走：
      0. 给了 port 且端口还开着 → 先发 Browser.close 优雅退出，把
         exit_type 写成 Normal。等 2 秒让进程自己退，退不掉再往下杀；
      1. 按进程名 taskkill /T /F（连带子进程树）—— 大多数情况这一步就干净了；
      2. **只有第 1 步没杀干净**、而且给了 exe_dir 时，才按 exe 所在目录反查
         残留进程补杀两轮。起 PowerShell 按路径扫一次要好几秒，所以不常态跑；
         它的价值是兜住「进程名不在 names 里」或「杀完又自己拉起来」的子进程。
    """
    if port:
        graceful_close(port, log=log)
        if _wait_gone(names, 3.0):
            return list_pids(names), True

    pids = list_pids(names)
    if pids:
        _kill_pids(pids)
        if _wait_gone(names, wait):
            return pids, True
    elif not exe_dir:
        return pids, True

    if not exe_dir:
        return pids, False

    for _ in range(2):
        time.sleep(0.6)
        extra = [p for p in list_pids_by_path(exe_dir) if p not in pids]
        if not extra:
            break
        pids += extra
        _kill_pids(extra)

    if not names:
        return pids, True
    return pids, _wait_gone(names, wait)


def launch(provider, log=print):
    """启动一个 provider 的客户端，并把调试端口带进去。返回 subprocess.Popen 或 None。"""
    if not provider.exe or not os.path.exists(provider.exe):
        log(f"  ! 找不到程序：{provider.exe}")
        return None

    # 已在运行就先关掉——带着旧端口跑着的话，新端口不会生效
    if is_running(provider.proc_names):
        killed, ok = kill(provider.proc_names, exe_dir=os.path.dirname(provider.exe),
                          port=provider.port, log=log)
        log(f"  已关闭旧实例 {len(killed)} 个进程（彻底={ok}）")
        if not ok:
            log("  ! 旧实例没关干净，可能拿不到调试端口")
        time.sleep(1.5)

    cmd = [provider.exe] + list(provider.debug_args)
    silent = getattr(provider, "silent", False)
    startupinfo = None
    if silent and _user32:
        # 让进程一出生就是隐藏的，压掉主窗口那一下闪现（实测从 150ms 降到 0）
        startupinfo = subprocess.STARTUPINFO()
        startupinfo.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startupinfo.wShowWindow = SW_HIDE
    try:
        p = subprocess.Popen(
            cmd,
            cwd=os.path.dirname(provider.exe) or None,
            env=sanitize_env(),
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
            startupinfo=startupinfo,
        )
    except Exception as e:
        log(f"  ! 启动失败：{e}")
        return None

    log(f"  已启动 {os.path.basename(provider.exe)} (PID {p.pid}, 端口 {provider.port})")

    # 静默：把窗口藏起来，不抢前台。
    # 只对声明了 silent=True 的产品做，其它产品（用户可能要看着用的）不动。
    if silent:
        p.hider = WindowHider(os.path.dirname(provider.exe), interval=0.02, log=log).start()
        log("  已进入静默模式（窗口一律不出现在前台）")
    return p


def wait_devtools(provider, timeout=None, log=print):
    """等调试端口出来。"""
    timeout = timeout or provider.start_timeout
    ok = cdp.wait_port(provider.port, timeout=timeout)
    if not ok:
        log(f"  ! 端口 {provider.port} 在 {timeout} 秒内没起来")
    return ok


def first_run_hint():
    """首次使用提示：调试端口需要客户端完全退出后由脚本拉起才生效。"""
    return (
        "如果一直卡在「端口没起来」，请确认该客户端没有以开机自启/托盘方式常驻，"
        "脚本会自己关掉旧实例再启动。"
    )
