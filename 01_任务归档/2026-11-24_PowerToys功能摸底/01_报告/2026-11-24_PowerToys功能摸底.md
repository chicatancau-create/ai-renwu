# PowerToys功能摸底
- **日期**：2026-11-24
- **标签**：#PowerToys #Windows工具 #配置速查 #CLI #DSC #Junction
- **一句话总结**：确认托盘红圈软件为 Microsoft PowerToys v0.102.3101，实读 38 模块配置摸透功能/热键/当前值，实测 Settings CLI 与 DSC get 两条自动化入口，全量清单落同目录报告。

## 核心方案与经验
- 身份取证：卸载注册表 DisplayVersion=0.102.3101.0（注册名 PowerToys (Preview)）+ 进程列表 + 主配置 powertoys_version 三者互证；安装目录 C:\Users\Admin\AppData\Local\PowerToys 是 Junction → D:\DevCache\AppData-Local\PowerToys（真源在 D），配置数据目录 C:\Users\Admin\AppData\Local\Microsoft\PowerToys 仍在 C；主进程提权 run_elevated=true、开机自启、托盘图标开。
- 主配置 settings.json 的 enabled 映射 38 键：15 开 23 关；模块配置统一结构 {"properties":{键:{"value":…}},"name","version"}；热键对象 {win,ctrl,alt,shift,code,key}，code 为 VK 码（86=V、192=`、32=Space、33=PgUp、34=PgDn）。
- 四条调整入口：① 设置 GUI WinUI3Apps\PowerToys.Settings.exe；② Settings CLI list/status/enable/disable；③ DSC v3 PowerToys.DSC.exe get|set|test|export --module <模块> --resource settings（DSCModules\ 29 个资源，PS7 已装 Microsoft.PowerToys.Configure 可走 winget configure）；④ 直改 json 的 properties.*.value。
- 实测：Settings CLI --help 输出 4 子命令；DSC get --module Awake --resource settings 与 Awake\settings.json 逐键一致。enable/disable 与 DSC set/test/export 未实际执行（未验证）；运行中热改 json 是否被 runner 回写未验证。
- 运维红线：提权主进程非提权 taskkill 杀不掉，须 -Verb RunAs；Junction 目录不能用资源管理器删（跟随联接回收 D 盘真源）。
- 关闭模块（CmdPal/ZoomIt/PowerToys Run 等）本机无 settings.json，热键取文档默认，启用后才生成；Workspaces\workspaces.json（24B）与 Keyboard Manager\default.json 的 remap 当前为空；FancyZones 当前应用布局 priority-grid 3 zone、spacing16。
- 全量 38 模块逐条清单：同目录 01_报告\PowerToys功能与配置摸底.md；手册回写已执行：本地AI使用手册\03-通用\04-工程规范与安全\经验-PowerToys功能配置速查与CLI-DSC自动化入口.md（verified）并补三处索引链接。

## 踩坑记录
- **问题**：安装根调 PowerToys.Settings.Cli.exe 报 CommandNotFoundException（"无法将…项识别为 cmdlet…"）。
- **原因**：Settings CLI 随 WinUI3 重写放在 WinUI3Apps 子目录，不在安装根。
- **解法**：全路径 C:\Users\Admin\AppData\Local\PowerToys\WinUI3Apps\PowerToys.Settings.Cli.exe。
- **问题**：glob 工具以中文路径模式（如 "03-通用/04-工程规范与安全/*"）两次返回 No files found，但目录实际有 README.md 与多个 md。
- **原因**：疑似 glob 对含中文的路径模式匹配失效（未验证）。
- **解法**：改用 pwsh Get-ChildItem -LiteralPath 列目录核实后再补链。

## 可复用内容
```powershell
# 模块开关与状态（子命令来自 --help 实测输出；enable/disable 写效果未验证）
& 'C:\Users\Admin\AppData\Local\PowerToys\WinUI3Apps\PowerToys.Settings.Cli.exe' list
& 'C:\Users\Admin\AppData\Local\PowerToys\WinUI3Apps\PowerToys.Settings.Cli.exe' status <module>
& 'C:\Users\Admin\AppData\Local\PowerToys\WinUI3Apps\PowerToys.Settings.Cli.exe' enable <module>
& 'C:\Users\Admin\AppData\Local\PowerToys\WinUI3Apps\PowerToys.Settings.Cli.exe' disable <module>
# DSC 读配置（已实测与 settings.json 一致）
& 'C:\Users\Admin\AppData\Local\PowerToys\PowerToys.DSC.exe' get --module Awake --resource settings
```
- 配置真源：C:\Users\Admin\AppData\Local\Microsoft\PowerToys\settings.json（enabled 映射）与 <模块目录>\settings.json（properties.*.value）。
- 官方文档：https://learn.microsoft.com/zh-cn/windows/powertoys/ 、https://learn.microsoft.com/zh-cn/windows/powertoys/zoomit
