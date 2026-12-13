# CheatEngine 升级与 D 盘归位

- 开工日期：2026-12-13
- 标签：软件安装、CheatEngine、DeskBox、路径编码、D盘归位
- 验证状态：【已验证】CE 7.7 在 D 盘可正常启动；【部分验证】xmlSimple 报错随英文路径消除（启动无报错弹窗，未逐项截图确认）
- 一句话总结：把单机游戏修改器 Cheat Engine 从中文路径的 7.6 升级到官方 7.7，绕过安装器写死 C 盘的问题整体落到 `D:\Tools\CheatEngine77`，并接入 DeskBox 娱乐组。

## 目标与结论

用户目标：先确认「娱乐组里那个 C 开头的单机游戏数值修改器」叫什么，修好报错并升级到最新版，且按用户硬规则「所有软件一律放 D 盘」归位，最后接入 DeskBox 娱乐组快捷方式。

结论：

1. 该修改器是 **Cheat Engine**（常简称 CE）。原 7.6 在 `D:\_整理\01-软件\08-游戏与硬件\Cheat Engine 7.6`；另有配套管理器 Game Cheats Manager 2.5.5 在 `D:\Game Cheats Manager`。
2. 7.6 报 `module 'xmlSimple' not found` 的根因是安装路径含中文，Lua 模块搜索路径被解析成 `???`。
3. 已升级到官方最新 **7.7**，整体落在 **`D:\Tools\CheatEngine77`**（纯英文路径），C 盘与旧 7.6 均已清干净。
4. DeskBox 娱乐组 `E:\DeskBox\娱乐\Cheat Engine.lnk` 已指向 `D:\Tools\CheatEngine77\cheatengine-x86_64.exe`，实测可正常启动。

## 核心方案与决策

- **版本**：官方 cheatengine.org 最新为 7.7（Linux 7.7.3.1、Mac 7.7）。下载页给出的 Windows 安装包 `https://d26wycat0wzxvu.cloudfront.net/DqbvnGzVZ.exe`，落地 `H:\下载\CheatEngine-7.7-setup.exe`（Inno Setup，6.88 MB）。
- **路径必须纯英文**：CE 的 Lua 模块（如 `xmlSimple`）按安装目录拼 `package.path`，中文目录会被吞成问号导致找不到模块。故新装目录用 `D:\Tools\CheatEngine77`。
- **绕开安装器写死 C 盘**：该 Inno Setup 安装包无视 `/DIR=`（实测 `/VERYSILENT /DIR=... /LANG=en` 与 cmd 传参均仍装到 `C:\Program Files\Cheat Engine`）。采用「先默认装到 C → 整目录复制到 D → 静默卸载 C 那份（保留 D 副本）→ 快捷方式指 D」。
- **启动目标**：7.7 的 `Cheat Engine.exe`（407 KB）只是启动器，从 D 盘双击进程立即退出；真正主程序是 `cheatengine-x86_64.exe`，快捷方式必须指向它。
- **DeskBox 娱乐组机制**：娱乐组是文件夹映射 `E:\DeskBox\娱乐`，DeskBox 监听该目录并自动把新增快捷方式写入 `%LOCALAPPDATA%\DeskBox\data\widget-layout.json` 排序记录，无需手改配置。

## 验证记录

- [通过] `D:\Tools\CheatEngine77` 共 360 个文件，`cheatengine-x86_64.exe`、`Cheat Engine.exe`、`autorun\xml\xmlSimple.lua` 均存在。
- [通过] 启动 `cheatengine-x86_64.exe` 后进程存活、窗口标题 `Cheat Engine`，无启动报错弹窗（说明英文路径下 xmlSimple 正常加载）。
- [通过] `C:\Program Files\Cheat Engine` 已不存在；旧 `D:\_整理\...\Cheat Engine 7.6`（87.6 MB）已删除；开始菜单与 `%TEMP%` 残留已清。
- [通过] `E:\DeskBox\娱乐\Cheat Engine.lnk` 目标 = `D:\Tools\CheatEngine77\cheatengine-x86_64.exe`，目标文件存在。
- [未验证] 未实际对任何游戏改金币（用户仅询问能否操作，未指定游戏与数值）。

## 踩坑记录

### 1. xmlSimple 模块找不到

- 现象：CE 7.6 启动弹窗 `ceshare.lua ... module 'xmlSimple' not found`，路径里中文显示为 `???`。
- 根因：安装目录 `D:\_整理\01-软件\08-游戏与硬件\...` 含中文，Lua 的 `package.path` 无法解析非 ASCII 路径。
- 解法：改装到纯英文路径 `D:\Tools\CheatEngine77`。
- 验证：7.7 从 D 盘启动正常出窗口。
- 边界：以后装 CE 或类似依赖 Lua 模块搜索的软件，路径都不能带中文。

### 2. Inno Setup 安装器无视 /DIR

- 现象：`/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /DIR=D:\Tools\CheatEngine77` 退出码 0，但文件仍落到 `C:\Program Files\Cheat Engine`；换 `/LANG=en`、cmd 传参、清注册表记忆路径均无效。
- 根因：该安装包硬编码了默认目录，或安装脚本不读取 `/DIR`。
- 解法：先让安装器默认装 C，再把整个目录复制到 D，最后运行 C 盘 `unins000.exe` 静默卸载（卸载只清 C 副本，不动已复制的 D 副本），再校正快捷方式。
- 边界：卸载前务必先复制到 D，否则卸载会连源一起删。

### 3. 7.7 主程序闪退

- 现象：`D:\Tools\CheatEngine77\Cheat Engine.exe` 双击进程立即退出（exit 0）。
- 根因：`Cheat Engine.exe` 只是启动器，真正的 64 位主程序是 `cheatengine-x86_64.exe`。
- 解法：快捷方式指向 `cheatengine-x86_64.exe`。
- 验证：进程存活、窗口 `Cheat Engine` 出现。

### 4. 用户硬规则：软件一律装 D 盘

- 现象：默认安装到 `C:\Program Files` 被用户严厉纠正。
- 规则：本机所有软件装 D 盘，不写 `C:\Program Files`。

## 可复用内容

- CE 安装路径必须纯英文，否则 Lua 模块（xmlSimple 等）加载失败。
- CE 官方安装器不吃 `/DIR`；D 盘归位用「装 C → 复制到 D → 卸载 C」套路。
- CE 7.7 桌面快捷方式指向 `cheatengine-x86_64.exe`，不是 `Cheat Engine.exe`。
- DeskBox 娱乐组/格子 = 文件夹映射（如 `E:\DeskBox\娱乐`），往里放 .lnk 即自动出现在格子并写入 `widget-layout.json`。

## 交付物与关联路径

- CE 7.7 安装目录：`D:\Tools\CheatEngine77`（360 文件，主程序 `cheatengine-x86_64.exe`）
- 娱乐组快捷方式：`E:\DeskBox\娱乐\Cheat Engine.lnk` → `D:\Tools\CheatEngine77\cheatengine-x86_64.exe`
- 安装包：`H:\下载\CheatEngine-7.7-setup.exe`（官方 7.7 Inno Setup，6.88 MB）
- DeskBox 布局：`%LOCALAPPDATA%\DeskBox\data\widget-layout.json`（自动记录，无需手改）

## 风险与下一步

- 正版单机游戏若带 DRM/反作弊，CE 附加进程可能被踢或封号，改金币前须确认游戏允许离线修改。
- 火绒大概率会拦 CE 内核驱动，首次使用需用户放行。
- 若后续要真正改金币：需用户提供游戏名与当前数值，CE 才能扫描定位。
- 建议回写手册：是（「CE 安装路径必须纯英文」「安装器不吃 /DIR 的 D 盘归位套路」两条可沉淀进 `本地AI使用手册/03-通用`）。
