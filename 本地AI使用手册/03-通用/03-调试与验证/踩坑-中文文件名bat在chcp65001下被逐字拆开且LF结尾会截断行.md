# 踩坑：中文文件名 + chcp 65001 的 .bat 会被逐字拆开；LF 结尾的 .bat 会被截断行

- 状态：verified
- 记录日期：2026-12-01
- 适用范围：Windows 10/11 cmd.exe、任何用中文命名脚本文件的批处理；Python 脚本 + .bat 包装的场景

## 症状

桌面放了个 `AI每日签到\一键签到.bat`，内容正常，双击后报：

```
'日' is not recognized as an internal or external command
'签' is not recognized as an internal or external command
'到' is not recognized as an internal or external command
'\checkin.py" --list' is not recognized as an internal or external command
```

另一形态（文件用 LF 换行写入时）：

```
'EVEL"' is not recognized as an internal or external command
'ocal' is not recognized as an internal or external command
```

## 根因

两个独立的坑，经常一起出现：

1. **`chcp 65001` 改变代码页后，cmd 对含中文的文件路径解析会错乱。**
   `"%~dp0签到.py"` 这类路径在批处理解析阶段被当成多个 token，中文文件名的字被逐字拆成「命令」。
   只要脚本文件名/目录名是中文，且在同一个 .bat 里 `chcp 65001`，就可能触发。

2. **`.bat` 必须是 CRLF 换行。**
   用某些工具（含各类 write 工具、Python `open(..., 'w')` 默认 LF）写出来的 .bat 是 LF 结尾，
   cmd.exe 解析器按字节流读取，会在奇怪的位置断行，把一行拆成 `'EVEL"'`、`'ocal'` 这种碎片。

## 修复

1. **把被调用的脚本文件改成 ASCII 文件名**（`签到.py` → `checkin.py`），中文只留在界面文字/日志/报告里。
   中文**目录名**本身可以保留——目录名不进命令行 token 解析，实测 `AI每日签到\一键签到.bat` 里的
   `"%~dp0checkin.py"` 工作正常。
2. **用字节方式写 CRLF**：

```powershell
$lines = @('chcp 65001 >nul', '@echo off', 'setlocal', 'cd /d "%~dp0"', '"%PY%" "%~dp0checkin.py" %*')
$text  = ($lines -join "`r`n") + "`r`n"
$utf8  = New-Object System.Text.UTF8Encoding($false)   # 无 BOM
[System.IO.File]::WriteAllBytes('C:\path\to\run.bat', $utf8.GetBytes($text))
```

3. **桌面根目录不要放调用中文目录的 .bat**（同样炸）。改用 `.lnk` 快捷方式绕开：

```powershell
$ws  = New-Object -ComObject WScript.Shell
$lnk = $ws.CreateShortcut("$env:USERPROFILE\Desktop\每日签到.lnk")
$lnk.TargetPath       = 'C:\Users\Admin\Desktop\AI每日签到\一键签到.bat'
$lnk.WorkingDirectory = 'C:\Users\Admin\Desktop\AI每日签到'
$lnk.Save()
```

## 验证

- 修复后 `cmd /c ".\一键签到.bat --list"` 正常输出三行产品信息，末尾 `OK`。
- 全量跑通：三产品签到完成，用时 57 秒，退出码 0。
- 同一台机器上中文 `.lnk` 名称无问题（快捷方式是二进制文件，不经 cmd 解析）。

## 剩余风险

- 如果将来有人把 `checkin.py` 改名回中文，问题会复现。README 里已写明「主程序保持英文名」。
- 若把 .bat 用别的编辑器另存为 LF，同样会复发；用 Git 时该目录建议加 `.gitattributes` 强制 `*.bat text eol=crlf`。

## 相关

- 同批踩坑：`ELECTRON_RUN_AS_NODE` 导致 Electron 客户端启动即退（见 `问题-Electron客户端启动即退-ELECTRON_RUN_AS_NODE.md`）。
- 实际项目：`C:\Users\Admin\Desktop\AI每日签到\`（豆包 / WorkBuddy 中国版 / Qoder 国际版 每日签到）。
