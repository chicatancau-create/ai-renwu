# -*- coding: utf-8 -*-
"""自动发现 providers/ 目录下的签到插件

规矩：每个 .py 里写一个继承 Provider 的类，文件末尾 `PROVIDER = 你的类(...)`。
这个模块扫一遍目录把 PROVIDER 全收上来，主程序不用登记。

新增一个产品 = 往这个目录扔一个 .py，别的都不用改。
"""

import importlib
import os
import traceback

_HERE = os.path.dirname(os.path.abspath(__file__))
_SKIP = {"__init__", "base"}


def discover(verbose=False):
    """返回 [Provider 实例] ，按 key 排序。"""
    found = {}
    for fn in sorted(os.listdir(_HERE)):
        if not fn.endswith(".py") or fn[:-3] in _SKIP:
            continue
        mod_name = f"providers.{fn[:-3]}"
        try:
            mod = importlib.import_module(mod_name)
        except Exception:
            if verbose:
                print(f"[警告] 加载 {fn} 失败：")
                traceback.print_exc()
            continue
        p = getattr(mod, "PROVIDER", None)
        if p is None:
            if verbose:
                print(f"[提示] {fn} 里没有 PROVIDER 变量，跳过")
            continue
        found[getattr(p, "key", fn[:-3])] = p
    return [found[k] for k in sorted(found)]


def get(key):
    for p in discover():
        if p.key == key:
            return p
    return None
