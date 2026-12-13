# PowerToys 功能与配置摸底报告（本机 v0.102.3101）

- 摸底时间：2026-11-24 18:18–18:30（Asia/Shanghai）
- 证据来源：本机进程 / 卸载注册表 / 配置文件实读 + Microsoft Learn 中文文档（总览页 2026-10-22 更新、ZoomIt 页 2026-11-16 更新）+ 0.102 发布报道（ghacks / windowsforum / zive）。
- 一句话结论：截图红圈 = **Microsoft PowerToys 托盘图标**；本机 v0.102.3101，38 个模块开关（15 开 23 关）；全部功能、热键、配置路径与自动化入口见下文。本次只摸底，**未改任何配置**。

## 一、身份与安装形态

- 卸载注册名 `PowerToys (Preview)`，DisplayVersion `0.102.3101.0`；主配置 `powertoys_version=v0.102.3101`。
- 安装目录 `C:\Users\Admin\AppData\Local\PowerToys` 是 **Junction → `D:\DevCache\AppData-Local\PowerToys`**（2026-11-24 由 DSH-Guard 迁移；D 侧是真源，勿删联接、勿往 C 写副本）。
- 配置/数据目录 `C:\Users\Admin\AppData\Local\Microsoft\PowerToys`（仍在 C 盘，未迁移）。
- 提权运行：`run_elevated=true`、`is_elevated=true`、`is_admin=true`；开机自启 `startup=true`；托盘 `show_tray_icon=true`；主题 `system`（当前 dark）；`download_updates_automatically=true`；`include_prerelease_updates=false`；`enable_experimentation=true`。
- 当前进程：PowerToys 主进程、PowerToys.AlwaysOnTop、PowerToys.ColorPickerUI、PowerToys.FancyZones、PowerToys.Peek.UI、PowerToys.QuickAccess（托盘快速面板宿主）。
- 主配置 `C:\Users\Admin\AppData\Local\Microsoft\PowerToys\settings.json`：`enabled` 映射 38 键；`enable_quick_access=true` 且 `quick_access_shortcut` 全 0（未设热键，点托盘打开 flyout）；`ignored_conflict_properties.ignored_shortcuts=[]`。

## 二、模块开关现状

- **开（15）**：AlwaysOnTop、ColorPicker、CursorWrap、FancyZones、File Explorer、File Explorer Preview、File Locksmith、FindMyMouse、Image Resizer、Measure Tool、MouseHighlighter、Peek、PowerRename、RegistryPreview、Workspaces。
- **关（23）**：AdvancedPaste、AltWindowCycle、AutoHideCursor、Awake、CmdNotFound、CmdPal、CropAndLock、EnvironmentVariables、GrabAndMove、Hosts、Keyboard Manager、LightSwitch、MouseButtonLock、MouseJump、MousePointerCrosshairs、MouseWithoutBorders、NewPlus、PowerDisplay、PowerToys Run、QuickAccent、Shortcut Guide、TextExtractor、ZoomIt。

## 三、逐模块：功能 · 热键 · 可调项 · 配置路径

配置根 = `C:\Users\Admin\AppData\Local\Microsoft\PowerToys\<模块目录>\settings.json`；结构多为 `{"properties":{键:{"value":…}},"name":…,"version":…}`；热键对象 `{win,ctrl,alt,shift,code,key}`，code 为 VK 码（86=V、192=`、88=X、67=C、77=M、72=H、68=D、80=P、85=U、90=Z、84=T、83=S、82=R、70=F、32=Space、33=PgUp、34=PgDn、191=/、190=.、187==、189=-、112=F1）。

### 已启用

1. **AlwaysOnTop 始终置顶**：Win+Ctrl+X 置顶切换；Win+Ctrl+= / Win+Ctrl+- 调边框不透明度；边框 15px、色 #0099cc、跟随强调色 true、圆角 true、提示音 true、游戏模式不触发 true、excluded-apps 空。
2. **ColorPicker 颜色选取器**：Win+Shift+C 激活；默认复制 HEX；可见格式 HEX/RGB/HSL（另 13 种格式模板在 `visiblecolorformats` 可开）；历史 20 条；主/中/次键动作各可配（activationaction=1、primaryclickaction=0、middleclickaction=1、secondaryclickaction=2）；changecursor=false、showcolorname=false。
3. **CursorWrap 光标跨屏环绕**：Win+Alt+U 开关；auto_activate=false；拖拽时禁用 true；wrap_mode=0、activation_mode=0；单屏禁用 false。
4. **FancyZones 窗口布局**：Win+Shift+` 开编辑器；Shift+拖拽吸附 true；Win+PgDn / Win+PgUp 区内切换窗口 true；快速布局切换 true + 闪 zone true；overrideSnapHotkeys=false、跨显示器移动=false、restoreSize=false、appLastZone=false；高亮 #0078D7 50%；显示 zone 编号 true。当前应用布局 = priority-grid 3 zone、spacing 16、sensitivity-radius 20（`applied-layouts.json`，monitor BOE0D55 与 Default_Monitor，虚拟桌面 {E8160730-D1D1-40CA-AD49-BA5406266704}）；`custom-layouts.json` 空（28B）、`layout-hotkeys.json` 空。数据文件：applied-layouts / custom-layouts / default-layouts / layout-hotkeys / layout-templates / editor-parameters.json。
5. **File Explorer 加载项**（含 File Explorer Preview 子开关）：svg/md/monaco/gcode/bgcode/qoi 预览+缩略图开；pdf 预览/缩略图关；stl 缩略图开（色 #FFC924）；monaco 自动换行开、字号 14、上限 50KB、sticky scroll 开、minimap 关；svg 背景模式 0 白底。
6. **File Locksmith 文件占用查询**：资源管理器右键「什么在使用此文件?」；无独立 settings.json；CLI = 安装根 `FileLocksmithCLI.exe`。
7. **FindMyMouse 查找鼠标**：activation_method=2（自定义热键）Win+Shift+F；聚光灯半径 100、背景 #80000000、spot #80FFFFFF、动画 500ms、初始 zoom 9；摇鼠标参数备用（distance 1000 / interval 1000 / factor 400）；游戏模式不触发。
8. **Image Resizer 图像缩放**：右键菜单；尺寸 小 854×480 / 中 1366×768 / 大 1920×1080 / 手机 320×568（unit=3 像素）、自定义 1024×640；文件名模板 `%1 (%2)`；JPEG 质量 90；shrinkOnly=false、replace=false、ignoreOrientation=true；CLI = `WinUI3Apps\PowerToys.ImageResizerCLI.exe`。
9. **Measure Tool 屏幕标尺**：Win+Ctrl+Shift+M；边缘容差 30；十字色 #FF4500；单位 0=像素；ContinuousCapture=false、DrawFeetOnCross=true。
10. **MouseHighlighter 鼠标荧光笔**：Win+Shift+H；左键晕 #a6FFFF00 黄 / 右键 #a60000FF 蓝；半径 20、不透明度 166、淡出延迟 500 / 持续 250ms；auto_activate=false、spotlight_mode=false。
11. **Peek 速览**：Ctrl+Space 预览选中文件；Space 激活 true；失焦关闭 false；删除确认 true；AlwaysRunNotElevated=true；任务栏图标 true。
12. **PowerRename 批量重命名**：右键菜单；搜索/替换/正则/撤销；选项在对话框内，无独立 json。
13. **RegistryPreview 注册表预览**：.reg 可视化编辑；default_reg_app=false（未设为 .reg 默认打开方式）。
14. **Workspaces 工作区**：Win+Ctrl+Alt+Z 打开编辑器/启动器；快照存 `workspaces.json`（当前 24B 空，无快照）；sortby=0。

### 未启用（热键为配置中保存的默认值）

15. **AdvancedPaste 高级粘贴**：Win+Shift+V 粘贴 UI；Win+Ctrl+Alt+V 纯文本；markdown/json 热键未设；AI 关（IsAIEnabled=false、providers 空）；custom-actions 空；附加动作 image-to-text 隐藏、paste-as-file 与 transcode(mp3/mp4) 显示但子热键未设；CloseAfterLosingFocus=false。
16. **AltWindowCycle 窗口切换器**（官方代号 window-hopper）：Alt+` 下一个 / Alt+Shift+` 上一个，**仅循环当前焦点应用自己的窗口**，不是全局 Alt+Tab 替代。
17. **AutoHideCursor 自动隐藏光标**：hide_on_typing=true、hide_on_idle=false、idle_delay_ms=5000。
18. **Awake 唤醒**：mode=0（跟随当前电源计划=不干预）；keepDisplayOn=false；定时 1 分钟；expiration 2026-08-12 旧值；customTrayTimes 空。
19. **CmdNotFound 找不到命令**：PowerShell 7 模块，命令失败时建议 winget 包；本机 PS7 Modules 目录仅 `Microsoft.PowerToys.Configure` → 该模块未安装（与关闭一致）。
20. **CmdPal 命令面板**：本机未生成 settings.json（仅日志）；0.102 紧凑模式带 quick-access shelf：固定 ≤9 命令，Alt+1..9 执行、Alt+Shift+1..9 仅选中；内置扩展 `Microsoft.CmdPal.Ext.PowerToys.exe`。
21. **CropAndLock 裁剪和锁定**：Win+Ctrl+Shift+R reparent / Win+Ctrl+Shift+T 缩略图 / Win+Ctrl+Shift+S 截图裁剪。
22. **EnvironmentVariables 环境变量**：按 profile 分组管理；LaunchAdministrator=true。
23. **GrabAndMove 抓取和移动**：修饰键 modifierKey=0 + 窗口内任意处拖拽移动/调大小；useAltResize=true、shouldAbsorbAlt=true、showGeometry=false、游戏模式不触发。
24. **Hosts 主机文件编辑器**：图形化编辑 hosts；无独立 json。
25. **Keyboard Manager 键盘管理器**：remap 全空（`default.json` remapKeys.inProcess=[]、remapShortcuts.global/appSpecific=[]）；多配置 activeConfiguration=default、keyboardConfigurations=[default]；0.102 UI 重构。
26. **LightSwitch 灯开关**：scheduleMode=Off；lightTime=480(08:00) / darkTime=1200(20:00)；手动切换 Win+Ctrl+Shift+D；changeSystem/changeApps 均 true；经纬度 0.0（日出日落模式备用）。
27. **MouseButtonLock 鼠标按钮锁定**：rmb_lock_enabled=true（长按 1200ms 锁右键、移动 5px 取消）；左/中键关。
28. **MouseJump 鼠标跳转**：Win+Shift+D 缩略图总览跳屏；thumbnail 1600×1200。
29. **MousePointerCrosshairs 指针十字线**：Win+Alt+P 十字线；Win+Alt+. 滑行光标；色 #FF0000 75%、半径 20、厚 5、白边 1；gliding speed 25 / delay 5。
30. **MouseWithoutBorders 无界鼠标**：TCP 15100；EasyMouse=1（全屏时禁用 true）；共享剪贴板/传文件 true；WrapMouse true；切换机器热键 F1（HotKeySwitchMachine=112）；EasyMouse 开关 Win+Ctrl+Alt+E、锁机 Win+Ctrl+Alt+L、重连 Win+Ctrl+Alt+R；MachinePool=":,:,:,:" 未配对。
31. **NewPlus 新建+**：模板目录 `C:\Users\Admin\AppData\Local\Microsoft\PowerToys\NewPlus\模板`；HideFileExtension/HideStartingDigits true；ReplaceVariables=false。
32. **PowerDisplay 电源显示**：Win+Ctrl+Shift+P flyout；DDC/CI 控外接显示器亮度/对比度/音量/输入源/色温；托盘图标 true、profile 切换器 true、识别显示器按钮 true；monitors=[] 未登记。
33. **PowerToys Run 快速启动器**：Alt+Space；结果 4 条；排序 most_recently_used；use_pinyin=false；override_win_r/s=false；插件 20 个（`RunPlugins` 目录）：Calculator、Folder、History、Indexer、OneNote、PowerToys、Program、Registry、Service、Shell、System、TimeDate、UnitConverter、Uri、ValueGenerator、VSCodeWorkspaces、WebSearch、WindowsSettings、WindowsTerminal、WindowWalker。
34. **QuickAccent 快速重音**：activation_key=2（枚举值，长按 input_time_ms=300 出重音条）；语言 ALL；工具条 Top center；游戏模式不触发。
35. **Shortcut Guide 快捷键指南**：Win+Shift+/；v2.0（含应用快捷键检索）；theme=system；window_position=0。
36. **TextExtractor 文本提取器**：Win+Shift+T 屏幕 OCR；PreferredLanguage 空=自动。
37. **ZoomIt**（Sysinternals 并入）：默认热键 Ctrl+1 缩放 / Ctrl+2 绘图 / Ctrl+3 休息计时（默认 10 分钟）/ Ctrl+4 实时缩放 / Ctrl+5 录制（默认 MP4）/ Ctrl+Shift+5 区域录制 / Ctrl+Alt+5 窗口录制 / Ctrl+6 截图 / Ctrl+Shift+6 存文件 / Ctrl+Alt+6 截图 OCR / Ctrl+7 DemoType / Ctrl+8 滚动截图 / Ctrl+Shift+8 滚动存文件 / Ctrl+9 DemoMirror / Ctrl+Shift+9 区域镜像 / Ctrl+Alt+9 窗口镜像；0.102 新增截图听写（拖选时按 Space 说话，设备端识别）；录制后剪裁编辑器可拼接片段（硬切/淡黑/淡白）；本机未启用 → 配置未生成（`HKCU\Software\Sysinternals\ZoomIt` 不存在）。
38. **QuickAccess 托盘快速面板**（全局开关 enable_quick_access=true）：点托盘图标弹 flyout 直达各工具；热键未设。

## 四、以后要调功能时的四条入口（前两条已实测）

1. **设置 GUI**：`WinUI3Apps\PowerToys.Settings.exe`（或托盘图标）。
2. **Settings CLI（已验证 --help）**：`WinUI3Apps\PowerToys.Settings.Cli.exe` 子命令 `list` / `status <module>` / `enable <module>` / `disable <module>`。注意：在安装根直接调 `PowerToys.Settings.Cli.exe` 报 CommandNotFoundException——它在 **WinUI3Apps 子目录**。
3. **DSC v3（已验证 get）**：安装根 `PowerToys.DSC.exe get|set|test|export --module <模块> --resource settings`；实测 `get --module Awake --resource settings` 返回与 settings.json 一致的 JSON；`DSCModules\` 下 29 个 `microsoft.powertoys.*.dsc.resource.json`；PS7 已装 `Microsoft.PowerToys.Configure` 模块 → 可走 winget configure 声明式管理。
4. **直接改 json**：`%LOCALAPPDATA%\Microsoft\PowerToys\<模块>\settings.json` 的 `properties.*.value`；改完建议重启对应模块/PowerToys，或改用 UI/CLI/DSC（运行中热改是否被 runner 回写**未验证**）。

其他 CLI：安装根 `FancyZonesCLI.exe`、`FileLocksmithCLI.exe`；`WinUI3Apps\PowerToys.AdvancedPaste.Cli.exe`、`PowerToys.LightSwitch.Cli.exe`、`PowerToys.PowerDisplay.Cli.exe`。
备份恢复：安装根 `backup_restore_settings.json` + 设置内备份/恢复功能。

## 五、本机运维红线

- 主进程提权：非提权 taskkill 杀不掉（手册已验证）；需 `-Verb RunAs` worker（本机 ConsentPromptBehaviorAdmin=0 可静默）。
- 安装目录是 Junction：资源管理器删除会跟随联接回收 D 盘真源（手册踩坑已验证）；停用/迁移走 DSH-Guard 清单。
- 热键冲突登记在主配置 `ignored_conflict_properties.ignored_shortcuts`；各模块有游戏模式排除与 excluded_apps。
- 日志：各模块目录 `Logs\`、`RunnerLogs\`、`etw\`；FancyZones 当前日志目录 v0.102.3101。
- 版本通道：注册名带 Preview 但 `include_prerelease_updates=false`；更新自动下载 true。

## 六、未验证 / 留给用户决策

- 关闭模块（CmdPal/ZoomIt/Run 等）本机无配置文件，热键取文档默认；启用后才生成。
- QuickAccent `activation_key=2`、GrabAndMove `modifierKey=0` 的枚举语义未在本机验证（设置页可见中文标签）。
- 是否启用某些模块（如 Awake、TextExtractor、CmdPal）属用户决策；本次只摸底未改任何配置。
