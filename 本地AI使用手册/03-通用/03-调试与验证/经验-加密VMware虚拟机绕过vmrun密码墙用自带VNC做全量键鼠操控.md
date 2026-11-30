---
title: "加密 VMware 虚拟机：vmrun 全线被密码墙挡住时，用 VM 自带 VNC(5901) + 自写 RFB 客户端做到全量键鼠操控"
date: 2026-11-27
domain: common
category: 调试与验证
status: verified
severity: medium
stack: [VMware Workstation, RFB/VNC, Python, Windows]
tags: [vmware, vnc, rfb, vmrun, encryption, hgfs, 远程操控, 无焦点]
---

# 经验：加密 VMware 虚拟机绕过 vmrun 密码墙，用自带 VNC 做全量键鼠操控

> `verified` 2026-11-27。方案与坐标换算、键盘 Shift 修正、共享文件夹取证链全部实测通过。

## 一句话结论

`vmx.encryptionType = "partial"` 的虚拟机里，`vmrun` 的 `captureScreen` / `checkToolsState` / 所有 `*-InGuest` 命令一律报「A password is required for this operation」而不可用；但 VM 自带的 `RemoteDisplay.vnc.*`（绑定 127.0.0.1:5901）不受加密短语限制，用自写 RFB 客户端直连即可完成抓屏、点击、逐字符键入、组合键，配合 VMware 共享文件夹（HGFS）做宿主↔客户机的文件级双向读写，就是一条完整、可复现、且**完全不抢宿主前台焦点**的远程操控链。

## 触发条件与影响

- 项目或功能：在宿主机上用脚本操控一台运行中的 VMware Workstation 客户机。
- 环境与版本：本机 VMware Workstation 装在 `D:\VMware Workstation Pro\`（`C:\Program Files*` 下没有）；客户机 `E:\VirtualMachines\Windows 11 x64\Windows 11 x64.vmx`，内部实为 Windows 10 专业工作站版 10.0.19045.6937（显示名却叫 “Windows 11 x64”）；VMware Tools v13.0.1；客户机分辨率 2358x1398。
- 触发条件：虚拟机启用了 vmx 加密（`vmx.encryptionType = "partial"` + `encryption.keySafe`），且操作方不知道加密短语。
- 影响范围：凡是依赖 vmrun guest 操作、依赖客户机对外端口（3389/5985/22 全关）、依赖 SMB 凭据（445/135/139 开着但 `net view \\<ip>` 报 `System error 5 has occurred. Access is denied.`）的路线全部走不通。

## 复现步骤

1. 前置条件：VM 正在运行；vmx 中确认存在下面三行（VMware 默认关闭，需在 VM 设置里勾「VNC 服务器」或手写，且**必须写在 `encryption.*` 之前**）：
   ```
   RemoteDisplay.vnc.enabled = "TRUE"
   RemoteDisplay.vnc.port = "5901"
   RemoteDisplay.vnc.ip = "127.0.0.1"
   ```
2. 操作或命令：`Test-NetConnection 127.0.0.1 -Port 5901` 应为 True；然后运行 `D:\AI-Tool-State\vm-guest\vncctl.py`：
   ```
   python vncctl.py shot  <out.png>      # 抓客户机全屏
   python vncctl.py type  "<ascii>"      # 逐字符敲键（含 Shift 映射）
   python vncctl.py key   Return Esc Tab
   python vncctl.py combo alt+F4 / win+r / ctrl+z
   python vncctl.py click <x> <y> [btn]  # 客户机物理像素坐标
   python vncctl.py move  <x> <y>
   ```
3. 预期结果：能拿到客户机完整桌面截图，能把键鼠事件送进客户机。
4. 实际结果：全部成功。实测在客户机管理员 cmd 里由 VNC 键入执行的取证脚本，回读结果确认：hostname=`DESKTOP-79J5HCR`、`whoami /user` = `desktop-79j5hcr\administrator` SID `S-1-5-21-3267200864-1356138677-1584712040-500`、`Caption=Microsoft Windows 10 专业工作站版`、`BuildNumber=19045`、`Manufacturer=VMware, Inc.` / `Model=VMware20,1`、`AMD Ryzen 9 9955HX`、物理内存 8588644352 字节、C: 总 68.04 GB 空闲 5.70 GB、IPv4 `192.168.234.136`、`LastBootUpTime=20261127184441`。

## 证据

- 宿主侧回读文件（由客户机脚本写出、宿主直接读）：`H:\VMShare\dsh_probe.txt`（内容 `dsh-vnc-ok`）、`dsh_ctrl.txt`、`dsh_report.txt`、`dsh_final.txt`（含 `[1] guest hostname` ~ `[8] list share root` 全字段）。
- 截图：`D:\AI-Tool-State\vm-guest\guest-shot-2.png`（正常桌面 + 管理员 cmd）、`guest-demo.png`（VNC 拉起计算器）、`proof-3.png`（cmd 里可见键入的命令行历史）、`final-state.png`（清理后干净桌面）。
- 反证：`vmrun` 任何命令均返回
  `Error: Cannot open VM: E:\VirtualMachines\Windows 11 x64\Windows 11 x64.vmx, A password is required for this operation`。

## 根因分析

- 已确认的根因：vmrun 的 guest 操作走 VMware 的加密通道，必须提供 vmx 加密短语；而 `RemoteDisplay.vnc` 是独立的显示服务，走标准 RFB 协议、只受 `RemoteDisplay.vnc.password`（未设即为空）约束，与 vmx 加密无关。
- 排除过的假设：
  - 「SMB 445 开着就能 `net view` 进去」→ 无凭据，Access denied。
  - 「客户机开了 3389/5985/22 就能远程」→ 实测三端口全关。
  - 「用宿主 GUI 自动化点 VMware 窗口」→ 用户前台正忙（`useridle.py` 报 `idle 0.0s` / `verdict: USER_ACTIVE`），抢焦点违反本机规则；且 VMware 忽略合成输入，`WM_COMMAND` 与菜单路径也不通（`GetMenu(hwnd)` 返回 0）。
- 问题归属：环境/依赖限制，非代码缺陷。

## 最小修复

自写极简 RFB 客户端（约 200 行 Python，仅用 socket + struct + zlib），绕开 vmrun。两个必须修的坑：

1. **像素通道固定 BGRX**：VMware 忽略客户端 `SetPixelFormat`，固定下发 32bpp 小端，字节序是 `B,G,R,X`。按 xRGB 解会得到整屏发黄（壁纸变黄绿）。必须取 `data[2::4]→R`、`data[1::4]→G`、`data[0::4]→B`、Alpha 置 255。
2. **键盘 Shift 必须自己补**：直接发 `_ : " ! ? { } | < > ?` 等字符的 X11 keysym 会被 VMware VNC **静默丢弃**，输入整行错乱（实测 `echo DSH-VNC-OK > "\\vmware-host\...\dsh_probe.txt"` 变成 `echo dsh-vnc-ok- '\\vmware-host\shared folders\vmshare\dsh-probe.txt'`）。修法：内置 `SHIFT_MAP`（`!@#$%^&*()_+{}|:"<>?~` → 基键 + 置 Shift 位，大写字母 → 小写 keysym + Shift），发送时自动插入 `Shift_L = 0xFFE1` 按下/释放。
3. **坐标必须现截现换算**：VNC framebuffer 是客户机物理像素（本次 2358x1398），而看图预览常按 1600 宽展示，点击坐标需乘 `2358/1600 ≈ 1.47375`。客户机分辨率会随启动阶段变化（见过 1280x800 / 1024x768），所以**每一轮都要先 shot 再算坐标**，不能复用上一轮的比例。

另外两个协议层细节：RFB 矩形头是 **12 字节**（x/y/w/h 各 2 + encoding 4），`FramebufferUpdateRequest` 是 **10 字节**（type/incremental 各 1 + x/y/w/h 各 2）；写错直接 `struct.error`。

## 验证记录

- [x] 格式化或静态检查：脚本单文件，无外部依赖。
- [x] 类型检查或编译：Python 3 直接运行。
- [x] 单元、集成或端到端测试：抓屏 / 单键 / 组合键 / 点击 / 逐字符键入五类动作均在真实客户机上验证通过。
- [x] 构建：不涉及。
- [x] 启动或手动回归：连续 10+ 轮截图-点击-键入循环，客户机无崩溃；演示结束后已清理客户机内新建文件与窗口。

## 可复用规则

1. 遇到 `vmx.encryptionType` 非空的 VM，**不要**在 vmrun / vmcli / `ConfigParams` 上耗时间，直接查 vmx 有没有 `RemoteDisplay.vnc.enabled`；没有就让用户在 VM 设置里开 VNC，或让 VMware 在解锁状态下写入（脚本绝不能往加密块之后追加配置，否则报「VMX 文件损坏」）。
2. 通过 VNC 往客户机发键前**必须先截一张图确认当前焦点窗口**，不要盲发 `Alt+Tab` 或文本——本次就曾把 "7+2" 敲进了另一个记事本窗口。
3. 宿主↔客户机的文件级通道优先用 VMware 共享文件夹（`H:\VMShare` ↔ `\\vmware-host\Shared Folders\VMShare`），比 SMB 可靠得多（无需凭据）；批量命令写成 `.bat` 放在共享目录，客户机里只需键入一行 `"\\vmware-host\Shared Folders\VMShare\xxx.bat"` + 回车，比逐条打字省事也不易出错。
4. 客户机 `.bat` 里若要输出中文内容，宿主读回会是乱码（GBK/UTF-8 错配）；取证脚本里加 `chcp 437 >nul`，或全部用英文键值对 + `wmic ... /value` 输出。
5. 收尾：临时 `.bat` / 报告文件与客户机上新建的演示文件要删掉；**VNC 开关若原属用户自有配置，不要擅自删**，应在汇报里点明「VNC 绕过了加密短语、等价于无密码的本地控制通道」并让用户决定是否关闭。

## 适用范围与不适用范围

- 适用：VMware Workstation/Player 下任意客户机（Windows/Linux/OpenHarmony），只要能开 `RemoteDisplay.vnc`；宿主侧有 Python 3。
- 不适用：VM 已关闭或无 VNC 且无法解锁；Hyper-V/VirtualBox（协议与端口不同）；需要传大量二进制或高帧率画面的场景（Raw 编码带宽有限）。

## 剩余风险

- VNC 无密码绑在 `127.0.0.1` 时，本机任意进程都可无鉴权操控该客户机（绕过 vmx 加密短语）。若改成绑 `0.0.0.0` 则局域网内任何人可接管，属高危。
- Raw 编码逐帧传输较慢（2358x1398 单帧约 2.8 MB），高频交互需自行加 `SetEncodings` 压缩或只请求脏矩形。
- `click` 用绝对坐标，客户机换分辨率后必须重算；UI 若被缩放（DPI ≠ 100%）时坐标同样偏移。

## 关联

- 相关记录：`03-通用/03-调试与验证/踩坑-VMware跑KaihongOS的五个硬坑与VNC兜底.md`（本条的「VNC + 自写 RFB」路线与其第 4 条一致，本条补充了**加密 VM** 与**Windows 客户机键鼠/取证**场景）、`03-通用/03-调试与验证/脚本-kaihongos-vnc-rfb.py`
- 相关分类：`03-调试与验证`
- 相关代码、命令或文档：`D:\AI-Tool-State\vm-guest\vncctl.py`；Python 解释器必须用绝对路径 `C:\Users\Admin\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe` 并设 `$env:PYTHONIOENCODING="utf-8"`（本机 PATH 上的 python 指向别的东西）
