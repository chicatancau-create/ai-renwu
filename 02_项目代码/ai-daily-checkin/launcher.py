# -*- coding: utf-8 -*-
"""三款 AI 客户端的启动与收尾

注意事项（都是踩过的坑）：
  * 启动前必须清掉 ELECTRON_RUN_AS_NODE，否则 Electron 客户端会当成 Node 跑，
    带参数直接 bad option 退出，表现为「双击没反应」。
  * 关闭时按进程名杀，并核对杀干净，不要留后台进程占内存。
"""

import os
import shutil
import subprocess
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


def _wait_gone(names, wait):
    deadline = time.time() + wait
    while time.time() < deadline:
        if not is_running(names):
            return True
        time.sleep(0.4)
    return not is_running(names)


def kill(names, wait=8.0, exe_dir=""):
    """杀掉指定进程名，返回 (杀掉的PID列表, 是否彻底没了)。

    两步走：
      1. 先按进程名 taskkill /T /F（连带子进程树）—— 大多数情况这一步就干净了；
      2. **只有第 1 步没杀干净**、而且给了 exe_dir 时，才按 exe 所在目录反查
         残留进程补杀两轮。起 PowerShell 按路径扫一次要好几秒，所以不常态跑；
         它的价值是兜住「进程名不在 names 里」或「杀完又自己拉起来」的子进程。
    """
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
        killed, ok = kill(provider.proc_names, exe_dir=os.path.dirname(provider.exe))
        log(f"  已关闭旧实例 {len(killed)} 个进程（彻底={ok}）")
        if not ok:
            log("  ! 旧实例没关干净，可能拿不到调试端口")
        time.sleep(1.5)

    cmd = [provider.exe] + list(provider.debug_args)
    try:
        p = subprocess.Popen(
            cmd,
            cwd=os.path.dirname(provider.exe) or None,
            env=sanitize_env(),
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
        )
    except Exception as e:
        log(f"  ! 启动失败：{e}")
        return None

    log(f"  已启动 {os.path.basename(provider.exe)} (PID {p.pid}, 端口 {provider.port})")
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
