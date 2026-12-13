# PowerShell7 升级与全入口默认
- **日期**：2026-11-26
- **标签**：#PowerShell #WindowsTerminal #DSH #注册表 #静默提权 #环境默认
- **一句话总结**：把本机 PowerShell 从 5.1 升到 7.7.0，并让所有入口（Windows Terminal 默认 / 系统 PATH / DSH 内部 shell / .ps1 右键运行）都默认用 7；5.1 是系统组件无法卸载，只能不再被任何默认入口指向。

## 核心方案与经验
- 7.7.0 官方已取消 MSI，只有 `.msixbundle` 与 `.zip`。自动化重的机器选官方 win-x64.zip 解压到经典稳定路径 `C:\Program Files\PowerShell\7`（MSIX 路径带版本号、靠别名解析，不够稳）。
- 下载落 `H:\下载`，sha256 与官方 hashes 一致后再装；装完把重复的 MSIX 用 `Remove-AppxPackage Microsoft.PowerShell` 移除，避免两份 7。
- 系统 PATH 前置 `C:\Program Files\PowerShell\7`，必须保留 `REG_EXPAND_SZ` 类型（`%SystemRoot%` 等展开项不能丢）。
- Windows Terminal 默认 profile 切到 PowerShell 7；5.1 条目 `hidden=true`（隐藏可逆，非删除）。
- DSH 内部 pwsh 执行器通过 profile 的 `cordis.patch.yml` 显式声明 `pwshPath` 固定到 7，volatile 配置热生效、免重启，重启后也稳定命中同一路径。
- .ps1 右键「使用 PowerShell 运行」动词从 5.1 改到 7。
- 5.1 本体 `C:\WINDOWS\System32\WindowsPowerShell\v1.0\powershell.exe` 是 Windows 系统组件，无法卸载。

## 踩坑记录
- **问题**：提权 worker 改系统 PATH 报「无法写入到注册表项」。
  **原因**：`Get-Item` 打开注册表键是只读句柄，`SetValue` 写不进。
  **解法**：用 `[Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($sub,$true)` 以可写方式打开再 `SetValue`，并保 `REG_EXPAND_SZ`。
- **问题**：手动给 Windows Terminal 加 pwsh profile 后出现重复 GUID。
  **原因**：WT 检测到 PATH 里的 pwsh 会自动生成 `source=Windows.Terminal.PowershellCore` 的动态 profile，用的正是知名 GUID `{574e775e-4f2a-5b96-ac1e-a2962a402336}`。
  **解法**：删手动那条，只在 WT 自动那条上定制 name/icon/commandline 并保留 source 字段。
- **问题**：装好 7 后 DSH 内部 pwsh 工具仍跑 5.1。
  **原因**：解析器 `dsh-pwsh-local/resolve.ts` 只在「配置值变化」时重新探测；DSH 启动早于装好 7，构造时回退 5.1 并缓存，`pwshPath` 一直 undefined 不再重探。
  **解法**：在 `cordis.patch.yml` 给 `pwsh-sandbox` 执行器显式声明 `pwshPath`（volatile），getter 检测到变化即重解析，后续命令直接用 7，免重启。
- **问题**：PS 5.1 里 `ProcessStartInfo.ArgumentList` 为 null，报「不能对 Null 值表达式调用方法」。
  **原因**：.NET Framework 无 `ArgumentList`。
  **解法**：改用 `.Arguments` 字符串；读 app.asar 用 `ELECTRON_RUN_AS_NODE=1` + `DSH_NODE_EXECUTABLE`。

## 可复用内容
cordis.patch.yml 追加（DSH 内部 shell 固定到 7，热生效；profile 目录 `D:\DevCache\.dsh\profiles\desktop`）：
```yaml
- id: pwsh-sandbox
  config:
    pwshPath: 'C:\Program Files\PowerShell\7\pwsh.exe'
```

注册表可写打开 + 保类型（改系统 PATH 通用）：
```powershell
$sub='SYSTEM\CurrentControlSet\Control\Session Manager\Environment'
$key=[Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($sub,$true)
$kind=$key.GetValueKind('Path')
$raw=$key.GetValue('Path',$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
$key.SetValue('Path',('C:\Program Files\PowerShell\7;'+$raw),$kind)
$key.Flush(); $key.Close()
```

静默提权启动（`ConsentPromptBehaviorAdmin=0` 时无 UAC 弹窗）：
```powershell
Start-Process powershell -Verb RunAs -WindowStyle Hidden -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',$worker
# worker 用 ASCII-only .ps1 逐行 Add-Content 自写日志；父进程轮询日志找 DONE_OK/DONE_FAIL
# 注意：-Verb RunAs 不能与 -RedirectStandardOutput 同用
```

.ps1 右键运行动词（注册表，改到 7）：
- 键：`HKLM\SOFTWARE\Classes\SystemFileAssociations\.ps1\Shell\Windows.PowerShell.Run\Command`
- 值：`"C:\Program Files\PowerShell\7\pwsh.exe" "-file" " %1 "`

官方包校验：
- `PowerShell-7.7.0-win-x64.zip`，115330228 字节
- sha256 `7c74e03b20a75b59715847439d046a6214b1863ee79b187872980f139bb4a05f`

备份（均在 `H:\下载\pwsh7-backup\`）：`settings.json.bak-20261126-102720`、`cordis.patch.yml.bak-20261126`、`ps1-run-verb.bak.txt`。
