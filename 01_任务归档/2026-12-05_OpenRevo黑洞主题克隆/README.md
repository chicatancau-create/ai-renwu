# 2026-12-05 OpenRevo 主题克隆与风格统一（星云黑洞 · 深色玻璃）

## 一、任务目标

- 保留原 FrostWall（`05-frostwall.css`）原型不动，另克隆一套新主题 `06-nebula-drawer.css` 做改造。
- 背景使用用户指定的**紫橙蓝星云黑洞图**（已裁掉底部任务栏、去除右下角头像与日期水印），主界面、迷你抽屉、插件页共用同一张内嵌静态壁纸。
- **弃用白色卡片**：卡片/面板改为深空半透明玻璃背板（深紫/深蓝灰低透明度），文字用浅星云色，强调色取自紫 / 橙 / 蓝，与星云背景协调。
- 配色工坊（`colors.html`，以 srcdoc 内嵌进 `index.html`）内部样式一并改为深色玻璃，不遗漏小窗格。

> 说明：宿主 WebView 无壁纸引擎/动态壁纸读取 API，背景只能内嵌**静态图**；桌面壁纸切换或幻灯片轮播后，主题内图片不会自动跟随，需按本 README 末尾"重新取图"步骤刷新。

## 二、实际改动清单

### 2.1 插件目录 `C:\Users\Admin\AppData\Roaming\OpenRevo\plugins\theme-pack\`

| 文件 | 改动 |
|---|---|
| `themes\06-nebula-drawer.css` | 克隆自 05；背景内嵌用户星云黑洞 JPEG；末尾覆盖层改为深色玻璃：卡片背板 `rgba(28,22,52,.58)`、浅字 `#F2ECFF/#CDBEE8/#A796C9`、紫蓝渐变主操作。**暗色基调补全**：05 原型头部用 `:root:root` 提升优先级写死浅色变量/白卡/深字，末尾深色变量块同步升级为 `:root:root`；并按原型头部审计清单补全局暗色兜底（主窗/迷你抽屉容器卡片与文字、`:has(.tuning-card)` 全局深字与白 footer、`:where(:has(.gpu-mode-card))` GPU 页白底深字描边、导航标签/切换卡/胶囊/睡眠卡、迷你徽章白底与深靛文字、迷你选中态），逐段压过原型浅色规则。 |
| `theme.css` | 宿主启动注入的默认皮肤，固化为与 06 主题同一份内容（避免重启后回退到旧副本）。 |
| `plugin-compat.css` | 重写为 v1.2.0 深色玻璃版：`color-scheme: dark`；插件页卡片/按钮/徽章/输入/日志/表格/滚动条统一深色玻璃与浅字；末尾深色兜底覆盖各插件自带浅色变量与未命中类名。 |
| `colors.html` | 移除失效相对路径 link；内联深色兼容样式；在 `</head>` 前注入"星云深色玻璃变量覆盖 + 类级深色兜底"；重新 base64 内嵌进 `index.html`。 |
| `index.html` | 配色工坊内嵌块重新生成；外层保留兼容层 link。 |
| `manifest.json` | 描述更新（六套主题 + 星云联动主题）。 |
| `assets\black-hole-preview.jpg` | 主题卡片预览图，星云缩略。 |
| `assets\black-hole-fallback.jpg` | 壁纸兜底静态图，星云压缩版。 |

### 2.2 运行镜像 `C:\Users\Admin\AppData\Roaming\OpenRevo\plugin_storage\theme-pack\`

与插件目录同步：`themes\06-nebula-drawer.css`、`theme.css`、`plugin-compat.css`、`colors.html`、`index.html`、两张 assets 图片哈希一致。

### 2.3 其余插件页（各新增一行兼容层 link，无其他改动）

- `battery-hardware-limit\index.html`、`battery-hardware-limit\slot.html`
- `ec-config\index.html`
- `gpu-curve-tuner\index.html`
- `hotkey-binder\index.html`
- `process-manager\index.html`

新增内容均为：
```html
<link rel="stylesheet" href="../theme-pack/plugin-compat.css" />
```

### 2.4 未改动（原型保留，已逐字节比对）

- 五套原生主题：`01-win11.css`、`02-cream.css`、`03-cyber-bulb.css`、`04-nacho-neko.css`、`05-frostwall.css`，与 `05_原件备份` 哈希一致。
- 各插件业务逻辑 JS、侧车程序、安装器、配置数据未改动。

## 三、目录分层

```
2026-12-05_OpenRevo黑洞主题克隆\
├─ README.md                         本说明
├─ 02_证据日志\                       实测/预览截图
├─ 03_工具脚本\                       幂等补丁脚本（背景替换 + 兼容层 + colors 内嵌）
├─ 04_产物\                          最终可部署文件副本
│  ├─ 06-nebula-drawer.css / theme.css
│  ├─ plugin-compat.css / colors.html / index.html / manifest.json
│  ├─ 主题预览.html                   深色玻璃 mock 预览（引用 assets 兜底图）
│  └─ assets\ 预览图、兜底图、星云素材源（source-nebula-raw.png 原始图、nebula-wall-1920.jpg 处理后壁纸）
└─ 05_原件备份\                       改造前 plugins 与 plugin_storage 完整备份（回滚用）
```

## 四、验证结果

- `[通过]` 正式目录与运行镜像目标文件哈希一致（theme.css / 06 主题 / 兼容层 / index / colors / 两张图）。
- `[通过]` `index.html` 内嵌 colors base64 可正常解码，含深色变量覆盖与类级兜底、浅字 `#F2ECFF`。
- `[通过]` 主题 CSS 大括号配对（415/415）；末尾深色变量块为 `:root:root`，表面/文字/边框变量全部覆盖原型浅色变量。
- `[通过]` 无旧 webp / `black-hole-loop` 引用；插件页无旧素材引用；五套原型主题与备份哈希一致。
- `[通过]` 头部原型段仍保留深字/白底字面量（05 自带，未改动原型字节），已由末尾高优先级兜底段在选择器层面压过；兜底段覆盖主窗、迷你抽屉、调校页、GPU 页、导航/切换卡/徽章/选中态。
- `[未执行]` 未在 OpenRevo 真实运行窗口内逐插件点验；背板壁纸与深色玻璃观感需在真实 `.acrylic-container` / 迷你抽屉窗口查看。无头预览演示容器自身底色会盖住 html 背景，属预览方式限制。

## 五、回滚方式

1. 关闭 OpenRevo。
2. 用 `05_原件备份\plugins\` 覆盖回 `C:\Users\Admin\AppData\Roaming\OpenRevo\plugins\`；
   用 `05_原件备份\plugin_storage\` 覆盖回 `C:\Users\Admin\AppData\Roaming\OpenRevo\plugin_storage\`。
3. 删除 `plugins\theme-pack\themes\06-nebula-drawer.css` 与 `plugins\theme-pack\plugin-compat.css`（克隆产物，备份中本就不存在）。
4. 重启 OpenRevo。

## 六、重新取背景图（换图后）

1. 新图裁掉任务栏/水印，缩到 ≤1920 宽、JPEG 质量 80 左右；生成 data URI。
2. 替换 `06-nebula-drawer.css` 中 `--nx-wall` / `--nx-mini-wall` 及背板 url；同步 `theme.css`、运行镜像与 `04_产物`。
3. 在外观中心重新应用一次主题（或重启宿主）。

## 七、风险与注意事项

- 背景为静态内嵌图，**不随动态壁纸/幻灯片实时联动**；轮播到另一帧后需重新取图。
- 兼容层以 `!important` 兜底深色；个别插件若后续升级新增浅色/深色类名，可能需要再补选择器。
- 未改动 `D:\open-revo\open-revo.exe` 本体。

## 八、本轮补充（v1.3 主窗口 Web 层兜底）

### 8.1 已落地改动

- 在 `06-nebula-drawer.css` / `theme.css` 末尾追加"深色兜底 v1.3"段：对主窗口内置 Web 页漏网的分段/分组/形态切换控件、其余按钮与图标按钮、容器面板行背板、文字、输入下拉统一做深色玻璃兜底（深空背板 `rgba(28,22,52,.58)`、浅字 `#F2ECFF`、选中项紫蓝渐变白字）。
- 三处哈希一致：正式目录 `plugins\theme-pack`、运行镜像 `plugin_storage\theme-pack`、归档 `04_产物`（`theme.css` 与 `06-nebula-drawer.css` 同为 MD5 `0399e62c…`）；兼容层 `plugin-compat.css` 本轮未改动，三处保持 `7925810b…`。

### 8.2 仍未解决（宿主原生壳层，主题 CSS 不可覆盖）

- **各插件页顶部白色标题横条**，以及横条右侧"刷新 / 独立视窗运行"浅色按钮：经排查由宿主 **Slint 原生子进程**在 WebView 上方统一渲染（exe 内日志：`Detected Slint native tab plugin → docking via native child` / `Spawned Slint embedded child process`；标题文案来自 i18n `s_318/s_319`）。这一层**不是 Web 文档元素**，注入 WebView 的主题 CSS 无法穿透。
- 本机受限：宿主前端 bundle 未落地磁盘；PE 节区仅含机器码、SVG、i18n 与 Slint 编译产物；无前端源码 / 未打包 JS / asar；无 WebView 远程调试端口；设备自动化读取超时。因此拿不到壳层真实 DOM 类名，无法写精准选择器。
- **系统功能开关页"唤醒面板形态"白底分段按钮**：该页属主窗口内置 Web 页，理论上 CSS 可覆盖；但真实类名被压缩在 exe 内、本机无法还原，本轮以通配选择器兜底，**存在未命中残留的风险**，需重启后在真实窗口点验。

### 8.3 缓解方向（需软件官方或源码支持）

- 原生 Slint 标题条/按钮的配色，需软件官方提供原生主题令牌（`SlintThemeTokens`）配置项，或修改 Rust/Slint 源码重新打包；当前主题包层面无法改变该原生层底色。
- 可在 OpenRevo 外观设置里先找有无"深色/浅色"原生开关（对应 `config.json` 的 `theme_mode`），切换后观察原生标题条是否跟随。
