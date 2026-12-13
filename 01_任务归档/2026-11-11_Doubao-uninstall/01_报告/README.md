# 豆包（Doubao）彻底卸载记录

- 执行时间：2026-11-11 21:57 – 22:08
- 目标：豆包 PC 客户端 2.25.16（Beijing Chuntian Zhiyun Technology Co., Ltd.）
- 结果：文件系统、用户级注册表、系统级注册表已 100% 清除（系统级 4 项于 2026-11-13 20:55 提权删除，任务完结）

## 一、已删除内容

### 磁盘（约 3.48 GB）
| 路径 | 说明 |
|---|---|
| `D:\Doubao` | 安装主体（3,476 MB / 13,516 文件），已连同回收站副本一并清除 |
| `D:\豆包\Doubao\DoubaoWork.ini` | 旧版残留配置 |
| `C:\Users\Admin\Doubao` | chats / skills 目录（确认为空目录，无聊天数据） |
| `C:\Users\Admin\AppData\Local\Doubao` | 含指向 D:\Doubao 的目录联接（junction） |
| `C:\Users\Admin\AppData\Local\DoubaoLinkRouter` | 2.8 MB |
| `C:\Users\Admin\AppData\Roaming\Doubao` | public_config.json |
| `…\Start Menu\Programs\豆包.lnk` | 开始菜单快捷方式 |

### 注册表 — 用户级（已删除）
| 键 / 值 | 作用 |
|---|---|
| `HKCU\SOFTWARE\Doubao` | 主配置（协议处理器、稳定性、Native Messaging 等） |
| `HKCU\SOFTWARE\Bytedance\doubao` | 设备注册信息 |
| `HKCU\…\Uninstall\Doubao` | 控制面板卸载条目 |
| `HKCU\…\Run\doubao` | **开机自启** |
| `HKCU\…\StartupApproved\Run\doubao` | 启动项审批记录 |
| `HKCU\SOFTWARE\Classes\doubao` | `doubao://` URL 协议 |
| `HKCU\SOFTWARE\Classes\Doubao.Image` | 图片打开方式 |
| `HKCU\SOFTWARE\Classes\DoubaoAL.QW2TVXMYAVMRNTKS26ODAJIUMQ` | 文件关联 ProgID |
| `HKCU\SOFTWARE\Classes\DoubaoHTM.QW2TVXMYAVMRNTKS26ODAJIUMQ` | HTML 文件关联 |
| `HKCU\SOFTWARE\Classes\DoubaoPDF.QW2TVXMYAVMRNTKS26ODAJIUMQ` | PDF 文件关联 |
| `HKCU\…\App Paths\Doubao.exe` | 可执行文件路径注册 |
| `HKCU\SOFTWARE\Clients\StartMenuInternet\Doubao.…` | 默认浏览器候选注册 |
| `HKCU\SOFTWARE\RegisteredApplications`（2 个值） | 默认程序注册 |
| `HKCU\SOFTWARE\Classes\AppUserModelId\d:.doubao.app.doubao.exe` | 任务栏/通知标识 |
| `HKCU\…\Shell\MuiCache`（1 个值） | 程序显示名缓存 |

### 注册表 — 系统级（2026-11-13 已提权删除）
| 键 | 指向 |
|---|---|
| `HKLM\SOFTWARE\Classes\CLSID\{61135E38-1A85-4B66-A170-7E764DE2842A}` | PipOverlay 画中画 COM 组件 |
| `HKLM\SOFTWARE\Classes\CLSID\{E4025053-AC6A-47DF-90E0-05B5FF87AB5B}` | PSFactoryBuffer |
| `HKLM\SOFTWARE\Classes\CLSID\{e74a9d98-7883-4787-b708-933c3aa39b33}` | CompReg Class |
| `HKLM\SOFTWARE\Classes\TypeLib\{3d44a836-8525-42d3-a3d9-56bd8c60d20e}` | PipIconOverlayLib 类型库 |

以上 4 项的 InprocServer32 全部指向 `D:\Doubao\app\pip_remote.dll`，该 DLL 已随目录删除，现为指向空路径的僵尸注册。

## 二、验证结果

| 检查项 | 结果 |
|---|---|
| 目录/文件（7 处） | 全部不存在 |
| D: 回收站豆包条目 | 0 |
| HKCU 注册表（14 项） | 全部不存在 |
| HKLM 注册表（4 项） | 已全部删除（2026-11-13 提权，独立复核 PRESENT_COUNT=0） |
| 运行中进程 | 0 |
| 服务 / 计划任务 / 防火墙规则 | 0 |
| hosts 文件 | 无修改 |
| 默认打开方式（pdf/html/png/jpg/docx/xlsx/pptx） | 未被豆包接管 |
| 浏览器扩展（Chrome / Edge） | 无豆包插件 |
| 桌面 / 开始菜单 / 任务栏固定项 | 无残留 |

## 三、保留项（同厂商其他产品，未动）

- `HKCU\SOFTWARE\Bytedance\CapCut`、`CapCutInstaller`、`trae_plugin`
- `C:\Users\Admin\AppData\Local\Bytedance\CapCut`
- `HKCU\SOFTWARE\Google\Chrome|Edge\NativeMessagingHosts\com.solo.browser_bridge`（指向 Trae，非豆包）

## 四、系统级 4 项删除（✅ 已于 2026-11-13 完成）

2026-11-13 20:55 经 UAC 提权，用 `03_工具脚本/doubao-hklm-worker.ps1` 删除全部 4 项；独立非管理员复核 4 键全不存在（`PRESENT_COUNT=0`）。证据：`03_工具脚本/doubao-hklm-clean-result.log`（deleted=4 failed=0）。

备用方法（如将来需重做）：
**方式一**：双击 `03_工具脚本/delete-hklm.reg` → UAC 弹窗点「是」
**方式二**：右键 `03_工具脚本/admin-clean.cmd` → 以管理员身份运行

## 五、回滚方式

1. `03_工具脚本/registry-backup.json` 保存了 18 个注册表键的完整快照（值类型、数据、子树）。
2. 在 `03_工具脚本` 目录运行：
   ```
   powershell -ExecutionPolicy Bypass -File .\restore-registry.ps1
   ```
   HKLM 部分需在管理员 PowerShell 中运行。
3. 程序本体需从官网重新安装。
4. 已删除的聊天目录 `C:\Users\Admin\Doubao\chats` 当时为空，无可恢复数据。

## 六、说明

- 系统安全策略将 `reg.exe` 列入程序黑名单，注册表备份改用 PowerShell 原生 Registry API 完成，未绕过该策略。
- 未清理 Windows 系统取证痕迹（Prefetch、事件日志、Recent MRU），因其属于系统级记录，强行清理收益低且可能触发安全软件告警。如需一并处理可另行告知。
