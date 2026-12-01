# 每日签到脚本

一个把「豆包 / WorkBuddy 中国版 / Qoder 国际版 / TRAE CN」每天签一遍的小工具。
双击 **`一键签到.bat`** 就行，签完自动把客户端关掉（不占内存）。

**全程静默**：豆包和 TRAE CN 启动后窗口一律不出现在前台，不会抢走你正在打字的窗口，
豆包也不会再冒出浏览器标签或「要恢复页面吗？」的提示。

> 位置：`G:\AIrenwu\02_项目代码\ai-daily-checkin\`（2026-12-01 从桌面迁入，独立成项目）
> 一次性全量实测：68 秒跑完四端，退出码 0。

---

## 一、怎么用

| 想干什么 | 怎么做 |
|---|---|
| 四个一起签 | 双击 `一键签到.bat` |
| 只签一个 | `一键签到.bat --only doubao` |
| 只签几个 | `一键签到.bat --only qoder,workbuddy_cn` |
| 看看有哪些产品 | `一键签到.bat --list` |
| 只看不动手 | `一键签到.bat --dry-run` |
| 签完别关客户端 | `一键签到.bat --keep-open` |
| 谁都不许关 | `一键签到.bat --no-kill` |

跑完会生成两个东西：

- `报告_年月日.md` —— 一张表，每个产品签没签到、签了多少
- `logs\年月日.log` —— 详细过程，出问题时看这个

> 客户端本来就是你自己开着的，脚本不会关它（只关它自己启动的）。
> 两者都会被 `.gitignore` 排除，不进版本库。

---

## 二、目前支持的产品

| key | 产品 | 程序 | 端口 | 签到方式 |
|---|---|---|---|---|
| `doubao` | 豆包（本地客户端） | `D:\Doubao\app\Doubao.exe` | 25351 | 首页左下角气泡「立即签到」；气泡不在就进「免费用豆包工作」看签到卡片 |
| `workbuddy_cn` | WorkBuddy **中国版** | `D:\WorkBuddyAI\WorkBuddy.exe` | 9444 | 直接调客户端自带的 `window.wb.http.post('/billing/meter/daily-checkin')` |
| `qoder` | Qoder **国际版** | `C:\Users\Admin\AppData\Local\Qoder\Qoder Launcher\Qoder Launcher.exe` | 9555 | 走界面：账号菜单 →「权益中心」→ 活动弹窗点「领取」 |
| `trae_cn` | TRAE **CN** | `D:\Trae CN\Trae CN.exe` | 9777 | 直接调渲染进程的 IPC：`vscode:sandbox::main-invoke-fetchCheckinCreditsStatus` / `claimCheckinCredits` |

⚠️ **两个容易搞错的地方**

1. `D:\WorkBuddyAIguonei\WorkBuddyAI.exe` 名字里带 guonei，其实它是**国际版**
   （`product.json` 里 endpoint 是 `www.workbuddy.ai`）。
   中国版是 `D:\WorkBuddyAI\WorkBuddy.exe`（endpoint 是 `www.workbuddy.cn`）。
2. `D:\Doubao\Doubao.exe` 只是个 1.8MB 的启动器，给它传调试端口没用，
   必须直接启动 `D:\Doubao\app\Doubao.exe`。

---

## 三、以后加新产品（三步）

### 第 1 步：在 `providers\` 下新建一个 `.py`

文件名随意，比如 `kimi.py`。内容照着下面这个模板抄：

```python
# -*- coding: utf-8 -*-
import time

import cdp
from providers.base import CheckResult, Provider


class Kimi(Provider):
    key = "kimi"                      # 唯一英文标识，最好跟文件名一样
    name = "Kimi"                     # 报告里显示的名字
    exe = r"D:\Kimi\Kimi.exe"         # 主程序绝对路径（注意是 app 里的 exe，不是启动器）
    port = 9666                       # 调试端口，随便挑个没人用的
    proc_names = ("Kimi",)            # 进程名，不带 .exe
    main_proc = "Kimi"                # 主窗口进程名（有常驻子进程的产品一定要写，否则会被误判成"正在运行"）

    def wait_ready(self, ctx):
        """等界面能用了返回 True。一般就是等那个页面出现。"""
        deadline = time.time() + self.start_timeout
        while time.time() < deadline:
            if cdp.find_target(self.port, "kimi.com"):
                return True
            time.sleep(2)
        return False

    def run(self, ctx):
        res = CheckResult(self.key, self.name)
        tgt = cdp.find_target(self.port, "kimi.com")
        if not tgt:
            return res.fail("找不到主页面")

        with cdp.CDP.attach(tgt) as c:
            st = c.eval_json("""(() => {
                const b = [...document.querySelectorAll('button')]
                  .find(x => (x.innerText || '').includes('签到'));
                if (!b) return JSON.stringify({found: false});
                const r = b.getBoundingClientRect();
                return JSON.stringify({found: true,
                                       x: r.left + r.width / 2, y: r.top + r.height / 2});
            })()""")
            if not st or not st.get("found"):
                return res.fail("页面上没有签到按钮")
            c.click(st["x"], st["y"])

        time.sleep(3)
        # 复查一下，签成功了返回 signed，今天已经签过返回 already
        with cdp.CDP.attach(tgt) as c:
            txt = c.eval("document.body.innerText.slice(-300)")
        if "签到成功" in txt or "已签到" in txt:
            return res.ok("signed", "签到成功")
        return res.fail("点了签到但没看到成功提示")


PROVIDER = Kimi()      # ← 这一行必须有，程序靠它自动发现
```

### 第 2 步：`config.json` 里加一节（可选）
不写也能跑，写了可以临时关掉或改路径：

```json
"kimi": { "enabled": true, "exe": "D:\\Kimi\\Kimi.exe", "port": 9666 }
```

### 第 3 步：跑一次验证

```
一键签到.bat --only kimi
```

跑通就完事了，`checkin.py` 一个字都不用改。

---

## 四、Provider 有哪些字段

| 字段 | 必填 | 说明 |
|---|---|---|
| `key` | ✔ | 唯一英文标识，`--only` 用的就是它 |
| `name` | ✔ | 中文显示名 |
| `exe` | ✔ | 主程序绝对路径（别填启动器） |
| `port` | ✔ | 本地调试端口，每个产品不一样 |
| `proc_names` | ✔ | 进程名元组，用来判断是否在跑 / 收尾关闭 |
| `main_proc` | | 主窗口进程名，默认为 `proc_names[0]`。有常驻子进程的一定要填 |
| `args` | | 额外启动参数（调试端口是自动加的） |
| `start_timeout` | | 启动 + 就绪总超时，默认 120 秒 |
| `silent` | | `True` = 启动后把窗口全部藏起来，不抢前台（默认 `False`） |
| `keep_alive` | | `True` = 签完也不关它 |
| `enabled` | | 默认是否参与，可被 config.json 覆盖 |

下面三个方法，实现 `run()` 和 `wait_ready()` 就行，`prepare()` 和 `resolve_port()` 是可选的：

| 方法 | 说明 |
|---|---|
| `wait_ready(ctx)` | 等界面就绪，返回 `True/False` |
| `run(ctx)` | 真正签到，返回 `CheckResult` |
| `prepare(ctx)` | 启动**之前**做的清理（例如删旧的 DevToolsActivePort） |
| `resolve_port(ctx)` | 端口不固定时，在这里解析真实端口并返回 |

`run()` 返回值有四种状态：

- `res.ok("signed", "签到成功")` —— 这次真的签到了
- `res.ok("already", "今天已经签过了")` —— 今天签过，没重复签
- `res.ok("skipped", "关掉了")` —— 跳过
- `res.fail("原因")` —— 失败（会让脚本返回非 0）

---

## 五、静默模式（不抢前台）

给 provider 写一行 `silent = True`，启动这个客户端时就会全程藏窗口。豆包和 TRAE CN 已经开着了。

原理（`launcher.py`）：

1. **启动瞬间**：`subprocess.STARTUPINFO` + `wShowWindow = SW_HIDE`，让进程一出生就是隐藏的，
   主窗口那一帧闪现直接压到 0。`--start-minimized`、`--window-position=-32000,-32000`、
   `SW_SHOWMINNOACTIVE` 这三种常规做法对豆包**实测全部无效**，别再用。
2. **启动之后**：`WindowHider` 线程每 20 毫秒扫一遍这个 exe 目录下所有进程的可见顶层窗口：
   - 宽度 ≥ 200 的**大窗口** → `ShowWindow(hwnd, SW_HIDE)` 直接隐藏；
   - 宽度 < 200 的**小浮窗**（豆包左下角那个 52×52 的签到气泡）→ `SetWindowPos` 挪到 `-32000,-32000`。
     小浮窗**不能用 SW_HIDE**：豆包会立刻把它再显示出来，变成每 2 秒闪一次；挪到屏幕外它就不会回来。
3. **关闭前**：先发一次 CDP `Browser.close`（把 `profile.exit_type` 从 `Crashed` 写成 `Normal`），
   等 3 秒让它自己退，退不掉才 `taskkill`。少了这一步，下次启动豆包就会弹
   「要恢复页面吗？豆包浏览器未正确关闭」并多开一个 `doubao://new-tab-page` 浏览器窗口。

窗口隐藏**不影响签到**：`document.visibilityState` 会变成 `hidden`，但 DOM 照样能读能点，
CDP 点击用的还是完整尺寸的布局（实测 `innerWidth=1411 / innerHeight=829` 不变）。

---

## 六、常见问题

**Q：提示「调试端口 N 秒内没起来」**
A：客户端可能被它自己的启动器接管了（启动器不认调试参数）。去
`D:\<产品>\app\` 里找真正的 exe 填进 `exe`。

**Q：明明没开却提示「正在运行」**
A：那个产品有常驻子进程。把主窗口的进程名填到 `main_proc` 里。

**Q：点不动按钮 / 点偏了**
A：注意截图坐标 ≠ CSS 坐标。`c.click(x, y)` 用的是 CSS 像素，
不能让截图里的像素直接当坐标用（还要除以 dpr）。

**Q：弹窗里的按钮点不到**
A：弹窗一般是 iframe，`Page.captureScreenshot` 对 iframe 无效，
得先 `cdp.find_target(port, "iframe-url-片段")` 找到 iframe 单独 attach。

**Q：签完发现还剩一个 `Qoder Browser Connector.exe`，是不是没关干净？**
A：**是正常的，不用管。** 它是 Chrome 扩展的原生消息宿主
（命令行形如 `cmd.exe /d /s /c ""...\Qoder Browser Connector.exe" chrome-extension://.../ --parent-window=0"`），
杀完几秒就被扩展重新拉起。它不是 Qoder 主程序，不占多少内存，也不影响下次签到。
脚本的「收尾检查」只认主程序（`main_proc`），所以报告里写的「已全部关闭」是真的。

---

## 七、文件结构

```
ai-daily-checkin\
├─ 一键签到.bat          双击这个
├─ checkin.py            主程序（一般不用改）
├─ config.json           开关 / 路径 / 端口
├─ cdp.py                浏览器调试协议的最小实现（纯标准库）
├─ launcher.py           启动客户端、等待端口、关进程
├─ providers\            每个产品一个文件，加产品只往这里放
│   ├─ __init__.py       自动发现
│   ├─ base.py           基类 + 结果对象
│   ├─ doubao.py
│   ├─ workbuddy_cn.py
│   ├─ trae_cn.py
│   └─ qoder.py
├─ logs\日期.log         运行日志（不入库）
└─ 报告_日期.md          签到结果（不入库）
```

---

## 八、已知限制

- **只支持本机已登录的账号**：脚本不碰密码/验证码，靠的是你事先在客户端里登录好的状态。登录过期就得先手动登一次。
- **`Qoder Browser Connector.exe` 杀不掉**：见上面 FAQ，属设计如此。
- **静默模式只藏窗口，不藏进程**：任务管理器/Alt+Tab 里还能看到它们在后台跑（这是签到需要）。
- **`silent=True` 的产品关得快**：窗口被藏起来后你看不到它在干什么，出问题时把 `logs\日期.log` 打开看。
- **窗口要有地方显示**：CDP 点击依赖真实渲染，远程桌面断开/锁屏时坐标可能失效。
- **加产品要写代码**：`providers/` 下一产品一文件，模板见第三节，抄完跑 `--only 新产品key` 验证。
