# Electron 客户端"启动即退、零窗口零进程"的头号根因：ELECTRON_RUN_AS_NODE=1

- 状态：`verified`（2026-11-30 本机实测修复）
- 分类：03-通用 / 03-调试与验证
- 关键词：Electron、启动失败、进程立刻消失、exit 9、bad option、--user-data-dir、WorkBuddy、aDrive、哔哩哔哩、Doubao、Qoder

## 症状

双击或命令行启动任意 Electron 桌面客户端（腾讯 WorkBuddy、阿里云盘 aDrive、哔哩哔哩客户端等），出现以下任一表现：

- 进程瞬间消失，`Get-Process` 零残留，零窗口
- 带参数启动时进程立刻退出，退出码 9
- 日志里出现 `bad option: --user-data-dir=...` 或 `bad option: --remote-debugging-port=...`
- 文件完整、无残留锁、Defender 未拦截、WER 无崩溃记录 —— 一切看起来都正常，就是起不来
- 用 `ELECTRON_RUN_AS_NODE=1` 手动跑 `xxx.exe --version` 反而能正常输出 Electron 版本号

## 根因

环境变量 **`ELECTRON_RUN_AS_NODE=1`** 存在于当前进程环境。Electron 的可执行文件同时是 Node 运行时；检测到这个变量就会**以纯 Node 模式运行**，把本来属于 Electron/Chromium 的命令行参数（`--user-data-dir`、`--remote-debugging-port` 等）当成 Node 的非法参数，直接 `bad option` 退出。

关键点：这个变量可能是**进程级**的（由父进程/启动器注入），此时用户级和机器级环境变量都是空的，所以查 `[Environment]::GetEnvironmentVariable(...,'User'/'Machine')` 查不到，极具迷惑性。

## 排查

```powershell
# 1) 看当前进程环境（决定性）
$env:ELECTRON_RUN_AS_NODE        # 有值即为根因
# 2) 看用户级/机器级（可能都是空，不能作为排除依据）
[Environment]::GetEnvironmentVariable('ELECTRON_RUN_AS_NODE','User')
[Environment]::GetEnvironmentVariable('ELECTRON_RUN_AS_NODE','Machine')
# 3) 验证 Electron 运行时是否完好（绕过 GUI 启动）
$env:ELECTRON_RUN_AS_NODE='1'; & 'D:\xxx\xxx.exe' --version   # 能输出版本号即运行时正常
```

## 修复

```powershell
Remove-Item Env:\ELECTRON_RUN_AS_NODE -ErrorAction SilentlyContinue
Start-Process -FilePath 'D:\WorkBuddyAI\WorkBuddy.exe'
# 需要 CDP 调试时：
Start-Process -FilePath 'D:\WorkBuddyAI\WorkBuddy.exe' -ArgumentList '--remote-debugging-port=9444','--remote-allow-origins=*'
```

实测：清除后 WorkBuddy 立刻正常启动（8 个进程、主窗口出现）；在此之前带任何参数都 exit 9、零窗口。

## 教训

1. 判断"客户端自身坏了"之前，**先查 `$env:ELECTRON_RUN_AS_NODE`**，这一条能省掉几小时的反编译。
2. 只查用户级/机器级环境变量会得出"变量不存在"的错误结论，必须查**当前进程**环境。
3. 修复只影响当前 PowerShell 会话；要长期生效需清理注入该变量的父进程（IDE、启动器、任务计划）。

## 记录

- 首次定位：2026-11-30，为三端每日签到接管 WorkBuddy 客户端 CDP 时发现。
- 同批受影响的客户端：`D:\aDrive\aDrive.exe`、`D:\bilibili\哔哩哔哩.exe` 此前的"启动失败"现象与此高度一致。
