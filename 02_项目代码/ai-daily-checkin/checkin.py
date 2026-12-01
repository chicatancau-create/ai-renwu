# -*- coding: utf-8 -*-
"""每日签到主程序

用法（双击同目录的「一键签到.bat」也行）：
    python checkin.py                # 签所有开着的产品
    python checkin.py --list         # 只列出有哪些产品
    python checkin.py --only doubao  # 只签某一个
    python checkin.py --dry-run      # 只检查，不真签
    python checkin.py --keep-open    # 签完不关客户端

设计要点：
  * 每个产品是 providers/ 下的一个 .py，加产品不用改这个文件。
  * 只关「我自己启动的、且本来没开着的」客户端，不碰用户自己开着的。
  * 全部记录写 logs/日期.log，结果写 报告_日期.md。
"""

import argparse
import io
import json
import os
import sys
import time
import traceback
from datetime import datetime

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import cdp
import launcher
import providers
from providers.base import Ctx

HERE = os.path.dirname(os.path.abspath(__file__))
LOG_DIR = os.path.join(HERE, "logs")
CONFIG = os.path.join(HERE, "config.json")

STATUS_ICON = {
    "signed": "✅ 已签到",
    "already": "☑️ 今天签过了",
    "skipped": "⏭️ 跳过",
    "failed": "❌ 失败",
}


# --------------------------------------------------------------------------
# 小工具
# --------------------------------------------------------------------------

def load_config():
    if not os.path.exists(CONFIG):
        return {}
    try:
        with open(CONFIG, "r", encoding="utf-8-sig") as f:
            return json.load(f)
    except Exception as e:
        print(f"[警告] config.json 读取失败（{e}），按默认跑")
        return {}


class Logger:
    def __init__(self):
        os.makedirs(LOG_DIR, exist_ok=True)
        self.path = os.path.join(LOG_DIR, datetime.now().strftime("%Y-%m-%d") + ".log")
        self.lines = []

    def __call__(self, msg):
        ts = datetime.now().strftime("%H:%M:%S")
        line = f"[{ts}] {msg}"
        print(line, flush=True)
        self.lines.append(line)

    def save(self):
        try:
            with open(self.path, "a", encoding="utf-8") as f:
                f.write("\n".join(self.lines) + "\n")
        except Exception:
            pass


# --------------------------------------------------------------------------
# 单个产品跑一遍
# --------------------------------------------------------------------------

def run_one(p, conf, log, dry_run=False):
    from providers.base import CheckResult

    name = p.name
    log("")
    log(f"===== {name} =====")

    if not conf.get("enabled", getattr(p, "enabled", True)):
        r = CheckResult(p.key, name)
        r.ok("skipped", "config.json 里关掉了")
        log(f"  跳过：{r.detail}")
        return r

    # 配置里可以覆盖端口和程序路径（端口覆盖要记下来，不然 resolve_port 会把它冲掉）
    port_from_conf = bool(conf.get("port"))
    if port_from_conf:
        p.port = int(conf["port"])
    if conf.get("exe"):
        p.exe = conf["exe"]

    was_running = launcher.is_running(p.alive_check)
    log(f"  启动前状态：{'正在运行' if was_running else '未运行'}")

    launched = False
    if not was_running:
        if not os.path.exists(p.exe):
            r = CheckResult(p.key, name)
            r.fail(f"找不到程序：{p.exe}")
            log("  " + r.detail)
            return r
        # 有些产品启动前要先清状态（豆包要删旧的 DevToolsActivePort，不然读到旧端口）
        p.prepare(Ctx(p, log))
        log(f"  启动 {os.path.basename(p.exe)}")
        popen = launcher.launch(p, log=log)
        if not popen:
            r = CheckResult(p.key, name)
            r.fail("启动失败")
            return r
        launched = True

    r = None
    try:
        ctx = Ctx(p, log, dry_run=dry_run)

        if not cdp.wait_port(p.port, timeout=p.start_timeout):
            # 固定端口没起来时，给随机端口的产品一次机会（读 DevToolsActivePort）
            if not port_from_conf:
                resolved = p.resolve_port(ctx)
                if resolved and resolved != p.port and cdp.wait_port(resolved, timeout=5):
                    log(f"  改用调试端口：{resolved}")
                    p.port = int(resolved)

        if not cdp.wait_port(p.port, timeout=5):
            r = CheckResult(p.key, name)
            r.fail(f"调试端口 {p.port} 在 {p.start_timeout} 秒内没起来",
                   hint=launcher.first_run_hint())
            log("  " + r.detail)
            return r

        log("  等界面就绪…")
        if not p.wait_ready(ctx):
            r = CheckResult(p.key, name)
            r.fail("界面在超时时间内没就绪")
            log("  " + r.detail)
            return r

        log("  开始签到")
        r = p.run(ctx)

    except Exception as e:
        r = CheckResult(p.key, name)
        r.fail(f"异常：{e}")
        log("  ! 异常：\n" + traceback.format_exc())
    finally:
        # 静默线程先停掉，避免它和后面的关闭动作抢窗口
        hider = getattr(popen, "hider", None) if launched else None
        if hider:
            try:
                hider.stop()
            except Exception:
                pass
        # 只关「我启动的」，用户自己开着的不动
        if launched and not getattr(p, "keep_alive", False) and not conf.get("keep_open", False):
            killed, ok = launcher.kill(p.proc_names, exe_dir=os.path.dirname(p.exe),
                                       port=p.port, log=log)
            log(f"  已关闭客户端：{len(killed)} 个进程（彻底={ok}）")
        elif not launched:
            if was_running:
                log("  客户端本来就在运行，不关它")
            else:
                # 主进程没在，但残留了孤儿子进程 —— 顺手清掉，别占内存
                if launcher.is_running(p.proc_names) or launcher.list_pids_by_path(os.path.dirname(p.exe)):
                    killed, ok = launcher.kill(p.proc_names, exe_dir=os.path.dirname(p.exe),
                                               port=p.port, log=log)
                    log(f"  清理残留子进程：{len(killed)} 个（彻底={ok}）")
                log("  已关闭客户端")

    log(f"  结果：{STATUS_ICON.get(r.status, r.status)} —— {r.detail}")
    return r


# --------------------------------------------------------------------------
# 主流程
# --------------------------------------------------------------------------

def main():
    ap = argparse.ArgumentParser(description="每日签到")
    ap.add_argument("--list", action="store_true", help="列出所有已注册的产品")
    ap.add_argument("--only", default="", help="只签指定产品（key，逗号分隔）")
    ap.add_argument("--dry-run", action="store_true", help="只检查不真签")
    ap.add_argument("--keep-open", action="store_true", help="签完不关闭客户端")
    ap.add_argument("--no-kill", action="store_true", help="完全不主动关闭任何客户端")
    args = ap.parse_args()

    all_p = providers.discover(verbose=True)
    if not all_p:
        print("providers/ 里没找到任何签到插件")
        return 2

    if args.list:
        print(f"共 {len(all_p)} 个产品：")
        for p in all_p:
            print(f"  {p.key:<16} {p.name:<18} 端口 {p.port:<6} {p.exe}")
        return 0

    conf_all = load_config()
    targets = all_p
    if args.only:
        keys = [k.strip() for k in args.only.split(",") if k.strip()]
        targets = [p for p in all_p if p.key in keys]
        if not targets:
            print(f"没有匹配的产品：{args.only}\n可用：{', '.join(p.key for p in all_p)}")
            return 2

    log = Logger()
    log("=" * 60)
    log(f"每日签到开始 {datetime.now():%Y-%m-%d %H:%M:%S}")
    if args.dry_run:
        log("（试运行模式：只检查，不实际签到）")

    results = []
    launched_keys = set()
    t0 = time.time()
    for p in targets:
        conf = dict(conf_all.get(p.key) or {})
        if args.keep_open:
            conf["keep_open"] = True
        if args.no_kill:
            p.keep_alive = True
        try:
            before = launcher.is_running(p.alive_check)
            results.append(run_one(p, conf, log, dry_run=args.dry_run))
            if not before:
                launched_keys.add(p.key)
        except Exception as e:
            from providers.base import CheckResult
            r = CheckResult(p.key, p.name)
            r.fail(f"顶层异常：{e}")
            log("  ! " + traceback.format_exc())
            results.append(r)

    # 收尾：确认本轮启动过的客户端真的全关了（用户自己开着的那些不动）
    if launched_keys and not (args.keep_open or args.no_kill):
        left = []
        for p in targets:
            if p.key not in launched_keys:
                continue
            # 只看「主程序」，不看 Browser Connector 这类浏览器插件宿主：
            # 它们是 Chrome 原生消息宿主，杀完几秒就被扩展重新拉起，强行
            # 补杀既杀不干净，也会把「彻底关闭」这个结论搞成假的。
            if not launcher.is_running(p.alive_check):
                continue
            killed, ok = launcher.kill(p.proc_names, port=p.port, log=log)
            if launcher.is_running(p.alive_check):
                left.append(f"{p.name} {len(launcher.list_pids(p.alive_check))} 个")
            else:
                log(f"  收尾补杀 {p.name}：{len(killed)} 个进程")
        if left:
            log("  ! 收尾检查：主程序仍有残留 —— " + "，".join(left))
        else:
            log("  收尾检查：主程序已全部关闭，无残留")

    # 汇总
    log("")
    log("=" * 60)
    log(f"完成，用时 {time.time() - t0:.0f} 秒")
    for r in results:
        log(f"  {STATUS_ICON.get(r.status, r.status):<12} {r.name}：{r.detail}")

    # 写报告
    report = os.path.join(HERE, f"报告_{datetime.now():%Y-%m-%d}.md")
    try:
        with open(report, "w", encoding="utf-8") as f:
            f.write(f"# 每日签到报告 {datetime.now():%Y-%m-%d %H:%M}\n\n")
            f.write("| 产品 | 结果 | 说明 |\n|---|---|---|\n")
            for r in results:
                f.write(f"| {r.name} | {STATUS_ICON.get(r.status, r.status)} | {r.detail} |\n")
            f.write("\n## 明细\n\n```json\n")
            f.write(json.dumps([{"key": r.key, "status": r.status,
                                 "detail": r.detail, "evidence": r.evidence}
                                for r in results], ensure_ascii=False, indent=2, default=str))
            f.write("\n```\n")
        log(f"报告已写入：{report}")
    except Exception as e:
        log(f"[警告] 报告写入失败：{e}")

    log.save()

    # 有失败就返回非 0，方便计划任务判断
    return 0 if all(r.status in ("signed", "already", "skipped") for r in results) else 1


if __name__ == "__main__":
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass
    sys.exit(main())
