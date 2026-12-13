# IDEA里CCGUI节点路径修复

- **日期**：2026-11-28
- **标签**：#IDEA #JetBrains #Node #CCGUI #插件配置
- **一句话总结**：IDEA 右侧 CC GUI 插件报「Saved Node.js path is not available: D:\Node.js\node.exe」，真因是**同一个 node 路径在 IDE 和插件里各存了一份**，卸载 MSI 版 Node 24 后两份同时成死链；两份都改成现役 `D:\nodejs-current\node.exe` 再在面板点「保存」，红字消失且日志三条正面证据齐了。

## 核心方案与经验

- **两处配置，缺一不可**（`C:\Users\Admin\AppData\Roaming\JetBrains\IntelliJIdea2026.3\options\` 下）：
  - `nodejs.xml` → `<component name="NodeJsLocalInterpreterManager">` 的 `<local-interpreter path="...">`，这是 IDE 那份，日志里 `DependencyHandler` 读的是它。
  - `other.xml` → PropertyService CDATA 里的键 `"claude.code.node.path"`，这是插件自己那份，面板红字与校验读的是它（所以文案是 `Saved Node.js path`）。
- **只在面板里点一次「保存」，或只改 XML，都不够**：实测改完 XML 后重启 IDEA，`09:08:25` 仍读旧路径；必须再在面板输入框里填新路径点「保存」，让插件自己回写，`09:16:06` 才生效。
- 同机的 **PyCharm 也有一份同名 `nodejs.xml`**，`PyCharm2026.3\options\nodejs.xml`，一并改，否则下次在 PyCharm 里同样报错。
- `C:\Users\Admin\AppData\Roaming\JetBrains` 与 `D:\DevCache\AppData-Roaming\JetBrains` 是**同一份**（junction），别当成两份配置分别去改。
- 改前先全盘 grep 插件名与配置键名，确认没有第三处（项目级 `.idea` 里本轮确认无残留）。
- 新 node 与插件是否兼容，用插件自带的桥接层自检，不靠猜：`D:\nodejs-current\node.exe ai-bridge/channel-manager.js system getSdkStatus` → exit 0，返回 `{"success":true,"data":{"claude":{"installed":true,"runtimeKind":"sdk",...}}}`。
- **验收只认日志里的正面证据行**，不认截图里红字消失（红字可能只是被下一次校验覆盖）。

## 踩坑记录

- **问题**：打开 IDEA，右侧 CC GUI 面板只剩一条红字 `Saved Node.js path is not available: D:\Node.js\node.exe`，聊天输入框被它挡在前面，面板不可用。
- **原因**：Node 24 的 MSI 卸载把 `D:\Node.js` 整个目录删了（只剩一个 `4fd7b06.rbf` 残骸，91,694,408 字节、`4D 5A` 头，是原 node.exe 改名后被锁的文件，已在 `PendingFileRenameOperations` 等重启），而 IDE 与插件各自记的绝对路径仍指向这个已不存在的目录。**同一事实存了两份**是根本，"改一处就好"的直觉在这里失效。
- **解法**：把两份 `nodejs.xml`（IDEA + PyCharm）与 `other.xml` 的 `claude.code.node.path` 全部改成 `D:\nodejs-current\node.exe`（version-cache 写 `26.13.1` + node.exe 的 mtime 毫秒 `1795780826510`），重启后在面板里改一次并点「保存」，最后从 `idea.log` 认三条正面行。

- **问题**：改完 XML 重启，红字还在。
- **原因**：IDE 运行中会回写它自己那份配置，且面板读的是插件那份 `claude.code.node.path`——只改文件不触发插件回写，插件仍拿旧值。
- **解法**：面板里手动改一次点「保存」；改完必须回读文件确认没被覆盖。

- **问题**：日志里有 `AcpRuntimeManager - Installing Node.js v24.22.1 ... java.io.IOException: Cannot download 'https://nodejs.org/dist/v24.22.1/node-v24.22.1-win-x64.zip': Remote host terminated the handshake`，容易误判成元凶。
- **原因**：这是 JetBrains Air 的 ACP 运行时自己下载 node 被墙，与 CC GUI 插件无关。
- **解法**：本次不处理（未验证是否会反复重试），排除在根因之外即可。

- **问题**：怀疑「node v26.13.1 太新，插件不兼容」，或「`claude.cmd` 依赖这个 node 路径」。
- **原因/结论**：两者都被证伪——插件自检 exit 0；`C:\Users\Admin\AppData\Roaming\npm\claude.cmd` 指向 `node_modules\@anthropic-ai\claude-code\bin\claude.exe`（原生二进制，版本 2.1.332），与 node 路径无关。

## 可复用内容

修复后的两份 `nodejs.xml`（IDEA 与 PyCharm 内容相同）：

```xml
<application>
  <component name="NodeJsLocalInterpreterManager">
    <local-interpreter path="D:/nodejs-current/node.exe">
      <version-cache version="26.13.1" last-modified="1795780826510" />
    </local-interpreter>
  </component>
</application>
```

`other.xml` 里对应行（改前是 `"D:\\Node.js\\node.exe"`）：

```
"claude.code.node.path": "D:\\nodejs-current\\node.exe",
```

取 node.exe 的 mtime 毫秒值（写 version-cache 时用）：

```powershell
$n = Get-Item 'D:\nodejs-current\node.exe'
[int64]($n.LastWriteTimeUtc - [datetime]'1970-01-01').TotalMilliseconds   # 1795780826510
```

插件桥接层兼容性自检：

```powershell
cd 'C:\Users\Admin\AppData\Roaming\JetBrains\IntelliJIdea2026.3\plugins\idea-claude-code-gui'
D:\nodejs-current\node.exe ai-bridge\channel-manager.js system getSdkStatus
```

验收（日志三条正面行，出现在同一秒即成功）：

```
WebviewInitializer - Saved manual Node.js path: D:\nodejs-current\node.exe
ClaudeSDKBridge - Environment check passed for claude
DependencyHandler - [DependencyHandler] Using configured Node.js path: D:\nodejs-current\node.exe (v26.13.1)
```

日志路径：`C:\Users\Admin\AppData\Local\JetBrains\IntelliJIdea2026.3\log\idea.log`

修改前备份：`G:\AIrenwu\01_任务归档\_backup_idea_nodejs_20261128\`（`nodejs.xml`、`other.xml`、`PyCharm-nodejs.xml`、`fix_node_path.ps1`、修复前后截图）。

面板填路径用的 GUI 脚本要点（`fix_node_path.ps1`）：`SetProcessDPIAware` → 激活 IDEA 窗口 → `WindowFromPoint`/`GetAncestor` 命中判定（不命中就中止，避免敲错窗口）→ 点输入框 → `Ctrl+A` → 粘贴新路径 → 点「保存」；坐标按窗口内相对偏移换算（本例输入框 1910,1196、保存按钮 1735,1250，窗口 rect 170,100–2390,1450）。

环境事实：node 真实位置 `D:\nodejs-current\node.exe`（Junction → `D:\fnm\aliases\default` → `D:\fnm\node-versions\v26.13.1\installation`），版本 v26.13.1；插件 `idea-claude-code-gui` 0.6.7（`lib/idea-claude-code-gui-0.6.7.jar`）。
