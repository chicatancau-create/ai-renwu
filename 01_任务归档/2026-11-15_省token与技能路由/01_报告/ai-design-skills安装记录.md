# ai-design-skills 安装记录

- 时间：2026-11-15 02:20–02:27
- 任务来源：用户「ai-design-skills 这是一个做网页的工具，你把这个工具下载到本地。它是做动态网页的，我看着效果不错，把它截进来了」
- 结论：**已安装、已接进总路由、已通过上游校验闸门与本机体检**。默认窗口仍只有 headroom + skill-router 两个。
- 备注：用户提到截图，但该消息未附带图片，**未收到截图**；按仓库名精确定位上游。

---

## 一、上游确认

| 项 | 值 |
|---|---|
| 仓库 | **elayadesign/ai-design-skills** |
| Stars | 15532 |
| License | MIT |
| 主语言 | Python（仅校验脚本） |
| 体积 | 158 KB / 9 文件 / 209982 B |
| 默认分支 | main |
| HEAD | `456d9e0d3e2d`（2026-11-01T23:24:09Z） |
| description / homepage | 均为空 |

同名仓库另有 `Owl-Listener/ai-design-skills`（204★）与 `AIGC-adu/ai-design-skills`（9★），按星数量级与「动态网页」描述排除。

**取法**：`raw.githubusercontent.com` 在本机 DNS 不通（`[Errno 11004] getaddrinfo failed`），全部走
`api.github.com/repos/<owner>/<repo>/contents/<path>`（base64 解码）。上游副本当时留在
`G:\AIrenwu\_audit\ai_design_upstream\repo\`，**已于 2026-11-15 收尾清理时删除**（冗余：实体已落
`D:\Skills\landing-page-design`、`D:\Skills\figma-designer` 并进了 git 双远端，上游本身在 GitHub 上）。

上游给的装法是 `npx skills add elayadesign/ai-design-skills`（需 Node）。**本机没走它**——
PATH 上的 node/npx 指向 Doubao 沙箱运行时，且本机技能架构是「实体进 D:\Skills + 默认窗口只放两个」，
所以按本地 `install-github-skill-on-windows-qoder` 流程手工落位。

## 二、装了什么

两个技能，都是纯 Markdown 指令集，无可执行载荷：

| 技能 | SKILL.md | 作用 |
|---|---|---|
| `landing-page-design` | 22115 B / 479 行 | 落地页/营销页：结构 + 转化文案 + 视觉方向 + **动效** |
| `figma-designer` | 22079 B / 405 行 | 在 Figma 里按真实结构做设计：组件/文本样式/自动布局/变量/全状态 |

落位（各 3 文件，`copytree` 原样字节，dirty=0）：

```
D:\Skills\landing-page-design\{SKILL.md, LICENSE, PROVENANCE.md}
D:\Skills\figma-designer\{SKILL.md, LICENSE, PROVENANCE.md}
```

`PROVENANCE.md` 记录上游 URL / commit / 日期 / MIT / 取法 / 审计结论。

**没有 pin 进 `D:\Skills-active`**：默认窗口仍是 headroom + skill-router 两条联接，
遵守用户长期规则「所有 Agent 默认只开两个工具」。要用时由 skill-router 判定后直接 read 对应 SKILL.md。

### 「动态网页」核实到具体条款（不是凭名字推断）

`landing-page-design` 里确实有强制动效规范：

- **B7 Motion**：禁用浏览器默认曲线 `ease` / `linear` / `ease-in-out`；只动 `transform` 与 `opacity`；必须尊重 `prefers-reduced-motion`。
- **Scroll reveals**：元素入视口时上升 32px + 透明度 0→1，600–800ms；用 IntersectionObserver 或 Framer Motion `whileInView`；**禁止未节流的 scroll 监听**。
- **B11 Tagline reveal（强制）**：标语逐词按阅读顺序点亮，每词一个 IntersectionObserver 或 rAF 节流。

## 三、审包结论：干净

- 9 文件 / 209982 B，逐个读过。
- **注入扫描 0 命中**：24 条模式（`ignore previous` / `忽略上述` / `rm -rf` / `curl|sh` / `eval` / `exec` /
  `subprocess` / `os.system` / `rmtree` / `urllib` / `socket` / base64 解码 / `Remove-Item` / `reg add` / `schtasks` …）。
- **BOM / CRLF 0**（全 LF、无 BOM）。
- 唯一脚本 `scripts/validate_skills.py`（4053 B）是纯 frontmatter 校验器，需 PyYAML；
  配套 `tests/test_validate_skills.py`（4981 B）。无网络、无子进程、无文件写入。
- LICENSE 完整 MIT。

## 四、验收（都实际跑过）

1. **上游校验闸门**：DSH 的 python 缺 PyYAML，改用 `D:\uv\tools\headroom-ai\Scripts\python.exe`（PyYAML 6.0.3）
   跑 `validate_skills.py` 扫全库 → `Checked 44 skill(s), 7 with problems`。
   **7 条全是既有已知例外**（5 个厂商前缀目录名≠name、`brave-web-search` name=`web-search`、
   `impeccable` description 1598>1024），**新装的两个 0 问题**。
2. **路由打分实测**：
   - 「做一个动态网页落地页，要有滚动动画效果」→ **landing-page-design 18.7**（命中 落地页/动态网页/动画/滚动动画），次 impeccable 5.6。
   - 「在 figma 里画组件和设计变量」→ **figma-designer 10.4**，次 fs-frontend 4.3。
3. `router.py sync` → **53 skills**（原 51 + 2）；`router.py doctor` → **OK: 库/窗口/联接/命名全部正常**。
4. `audit_all.py` → **FAIL=0 / PASS=49 / WARN=5 / INFO=2**（WARN 全为历史日志与 WorkBuddy 旧损坏）。
5. `skill_shield.py --once --snapshot` → 已镜像 + 快照
   `G:\AIrenwu\03_备份\_backup\skill-shield\skills-20261115-022617.zip`（12 文件 60215 B）。

### 已知依赖缺口（如实告知）

`figma-designer` 要调用 Figma MCP 的 `use_figma` 工具。实测
`.codex\config.toml`、`.claude\settings.json`、`.claude.json`、`.cursor\mcp.json`
**全部 0 处提到 figma** → **没装 Figma MCP 之前，它只能给设计建议，不能真在 Figma 里动手**。
`landing-page-design` 无外部依赖，可直接用。

---

## 五、施工期间抓到的事故：批量搬迁工具正在反复删技能库

这是本次安装过程中最值得记录的事，**不是本次安装造成的**。

### 症状

`edit` 改完 `router.py` 报成功，下一条 python 立刻
`can't open file 'D:\Skills\skill-router\router.py': [Errno 2]`；
DSH 技能目录里 headroom / skill-router 反复消失又出现。

### 取证

`G:\AIrenwu\脚本库\07_机器修复与clash清理\who_reverted.py` 解析回收站 `$I` 元数据：

- 02:15 之后 **13467 条删除**。
- 所有 agent home 被改名成 `.<name>.__moving` 暂存名：
  `.cc-switch` / `.lingma` / `.zcode` / `.qoder-cli` / `.tokentracker` / `.openclaw` / `.kimi-code` / `.continue` …
- **两次**回收 `D:\Skills\{headroom,skill-router}` 的全部文件：**02:22:56–59** 与 **02:23:43–44**。
- `D:\DevCache\.headroom` 也在 02:23:13 / 02:23:15 被删。

### 根因

搬迁工具「移动」各 agent 技能根里的**联接**时，**Windows shell 跟随联接，把 `D:\Skills` 里的真源一起回收**。
与 02:04:06 那次事故是同一个机制——**联接给了唯一真源，也给了唯一毁灭点**。

### skill_shield 的表现（无过错，但节拍不够）

读源码确认：它只在库文件缺失 / 0 字节时还原，**永不覆盖非空文件、永不删除**。
它每 20s 把库补回来，所以表现为「反复消失又出现」。
**但 20s 节拍慢于批量删除**：我刚写的 `router.py`（21949 B）在 02:23:43 被回收，来不及镜像。

### 恢复

`G:\AIrenwu\01_任务归档\2026-11-15_省token与技能路由\03_工具脚本\recover_router.py` 从回收站挑出 21949 B 那份（`$R45EM1Y.py`，含新 TRIGGERS）原样写回；
旧版备份到 `G:\AIrenwu\03_备份\_backup\router-recovery\`；随后立刻镜像 + 快照。

### 搬迁已结束（复查）

- `.__moving` 目录 **0 个**，63 个 agent home 全部恢复正常名。
- `.headroom` 存在，manifest 与 models.json 都在。
- **8787 /health → 200 healthy v0.44.0；15721 /health → 200**。
- 库现况：headroom 1 文件、skill-router 12 文件、新装两技能各 3 文件；
  Skills-active 两条联接 + 2 个 WorkBuddy 迁移 JSON。

### 给用户的操作纪律

**批量搬迁 / 清理 agent 数据目录之前，先把各 agent 技能根里的联接摘掉，或者先把 `D:\Skills` 复制一份到搬迁范围之外。**
否则 shell 会跟着联接把真源删掉——这次是第三次了。自愈盾能兜底，但**刚写还没镜像的内容仍会丢**。

---

## 六、新增文件

| 路径 | 作用 |
|---|---|
| `D:\Skills\landing-page-design\` | 新技能（3 文件） |
| `D:\Skills\figma-designer\` | 新技能（3 文件） |
| `G:\AIrenwu\01_任务归档\2026-11-15_省token与技能路由\03_工具脚本\gh_find_design.py` | GitHub 搜同名仓库并按星数排序 |
| `G:\AIrenwu\01_任务归档\2026-11-15_省token与技能路由\03_工具脚本\gh_design_tree.py` | 列仓库树 + HEAD commit |
| `G:\AIrenwu\01_任务归档\2026-11-15_省token与技能路由\03_工具脚本\gh_design_fetch.py` | 走 contents API 下载全部文件 |
| `G:\AIrenwu\01_任务归档\2026-11-15_省token与技能路由\03_工具脚本\install_design_skills.py` | 审包（注入/BOM/CRLF）+ 落位 + 写 PROVENANCE |
| `G:\AIrenwu\脚本库\07_机器修复与clash清理\who_reverted.py` | 回收站取证：谁在什么时候删了什么 |
| `G:\AIrenwu\01_任务归档\2026-11-15_省token与技能路由\03_工具脚本\recover_router.py` | 从回收站恢复被删的 router.py + 评估搬迁损伤 |
| ~~`G:\AIrenwu\_audit\ai_design_upstream\repo\`~~ | 上游原样副本（9 文件）——**收尾时已删**，实体在 `D:\Skills\` 且已进 git 双远端 |

`D:\Skills\skill-router\router.py` 的 TRIGGERS 新增两条；`catalog.json` / `CATALOG.md` 已 sync 到 53。
