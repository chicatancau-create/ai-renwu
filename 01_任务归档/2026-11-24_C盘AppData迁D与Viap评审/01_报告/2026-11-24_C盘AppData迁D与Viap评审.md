# C盘AppData迁D与Viap评审
- **日期**：2026-11-24
- **标签**：#磁盘迁移 #Junction #DSH-Guard #Viap #Windows提权 #Electron #防回归守护
- **一句话总结**：核查确认已迁数据没有回流 C 盘；复用 DSH-Guard 已验证核心把 29 个目录（38.43GB）联接迁 D 并接入防回归守护，C 盘可用 114.2→171.1GB；评审 Viap v1.3.3 决定不安装，写成完全使用手册并落地「用 Viap 清理前必检 D 盘效果与 Viap 更新」长期规则。

## 核心方案与经验
- **回流核查（用户担心的问题）结论：没有发生。** 证据链：守护日志至当日反复「正常/修复0/待处理0」；C:\Users\Admin 下 26 个 Junction 全部健在指向 D:\DevCache\.xxx；Local\uv\cache 是 0MB 空壳（UV_CACHE_DIR=D:\dev-cache\uv\cache 生效，真缓存 2759MB 在 D）；Roaming\npm 是活前缀（claude/codex/nrm/pi/tokentracker shim）不是残留。真正没迁的是 AppData 应用数据（59.75GB 盘点），不是重复回流。
- **工具决策：不安装 Viap。** Viap 与既有 D:\DSH-Guard 同为 Junction 机制，装它会形成第二套平行迁移历史、互相不认识对方的清单；既有核心已验证（逐文件 SHA256、\\?\ 超长路径、内嵌联接重建、失败自动回滚）且已接开机/登录守护。复用核心写薄包装即可，零改核心逻辑。
- **薄包装模式（可复用）**：monkey-patch 模块全局 HOME/DSTROOT/STATE（守护另需 ALL/KEEP_ON_C），核心函数全读模块全局所以按组切换安全。执行器 D:\DSH-Guard\migrate_appdata.py（local/roaming 两组 → D:\DevCache\AppData-Local / D:\DevCache\AppData-Roaming，清单 migrated_local.json / migrated_roaming.json，键仍 "migrated"）；守护 D:\DSH-Guard\migrate_guard_appdata.py 逐组调 mg.main() 取最大退出码。guard_on_logon.ps1 与 start_dsh.bat 各加一行调用（bat 必须纯 ASCII）。
- **守护覆盖**：home 26（含 .android）+ local 15 + roaming 13 = 54 个 Junction。注意 migrate_guard.py 的 ALL 是静态列表，**登记进清单≠自动巡检**，新迁的 home 组目录（.android）要手工补进 ALL。
- **运行中应用「强关→迁→重开」流程**：先 taskkill 不带 /F（WM_CLOSE）等 6 秒再 /F /T；提权进程/服务（PowerToys 主进程、wetype_service）非提权杀不掉/停不掉，必须提权 worker 处理；重开提权应用用 Start-Process -Verb RunAs（本机 ConsentPromptBehaviorAdmin=0 可静默）；Electron 应用走官方 Launcher 且先清 ELECTRON_RUN_AS_NODE。全程「千万不要让软件连不上」：迁完逐个 tasklist 验存活，联接对应用透明、配置账号不丢。
- **被锁目录走开机任务**：模拟器/剪映服务运行中锁文件 → 注册 SYSTEM/AtStartup 计划任务 EmulatorCacheMigrate，开机先于用户自启服务跑，迁 .android/Android/Huawei/CapCut 成功后 schtasks /Delete 自删。非提权 Register-ScheduledTask 报 0x80070005 → Start-Process powershell -Verb RunAs 静默提权注册（worker 自写日志，提权进程不支持重定向 stdout）。重启后实测 17:07–17:10 执行成功并自删。
- **Viap 评审结论**：GitHub Chunyu33/viap releases/latest = v1.3.3（2026-11-16）即最新，无需更新；本地三包 SHA256 与官方 digest 全符（setup f8a29ee30dc26b98… / offline-webview2 32c9dc5502c7794d… / portable.zip 9f5487da06178e35…）；未安装（注册表/LocalAppData\Programs\viap/进程三处均无）。完全使用手册：G:\AIrenwu\04_磁盘与系统\磁盘整理\Viap-完全使用手册.md（11 节+第〇节默认前置规则）。
- **用户长期规则（已落地）**：以后用 Viap 清理数据（内存）前必检 ①D 盘联接效果还在不在（health_check.py/双守护）②结合本机检测 Viap 是否需更新（GitHub latest+本地包哈希）。D:\DevCache* 是真源不是可清理内存。规则条目：G:\AIrenwu\本地AI使用手册\03-通用\04-工程规范与安全\规则-用Viap清理前必检D盘联接效果与Viap更新.md。
- **最终状态（17:27 体检全绿）**：54 联接异常 0；探针 5/5（经 C 写→落 D→删→D 消失）；幽灵联接 0；守护 home 26/local 15/roaming 13 全 exit 0；PowerToys 全 6 模块/QQ/QQEX/Weixin/WeChatAppEx/IDMan/wetype_server/CapCutService 存活；近 2h 无应用崩溃。C 剩余 171.1GB（峰值 173.2，波动为应用正常写入）/ D 剩余 138.2GB。
- **迁移明细**：第一轮 17 目录/123511 文件/15.84GB（Doubao/pnpm/Postman/npm-cache/JetBrains×2/AzureFunctionsTools/Figma/OpenAI/pip/pnpm-cache/Code/zen/obsidian/Trae CN/npm）；第二轮 8 目录/26323 文件/8.02GB（PowerToys 0.99/IDM 1.11/com.qoder.app.stable 0.88/com.qodercn.app.stable 0.55/Tencent 3.03/QQ 0.30/QQEX 0.57/puccinialin 0.59，puccinialin 查明是 Rust 工具链下载缓存、13 个内嵌联接重建）；开机轮 4 目录/14.57GB（.android 4.60/Android 4.16/Huawei 5.67 鸿蒙模拟器/CapCut 0.14，剪映退出后缓存收缩）。
- **DSH 更新**：重启时已自动应用 0.2.3-alpha.2（exe FileVersion 与 pending 同版）；冗余安装缓存 574.9MB 移至 D:\AI-Tool-State\disk-audit\updater-cache-bak\，用户决定永久保留不删。
- **文档回写**：G:\AIrenwu\04_磁盘与系统\磁盘占用体检\本轮清理与迁移记录.md（两轮+重启后复核节）；G:\AIrenwu\04_磁盘与系统\磁盘整理\迁移防回归守护说明.md（十一~十三节）；手册条目 经验-AppData缓存迁D盘复用DSH-Guard核心按组包装.md（坑1~7）；全局记忆 D:\Skills\global-memory\ 四条 reference（appdata-junctions/viap-review-round2/post-reboot-verify/viap-precheck-rule）+ MEMORY.md 索引行。

## 踩坑记录
- **问题**：JetBrains 旧副本删不掉，Remove-Item 报 DirectoryNotFoundException「未能找到路径的一部分」。
- **原因**：叶子路径≈267 字符 > MAX_PATH 260（shared_indexes 目录名+文件名都含 sih.org.jetbrains.kotlin.idea.vfilefinder.Kotlin…Index 长串），不是占用。
- **解法**：shutil.rmtree('\\\\?\\'+path) 长路径前缀；核心 D:\DSH-Guard\migrate_dir.py 第 338/367 行原 shutil.rmtree(old, ignore_errors=True) 改用 remove_tree()（rmdir→rmtree→\\?\ rmtree 三级）。
- **问题**：Trae CN 旧副本 rmtree 报 PermissionError [WinError 5] 拒绝访问。
- **原因**：ModularData\ai-agent\snapshot\…\.git\objects 文件带只读位。
- **解法**：rmtree 挂错误处理器 os.chmod(path, 0o777) 后重试；Python 3.12+ 用 onexc、旧版用 onerror；**不能与 ignore_errors=True 同用，否则处理器不被调用**。
- **问题**：PowerToys 改名报 WinError 32「另一个程序正在使用此文件」；Tencent 改名报 WinError 5 拒绝访问。
- **原因**：PowerToys 主进程提权运行，非提权 taskkill 杀不掉；wetype_service 是提权服务，非提权 Stop-Service 停不掉 → 文件仍被锁。
- **解法**：提权 worker 里 taskkill /F + Stop-Service 再迁；重开提权应用用 Start-Process -Verb RunAs。两例失败时核心已自动清理 D 侧副本回滚，无脏数据。
- **问题**：提权 worker 门控等待空转 15 分钟超时。
- **原因**：PS 5.1 按 ANSI 读无 BOM 的 UTF-8 ps1，中文门控正则「全部完成|有失败项」变乱码永不命中。
- **解法**：ps1 内匹配模式一律用 ASCII（如 'puccinialin \[local\] rc='）；worker 全 ASCII 编写。
- **问题**：Qoder 迁移后重开静默退出（exit 0、99ms、无日志），Launcher 诊断 mutex_checked code=0 后 process_exited。
- **原因**：DSH 会话 pwsh 继承环境变量 ELECTRON_RUN_AS_NODE=1（Machine/User 级均无），Electron 进纯 node 模式；判据 Qoder.exe --help 输出「Usage: node [options] [ script.js ] [arguments]」。迁移本身无损（app.asar 178668759 字节完好）。
- **解法**：$env:ELECTRON_RUN_AS_NODE=$null 后 Start-Process 官方 Launcher（C:\Users\Admin\AppData\Local\Qoder\Qoder Launcher\Qoder Launcher.exe）→ Qoder×14 存活。另：pwsh -Command 内层双引号被剥、含空格路径报 positional parameter → 改用 -File 脚本。
- **问题**：验证脚本把 25 个正常联接全报「不是联接」假阴性。
- **原因**：Python 3.12+（本机 3.15.2）os.path.islink() 对 Junction 返回 False（mount point 0xa0000003 只认 symlink）。
- **解法**：用 os.readlink try/except（剥 \\?\ 前缀）或核心 md.is_reparse()；fsutil reparsepoint query 是权威判据。守护源码本就用 is_reparse，不受影响。
- **问题**：后台批量迁移 Tee 日志长时间无输出，误以为卡死。
- **原因**：Python stdout 经管道块缓冲，Tee 拿不到实时行。
- **解法**：进度看脚本自写日志 D:\DSH-Guard\migrate_dir.log；Get-Content 必须 -Encoding UTF8 否则中文乱码。

## 可复用内容

### 日常命令（解释器 D:\PyCharm\Python\python.exe）
```bat
:: 全面体检（54 联接核对/5 探针/幽灵扫描/双守护，全绿 exit 0）
D:\PyCharm\Python\python.exe -X utf8 D:\AI-Tool-State\disk-audit\health_check.py
:: 守护（home 组 / AppData 两组）
D:\PyCharm\Python\python.exe -X utf8 D:\DSH-Guard\migrate_guard.py --quiet
D:\PyCharm\Python\python.exe -X utf8 D:\DSH-Guard\migrate_guard_appdata.py --quiet
:: 迁移执行器（应用须先关闭；提权应用走提权 worker）
D:\PyCharm\Python\python.exe -X utf8 D:\DSH-Guard\migrate_appdata.py local <目录名...>
D:\PyCharm\Python\python.exe -X utf8 D:\DSH-Guard\migrate_appdata.py roaming <目录名...>
```

### D:\DSH-Guard\migrate_appdata.py（最终版，原样）
```python
# -*- coding: utf-8 -*-
"""AppData 缓存迁移执行器：复用 migrate_dir.py 的已验证核心，按组切换基目录。

用法:
    python migrate_appdata.py local  Doubao Postman npm-cache ...
    python migrate_appdata.py roaming Code "Trae CN" npm ...

组定义:
    local   = C:\\Users\\Admin\\AppData\\Local   -> D:\\DevCache\\AppData-Local
    roaming = C:\\Users\\Admin\\AppData\\Roaming -> D:\\DevCache\\AppData-Roaming

登记清单: migrated_local.json / migrated_roaming.json（键仍为 "migrated"，
与 migrate_guard.py 的 load_state/save_state 兼容）。
核心流程不变: 复制+SHA256 校验 -> 内嵌联接重建 -> 改名 -> 建 Junction -> 探针 -> 登记 -> 删旧。
退出码: 0 全部完成(或已是联接) / 2 有失败(已回滚)。
"""
import sys

import migrate_dir as md

GROUPS = {
    "local": (
        r"C:\Users\Admin\AppData\Local",
        r"D:\DevCache\AppData-Local",
        r"D:\DSH-Guard\migrated_local.json",
    ),
    "roaming": (
        r"C:\Users\Admin\AppData\Roaming",
        r"D:\DevCache\AppData-Roaming",
        r"D:\DSH-Guard\migrated_roaming.json",
    ),
}

LOGF = r"D:\DSH-Guard\migrate_dir.log"


def main():
    args = sys.argv[1:]
    if not args or args[0] not in GROUPS:
        print(__doc__)
        return 2
    group = args[0]
    names = [a for a in args[1:] if not a.startswith("-")]
    home, dst, state = GROUPS[group]
    # 切换核心模块的基目录与登记清单（核心函数全部读模块全局）
    md.HOME, md.DSTROOT, md.STATE = home, dst, state
    md.log(f"[AppData迁移] 组 {group}: {home} -> {dst}", LOGF)
    worst = 0
    for nm in names:
        rc = md.move_dir(nm, LOGF)
        worst = max(worst, rc)
    return 0 if worst <= 1 else 2


if __name__ == "__main__":
    sys.exit(main())
```

### D:\DSH-Guard\migrate_guard_appdata.py（最终版，原样）
```python
# -*- coding: utf-8 -*-
"""AppData 迁移防回归守护：复用 migrate_guard.py 的 main()，逐组切换基目录。

只检查/修复各自清单（migrated_local.json / migrated_roaming.json）里登记过的目录，
逻辑与主守护完全一致: 回流实体目录合并回 D 并恢复联接 / C 被删重建联接 /
错目标合并 / D 目标丢失报警 / 遗留中间态清理。
退出码取两组最大值: 0 正常 / 1 已自动修复 / 2 需人工。
--quiet / --popup 参数透传给 migrate_guard.main()。
"""
import sys

import migrate_guard as mg

GROUPS = [
    (
        r"C:\Users\Admin\AppData\Local",
        r"D:\DevCache\AppData-Local",
        r"D:\DSH-Guard\migrated_local.json",
    ),
    (
        r"C:\Users\Admin\AppData\Roaming",
        r"D:\DevCache\AppData-Roaming",
        r"D:\DSH-Guard\migrated_roaming.json",
    ),
]


def main():
    worst = 0
    for home, dst, state in GROUPS:
        mg.HOME, mg.DSTROOT, mg.STATE = home, dst, state
        mg.ALL = mg.load_state()  # 只守护登记过的目录
        mg.KEEP_ON_C = {}
        mg.log(f"[AppData守护] 组 {home} -> {dst}")
        worst = max(worst, mg.main())
    return worst


if __name__ == "__main__":
    sys.exit(main())
```

### 长路径+只读安全删除（D:\DSH-Guard\migrate_dir.py:152-174，原样）
```python
def _rm_readonly(func, path, exc):
    """删除失败时清掉只读属性再重试（git objects 等文件带只读位）"""
    try:
        os.chmod(path, 0o777)
        func(path)
    except OSError:
        pass


def remove_tree(path):
    """删除目录树；含联接/符号链接/超长路径/只读文件时依次尝试 rmdir 与 \\\\?\\ 前缀 rmtree"""
    if not os.path.exists(path):
        return
    subprocess.run(["cmd", "/c", "rmdir", "/s", "/q", path], capture_output=True)
    kw = {"onexc": _rm_readonly} if sys.version_info >= (3, 12) else {"onerror": _rm_readonly}
    pref = path if path.startswith("\\\\?\\") else "\\\\?\\" + os.path.abspath(path)
    for p in (path, pref):
        if not os.path.exists(path):
            return
        try:
            shutil.rmtree(p, **kw)
        except OSError:
            pass
```

### 静默提权启动 worker（本机 ConsentPromptBehaviorAdmin=0；worker 自写日志、匹配模式用 ASCII）
```powershell
Start-Process powershell.exe -Verb RunAs -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','D:\AI-Tool-State\disk-audit\<worker>.ps1'
```

### Electron 应用干净重开（清掉 DSH 会话继承的 ELECTRON_RUN_AS_NODE）
```powershell
$env:ELECTRON_RUN_AS_NODE = $null
Start-Process 'C:\Users\Admin\AppData\Local\Qoder\Qoder Launcher\Qoder Launcher.exe'
```

### Junction 判定（Python 3.12+ 勿用 islink）
```python
import os
try:
    target = os.readlink(path).replace('\\\\?\\', '')  # 是联接，target 为 D 盘真源
except OSError:
    target = None  # 不是联接
```