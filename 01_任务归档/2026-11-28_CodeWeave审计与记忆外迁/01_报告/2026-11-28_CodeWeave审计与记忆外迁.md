# CodeWeave 全量审计与 MemSearch 记忆外迁

- **日期**：2026-11-28
- **标签**：#CodeWeave #代码审计 #MemSearch #DSH插件 #仓库门禁 #记忆迁移
- **一句话总结**：用 4 路只读子代理 + 领队亲核把 CodeWeave 三端审出 83 项问题并落成文档台账；同时把 MemSearch 插件写进仓库根的 `.memsearch/` 通过「项目外覆盖表」彻底迁出，仓库零改动、`check-layout` 恢复 exit 0；澄清「7 天后必卡死」实为移动端 H5/H6 缺陷，与 MemSearch 无关。

## 核心方案与经验

### 一、多路只读审计怎么分工（可复用套路）

- 分 4 个子代理，各管一块互不重叠：`web-deep`（前端模块图/孤儿/循环依赖、hooks↔server 路由映射、后端安全面）、`app-deep`（Qt 架构映射、`ui_main.cpp` 剖析、outbox 正确性、启动链失败模式）、`mobile-deep`（6 个 Kotlin 逐行 + 风险清单逐条核实 + 构建环境）、`cross-deep`（门禁脚本实现审计、契约三方 diff、配置一致性、三端启动脚本、git 卫生）。
- 给子代理的统一约束：**不改文件、不 git 写、不覆盖产物构建、可跑只读快速检查**；输出要求「中文 + 绝对路径 + 行号 + 严重度 + 已确认/疑似」。
- 领队**必须亲核关键缺陷**，不能只信子代理。本轮亲核 5 处，其中 1 处纠正了子代理的误报（环境变量端口 8787 实为 4273）、1 处证实了「`/api/auth/me` 无会话返回 200 `{"data":null}`」。
- 问题去重后按 `blocker/high/medium/low` 固定编号（B2/H16/M37/L28 = 83 项），逐个写明路径行号与证据，便于后续派活。

### 二、MemSearch 记忆目录写进仓库根 → 项目外解决

- **根因**：`@zilliz/memsearch-dsh` 0.1.10 的 `memsearchDirFor` 只认全局环境变量，否则回落到「项目根 + `.memsearch`」：
  ```js
  function memsearchDirFor(projectDir) {
    return process.env.MEMSEARCH_DIR || join(projectDir, '.memsearch');
  }
  ```
  对「把记忆数据放到仓库之外、又不影响本机其他项目」的场景没有可用手段。
- **解法（全在 DSH profile 侧，仓库 0 改动）**：给插件加一个**按项目覆盖表**的出口：
  - 覆盖表路径：`<profile>/memsearch-dir-overrides.json`，profile 由 `process.env.DSH_PROFILE_DIR` 或 `resolve(PLUGIN_DIR,'..','..','..')` 推导；
  - `memsearchDirFor` 改为三级：`MEMSEARCH_DIR` > 覆盖表命中（返回绝对路径）> `join(projectDir,'.memsearch')`；任何解析异常回退默认，保证不影响其他项目；
  - 覆盖表内容：
    ```json
    { "G:/CodeWeave": "D:/DevCache/.dsh/profiles/desktop/project-memory/G--CodeWeave" }
    ```
  - 键值都 `resolve()` 后去尾斜杠、转小写比较；反斜杠/大小写/尾斜杠写法均能命中。
- **必须重启宿主**：改磁盘上的插件文件不会换掉进程内已加载的模块。本轮在没重启的窗口期，旧进程又往仓库根写了一次 `.memsearch/`，证明这一点。
- **反例（不要这么做）**：把 `.memsearch` 加进仓库白名单 / `.gitignore`、或在仓库根放 `.memsearch.toml`。前者把环境问题固化进仓库、换机器复发；后者本身就是在往项目里塞文件。本轮这两种都做过，已全部回滚。

### 三、两份「同名但互有独有内容」的记忆文件怎么合并

- 情况：仓库根 `2026-11-27.md`（10780B/354 行，含 `## Session 12:51`）与项目外 `2026-11-27.md`（10125B/219 行，含 `## Session 09:34`）。
- **不能凭大小或时间戳直接删小的那份**。做法是**逐行子集比对**：
  ```powershell
  $ra = Get-Content $a; $rb = Get-Content $b
  ($ra | Where-Object { $rb -notcontains $_ }).Count   # a 独有行数
  ($rb | Where-Object { $ra -notcontains $_ }).Count   # b 独有行数
  ```
  实测根内独有 64 行、项目外独有 68 行 → 两份都不能删。
- 合并：剥掉各自的 `# YYYY-MM-DD` 一级标题，按时间顺序（早的在前）拼接，重新加回标题。结果 572 行 / 20897B，`## Session 09:34` @:3、`## Session 12:51` @:220。
- **合并后必须反向校验**：对两份原件逐个非空行判断是否存在于合并结果，缺一即失败。实测两份均「缺失 0 行」。
- 原件先备份再动手（本轮备份 `05_原件备份\DSH-memsearch备份\memsearch-merge-20261128\`，2026-12-11 从 `G:\数据库\DSH\` 归位回本任务夹）。

### 四、向量库索引里的旧路径怎么清干净

- 只搬文件不够：`.index-state.json` 里的 `paths` 仍写着旧仓库路径，检索结果会返回已不存在的目录。改 `paths` 后仍不够——Milvus 集合里已落的 chunk 保留了旧 source 元数据。
- 正确顺序：① 改 `.index-state*.json` 的 `paths`；② **只重置本项目这一个集合**再强制重建：
  ```powershell
  memsearch reset --collection ms_codeweave_344941e9 --yes
  memsearch index <记忆目录> --collection ms_codeweave_344941e9 --force
  ```
- **务必按 `--collection` 精确指定**，不要用会波及全部集合的写法（本机该向量库共 9 个集合：`memsearch_chunks` 默认集合 + 8 个 `ms_*` 项目集合，分属不同项目）。
- 验证方式：跑几条代表性查询，统计结果里旧路径命中次数必须为 0、新路径有命中。

### 五、文档「只追加」怎么做到可核对

- 给每份旧文档顶部加特注块时，在块内写明「本文件仅追加 N 行、正文 0 处修改」，N 取自真实 `git diff --numstat`，并另写校验脚本比对「声明行数 == 实际增行」，16/16 全部一致。
- **自查抓到一次不诚实记录**：某文档特注声称「未改动下方原文」，实际 `git diff` 为 `+11/-2`（追加之外还替换了 2 行）。处置是整份 `git checkout --` 回退、只追加重做，并修正 3 处引用行号。教训：写「没改」之前必须真的跑 `git diff --numstat` 看删除列。
- 跨目录深度的相对链接容易坏，统一改成纯路径文本（反引号包裹）更稳。

## 踩坑记录

- **问题**：改 62KB 的插件 `index.js`，用 `IndexOf($oldStart)`/`IndexOf($oldEnd)` 截断拼接后文件只剩 13,858B，尾部导出与全部实现丢失。
- **原因**：字符串索引截断对「多处相似片段」和末尾边界没有保护，一次越界就吃掉整段。
- **解法**：从 `node_modules` 完好副本拷回源文件；改用 edit 工具做**精确字面替换**。**改大文件永远不要用 IndexOf 截断拼接。**

- **问题**：`check-layout` 反复报 `根目录禁止新增散落内容：.memsearch`，改完白名单还复发。
- **原因**：宿主插件进程内仍持有旧模块，磁盘改了不生效，继续按老逻辑写仓库根。
- **解法**：项目外覆盖表 + **重启 DSH**；重启后实测新会话记忆已落在项目外，门禁 exit 0。

- **问题**：装的自定义 git hook 导致 `git checkout` 报 `error: cannot spawn .git/hooks/post-checkout: No such file or directory`。
- **原因**：钩子文件是 LF 且无 shebang，Windows 下 git 无法执行。
- **解法**：立即删除该钩子恢复（只在 `.git/hooks` 留 `.sample`）。**给 Windows 仓库装钩子必须带 shebang + CRLF 或改用 `core.hooksPath` 指向可执行包装。**

- **问题**：把「7 天后必卡死」误当成 MemSearch 问题排进建议优先级。
- **原因**：用户原话「我知道 7 天后必卡死」出现在讨论重启 DSH 的段落里，语境误导；实际指的是移动端会话 TTL 到期。
- **解法**：翻原始记忆定位到真实语境（`2026-11-27.md` 第 195 行「移动端 H5/H6 …… 它现在会让用户 7 天后必然卡死」），并在台账与手册两处写明归属，避免后续接手者再混。

- **问题**：台账里残留多处「已修」，但对应改动当晚已被回滚。
- **原因**：先写「已修」再回滚，状态没逐条回填。
- **解法**：以真实命令输出为准逐条重写（`check-layout` 实跑、`.env.local` 实读、`git diff` 实测），并在登记表里加「本结论优先于前文所有旧说法」的声明。

## 可复用内容

### 门禁白名单类脚本的测试写法（node:test，精简示意）

> 说明：下面按本轮实际写过的 `check-layout.test.mjs`（先在仓库内建、后按用户要求移出仓库）**精简示意**，不是逐字原文件。

```js
import test from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'

test('脚本在干净目录 exit 0', () => {
  const out = execFileSync(process.execPath, ['工程文件/工具/check-layout.mjs'], { encoding: 'utf8' })
  assert.match(out, /Layout passed/)
})

test('白名单外新增条目必须失败', () => {
  // 在临时目录放一个白名单外的 stray.txt，断言脚本以非 0 退出
})
```

### 校验「文档声称的追加行数」与 git 实际是否一致

```powershell
$stats = @{}
git -c core.quotepath=false diff --numstat | ForEach-Object {
  $p = $_ -split "`t"; $stats[$p[2]] = [int]$p[0]
}
foreach ($f in @($stats.Keys)) {
  $t = Get-Content -LiteralPath $f -Raw -Encoding utf8
  $m = [regex]::Match($t, '这段特注块（(\d+) 行）')
  if ($m.Success -and [int]$m.Groups[1].Value -ne $stats[$f]) { "不一致: $f" }
}
```

### 判断两份文件是否有「互有独有内容」

```powershell
$a = Get-Content $fileA; $b = Get-Content $fileB
"$fileA 独有: " + ($a | Where-Object { $b -notcontains $_ }).Count
"$fileB 独有: " + ($b | Where-Object { $a -notcontains $_ }).Count
```

### DSH 插件本地补丁的同步链（避免重装丢失）

- 源补丁留在 `<profile>/local-patches/<插件名>/`，写一个 `sync-*.ps1` 把补丁逐个 SHA-256 校验后推到 `node_modules`；
- 插件升级/重装后或换机器时重跑该脚本即可恢复；
- 脚本注释里写明「不再往任何代码仓库装 git 钩子、也不让仓库门禁调用本脚本」，避免把宿主问题绑进项目。

### 本次关键路径速查

- 审计台账（项目内）：`G:\CodeWeave\工程文件\实况审计-20261126\`（00 总账 / 01 网页端 / 02 应用端 / 03 移动端 / 04 横切 / 05 改动登记）
- 覆盖表：`D:\DevCache\.dsh\profiles\desktop\memsearch-dir-overrides.json`
- 记忆落点：`D:\DevCache\.dsh\profiles\desktop\project-memory\G--CodeWeave\memory\`
- 向量库：`D:\uv\data\memsearch\milvus.db`（本项目集合 `ms_codeweave_344941e9`）
- 门禁：`node 工程文件/工具/check-layout.mjs`（本轮实测 exit 0）
- 合并备份：`05_原件备份\DSH-memsearch备份\memsearch-merge-20261128\`（2026-12-11 归位）
