# CodeWeave 项目封存与备份区改名（2026-12-11）

## 元信息
- **开工日期**：2026-12-11
- **最后更新日期**：2026-12-11（第 4 波续聊：06 目录身份登记 + 手册导航补全）
- **标签**：项目封存 / 私有仓库推送 / 永久删除 / 备份区改名 / 引用批量替换 / 数据归口登记 / 跨会话任务
- **验证状态**：【已验证】（三处 SHA 一致 + 6 关键文件哈希三端一致 + 备份侧关键文件 5/5 ✓ + 41 文件 348 处替换零残留 + 续聊后 DSH 三件在新位置 ✓ + check-workspace.ps1 写后基线对比）
- **一句话总结**：把 CodeWeave 项目从本机永久删除、源码推到 GitHub+GitCode 双私有仓库封存（GitHub 同时归档），资料库 13.72 GB 经哈希核验后保留到 `G:\数据库\`，再把 `G:\数据备份\` 改名为 `G:\数据库\` 并批量更新 41 个活文档里的 348 处引用；续聊把 AI 工具备份（DSH 136 KB）从数据库归位回 AI 任务区，并在 workspace.md / AGENTS.md 登记 `G:\数据库\` 为工作区外纯数据归口。

## 目标与结论

用户要求把 CodeWeave 项目从本机剥离并私有化封存，等以后有时间再重启；同时把备份目录 `G:\数据备份\` 改名为 `G:\数据库\`，专门放数据用，资料库上移到备份区根下方便日常使用。

**最终状态**：
- `G:\CodeWeave\`（14.35 GB）已永久删除；源码 main HEAD = `4c878146ef294800d8629defd6fc4d65e053254e` 同步推送到 GitHub + GitCode，双端 main SHA 与本地完全一致
- GitHub 仓库已 `isArchived=true, isPrivate=true`；GitCode 仓库 `private=true, public=false`（GitCode/Gitee API 不支持 archive 字段）
- `G:\数据库\` 就位（续聊后只剩 13.72 GB 资料库 + README，纯数据归口；DSH 136 KB 已迁出回 AI 任务区）
- 累计释放 G 盘空间 **18.24 GB**（生成物 2.29 + 项目 14.76 + 后续清理 1.19）

## 核心方案与决策

### 1. 远端选型：GitCode 而非 Gitee
用户原指令要求推 Gitee，但本机凭据管理器实测只有 GitHub / GitCode / AtomGit 三家，**没有任何 Gitee 凭据**。同时项目文档明确写「GitCode 与 AtomGit 已合并为同一平台」——最初我误把它当成两个独立平台去问用户"还有一个 GitHub"，被用户驳回。教训：**读到的文档要完整对到上下文中**，不要把同一平台的两个名字当成两个目标。

最终选 **GitCode `zhoumoyukuai/CodeWeave`** 作国内主仓 + **GitHub `chicatancau-create/CodeWeave`** 作海外镜像仓。

### 2. 敏感信息处置
对暂存的 119 文件扫描后，命中敏感内容仅出现在审计台账文档（H8/H10 描述问题的本机路径与手机号）——用户拍板「原样保留」因仓库私有。数据文件（users.json、.env.local、密钥）全程被 `.gitignore` 排除，未入 Git。

### 3. 三处一致性核验（不只看退出码）
推送后必须做**浅克隆 + 关键文件 SHA-256 三端一致**：
- 本地 main / GitHub main / GitCode main 三处 SHA 一致
- 从两端各 `git clone --depth 1` 到 TEMP，各 2519 文件
- 6 个关键文件 SHA-256 三端完全一致：安装清单.md、AGENTS.md、00_实况总账.md、app.tsx、unified_content_source.cpp、MainActivity.kt

### 4. 备份区抢救的「先做 fetch 再 reset」套路
资料库备份侧在工作副本里有 2 个未提交修改（content-manifest.json、同步记录.json）。先 `git push backup-archive main` 被拒（非裸仓库 main 已检出，denyCurrentBranch），改为**备份侧 `git fetch work-source main` + `git reset --hard 2eec5b5`**——但 reset --hard 会冲掉刚复制进去的未提交文件，**必须重新抢救一次**并二次哈希核验。教训：**`git reset --hard` 之后一定要回检刚抢救进去的文件是否还在**。

### 5. 永久删除前的「junction 防爆」与「活体服务占用」
- `.local/` 下有 4 个 junction（app/prep/qt/mobile）指向项目内目录。删除整目录前必须先用 `cmd /c rmdir` 拆掉 junction，否则 Remove-Item -Recurse 会跟随联接删到目标位置。
- 删除时报 `.instance.sqlite` 被 PID 19292 的 node.exe 占用——这是 CodeWeave 的 4173 服务在跑。停掉服务（Stop-Process -Id 19292 -Force）后再删。教训：**永久删除前必须 netstat + 文件锁检查**。

### 6. 备份区改名的「先改引用再改目录」顺序
改名前先用脚本扫 `G:\airenwu\` 和 `D:\Skills\` 下所有 `.md/.ps1/.py/.mjs/.txt/.json`（跳过 `.bak` 和 `.jsonl`），把字面量 `数据备份` 批量替换为 `数据库`（共 41 文件 348 处），**再改目录名**——这样改名瞬间引用已就位，不留断链窗口。
**不改** `D:\DevCache\` 下的历史会话归档（`.jsonl` 快照、`.bak`、codex-global-state.json、DSH 插件缓存），这些是过去状态的快照，改它们等于篡改历史。

## 验证记录

| 检查 | 结果 |
|---|---|
| GitHub / GitCode / 本地 main SHA 三处一致 | 【已验证】 `4c878146ef294800d8629defd6fc4d65e053254e` |
| 浅克隆 GitHub + GitCode 各 2519 文件 | 【已验证】 |
| 6 个关键文件 SHA-256 三端一致 | 【已验证】 |
| GitHub 已设私有 + 归档 | 【已验证】 `gh repo view` 返回 `isArchived:true, isPrivate:true` |
| GitCode 已设私有 | 【已验证】 API 返回 `private:True, public:False` |
| 备份侧关键文件 5/5 存在 | 【已验证】 资料库 .git/HEAD、3 个抢救文件、android 配置 |
| 备份侧 git HEAD = `2eec5b5` | 【已验证】 |
| 永久删除后 `G:\CodeWeave` 不存在 | 【已验证】 |
| 引用替换后 airenwu + Skills 无「数据备份」残留 | 【已验证】 |
| 写前基线 | 退出码 1（FAIL 1 `@AutomationLog.txt` 根目录散件 + WARN 2 历史例外，均不归本次管） |
| 写后基线 | 待写后测 |

## 踩坑记录

### 坑 1：把同一平台两个名字当成两个目标去问用户
- **现象**：用户说"推 Gitee"，本机没找到 Gitee 凭据，反问用户时把 GitHub 漏在选项外
- **根因**：项目文档里明确写「GitCode 与 AtomGit 已合并为同一平台」，我读过但没在提问时把它和"用户说的 Gitee 就是 GitCode"对应起来
- **解法**：用户直接骂回来"这3个当中有两个是一个，懂吗？我说的get就是这个呀"，锁定 GitCode
- **验证**：推送 + 私有化 + SHA 核验通过
- **边界**：教训是**读到的文档要在提问前主动映射到用户的口语化表达**，不要机械地按字面匹配

### 坑 2：`git push` 到非裸仓库已检出分支被拒
- **现象**：`git push backup-archive main:main --force` 报 `refusing to update checked out branch`
- **根因**：备份目录是非裸 git 仓库且 main 已 checkout，git 默认 `receive.denyCurrentBranch=refuse`
- **解法**：在备份侧 `git fetch work-source main && git reset --hard <目标 SHA>`，由拉取方主动同步
- **验证**：`git rev-parse HEAD` 与工作副本一致
- **边界**：仅适用于备份方有完整工作树且不需要保留本地未提交修改的场景

### 坑 3：`git reset --hard` 冲掉刚抢救进去的未提交文件
- **现象**：先把 3 个未提交文件复制进备份，再做 `git reset --hard 2eec5b5`，结果备份工作树被重置，刚复制的文件被覆盖回已提交版本
- **根因**：reset --hard 会用 HEAD 覆盖工作树
- **解法**：reset 之后**再抢救一次**那 2 个未提交文件，并重新核验哈希
- **验证**：备份侧 `git status -s` 显示和工作副本一致的 2 个未提交修改
- **边界**：任何「先复制文件再 reset」的序列都要回检

### 坑 4：删除整目录被 `.instance.sqlite` 文件锁阻塞
- **现象**：`Remove-Item -Recurse` 报 `being used by another process`
- **根因**：CodeWeave 4173 服务（PID 19292，node.exe）持有 SQLite 实例文件锁
- **解法**：`netstat -ano | findstr :4173` 找到进程 → `Stop-Process -Id 19292 -Force` → 重试删除
- **验证**：删除完成，释放 14.76 GB
- **边界**：永久删除任何项目前，必须 netstat + 句柄扫描确认无占用

### 坑 5：`.local/` 下 junction 会被 Remove-Item 跟随
- **现象**：删除 `G:\CodeWeave\` 整目录时，`.local/app` 等 4 个 junction 指向项目内目录，递归删除会穿透
- **根因**：PowerShell `Remove-Item -Recurse` 默认跟随 junction
- **解法**：先用 `cmd /c rmdir` 拆掉 4 个 junction（不删目标），再 Remove-Item 整目录
- **验证**：junction 全部拆除后再删主目录
- **边界**：删除任何含 junction 的目录前必须先拆

### 坑 6：改名目录前必须先改引用，否则留断链窗口
- **现象**：用户要求把 `G:\数据备份\` 改名为 `G:\数据库\`，本机 airenwu + Skills 工作区共 41 个文件 348 处引用旧名
- **根因**：直接改目录名会让所有引用立刻失效
- **解法**：先用 PowerShell 脚本扫活文档批量替换字面量（UTF-8 无 BOM 写回），**再改目录名**
- **验证**：改名后 `Get-ChildItem ... Select-String '数据备份'` 在 airenwu + Skills 零命中
- **边界**：不改历史快照（`.jsonl`、`.bak`、DevCache 归档），它们是过去状态的证据，改它们等于篡改历史

## 可复用内容

### 三端 SHA + 关键文件哈希核验脚本模板
```bash
# 本地 main / GitHub / GitCode 三处 SHA 一致
git ls-remote https://github.com/<owner>/<repo>.git refs/heads/main
git ls-remote https://gitcode.com/<owner>/<repo>.git refs/heads/main
git rev-parse main

# 浅克隆两端到 TEMP
TMP="$TEMP/verify-$(date +%s)"
git clone --depth 1 --branch main <remote1> "$TMP/r1"
git clone --depth 1 --branch main <remote2> "$TMP/r2"

# 关键文件三端哈希
for f in 安装清单.md AGENTS.md; do
  sha256sum "<local>/$f" "$TMP/r1/$f" "$TMP/r2/$f"
done
```

### 永久删除含 junction 目录的安全序列
```powershell
# 1. 找占用
netstat -ano | Select-String ':<port>'
# 2. 停服务
Stop-Process -Id <pid> -Force -Confirm:$false
# 3. 拆 junction（不删目标）
cmd /c "rmdir `"<path-to-junction>`""
# 4. 再删整目录
Remove-Item -LiteralPath <target> -Recurse -Force -Confirm:$false
```

### 备份侧拉取工作副本的 git 历史
```powershell
# 备份侧操作（不是工作副本侧 push）
Push-Location <备份目录>
git remote add work-source <工作副本路径>
git fetch work-source main
git reset --hard <目标 SHA>
# 关键：reset 后必须重新抢救未提交文件
Pop-Location
```

### 大批量改目录名 + 更新活文档引用
```powershell
# 只扫活文档位置（airenwu、Skills），跳过历史归档
$scanRoots = @('G:\airenwu', 'D:\Skills')
$files = Get-ChildItem $scanRoots -Recurse -File -Force |
  Where-Object { $_.Extension -match '^\.(md|ps1|py|mjs|txt|json)$' -and $_.Name -notmatch '\.bak[-.]?' -and $_.Name -notmatch '\.jsonl$' }
foreach ($f in $files) {
  $raw = [IO.File]::ReadAllText($f.FullName, [Text.Encoding]::UTF8)
  if ($raw.Contains('旧名')) {
    $new = $raw.Replace('旧名', '新名')
    $utf8NoBom = New-Object System.Text.UTF8Encoding $false
    [IO.File]::WriteAllText($f.FullName, $new, $utf8NoBom)
  }
}
# 再改目录名
Rename-Item -LiteralPath '旧路径' -NewName '新名'
```

## 交付物与关联路径

| 类型 | 路径 | 说明 |
|---|---|---|
| 源码主仓 | `https://github.com/chicatancau-create/CodeWeave` | 私有 + 归档，main SHA `4c87814` |
| 源码镜像仓 | `https://gitcode.com/zhoumoyukuai/CodeWeave` | 私有，main SHA `4c87814` |
| 安装清单 | 仓库根 `安装清单.md`（已入 Git） | 三端环境/构建/验收/备份恢复完整清单 |
| 资料库唯一副本 | `G:\数据库\全栈工程师学习资料库\` | 13.72 GB / 378,202 文件 / HEAD `2eec5b5` |
| DSH 历史保险 | `01_任务归档\2026-11-28_CodeWeave审计与记忆外迁\05_原件备份\DSH-memsearch备份\` | 136 KB，续聊时从 `G:\数据库\DSH\` 归位回产生它的任务夹 |
| 数据归口 README | `G:\数据库\README-备份归口说明.md` | 续聊后重写：定位为纯数据归口 |
| 数据归口登记 | `.agents\rules\workspace.md` 第 1 节 + `AGENTS.md` 摘要第 1 条 | 2026-12-11 增，让 AI 任务区知道 `G:\数据库\` 存在 |

## 续聊合并（2026-12-11 晚，同一任务线）

用户要求：数据库只留数据；AI 操作记录/脚本/AI 工具备份回 AI 任务区；要让 AI 任务区里的 AI 知道 `G:\数据库\` 的存在。

| 操作 | 源 | 目标 |
|---|---|---|
| 移动 | `G:\数据库\DSH\`（3 件 / 136 KB） | `01_任务归档\2026-11-28_CodeWeave审计与记忆外迁\05_原件备份\DSH-memsearch备份\`（该批备份正是 11-28 那次任务产生的原件） |
| 修引用 | 该任务主报告 2 处 `G:\数据库\memsearch-merge-20261128\`（原文漏写 `DSH\` 一层） | 改为 `05_原件备份\DSH-memsearch备份\memsearch-merge-20261128\` 相对路径 |
| 登记 | `workspace.md` 第 1 节表格新增一行 | 工作区外的纯数据/学习资料/跨项目共享数据 → `G:\数据库\`；不放 AI 操作记录 |
| 登记 | `AGENTS.md` 摘要第 1 条 | 同步登记 `G:\数据库\` 归口 |
| 重写 | `G:\数据库\README-备份归口说明.md` | 定位改为"数据归口"，明确 AI 操作记录/脚本/AI 工具备份回 AI 任务区 |

**验证**【已验证】：`G:\数据库\` 只剩 `全栈工程师学习资料库\` + README；DSH 三件在新位置完整；workspace.md 与 AGENTS.md 均含登记行；`2026-11-28_CodeWeave审计与记忆外迁` 主报告 2 处路径已修。

**教训**：当初把 DSH 备份放进"数据库"是分类错误——它是 AI 工具的修前快照，不是用户数据。按新定位"数据库只放纯数据"应回 AI 任务区。

## 风险与下一步

### 已封存项目的后续入口
- **克隆源码**：从 GitHub 或 GitCode `git clone`
- **先读 `安装清单.md`**：含三端技术栈、依赖安装、初始化、端口、构建/启动/验收命令、`.local` junction 重建、已知坑（H8 移动端 SDK 不可复现、H12 开发代理死端口 4273 需改 4173）
- **再读 `工程文件/实况审计-20261126/00_实况总账.md`**：83 项问题台账
- **重启开发前要拍板的 7 个决策**：应用端定位、users.json 处置、包体阈值、ui_main 拆挂具、移动端范围、CI 启用、性能复测

### 遗留事项
1. **本机 `D:\DevCache\CodeWeave-Gradle\`、`D:\DevCache\CodeWeave-Android-SDK\` 等目录未删**——按用户"不动整机公共 SDK"指令保留；如需清理，路径在 `D:\DevCache\` 下
2. **本机已安装的 CodeWeave Qt 应用**（`%LOCALAPPDATA%/Programs/CodeWeave/`）未卸载——按用户"不要求保留 Qt EXE"指令保留；如需卸载走 Windows 设置
3. **GitCode 不支持归档功能**——私有已是最高封存级别
4. **审计台账含真实手机号**——按用户拍板"原样保留"，双仓均私有；若以后要转公开，务必先脱敏

### 后续是否建议回写手册
**建议回写**（已全部执行完毕，见第 3 波续聊）：
- `规则-永久删除含junction目录的安全序列`（坑 4+5）✅ 已写
- `经验-备份侧拉取git历史的fetch-reset套路与reset后二次抢救`（坑 2+3）✅ 已合并进经验-项目封存与迁移的可复用模板
- `经验-大批量改目录名前先批量替换活文档引用`（坑 6）✅ 已合并进经验-项目封存与迁移的可复用模板
- `经验-项目封存的三处SHA与关键文件哈希核验模板`（可复用内容第 1 条）✅ 已合并进经验-项目封存与迁移的可复用模板
- `规则-AI工具备份与用户数据分家：G:\数据库只放纯数据`（续聊合并）✅ 已写

## 第 3 波续聊（2026-12-11 深夜，提交推送与手册回写）

用户授权"提交并推送，后续建议回写和优化按最优解最后一波处理"。

### 提交双推（3 波）

| 波次 | SHA | 内容 |
|---|---|---|
| 第 1 波 | `4e13b1f` | CodeWeave 封存 + 工作区盘点：13 文件 +76/-20 行 |
| 第 2 波 | `d210fd9` | 手册回写 4 条：6 文件 +231 行 |
| 第 3 波 | `ec4e5d7` | 06-第三方工具记忆补入库：153 文件 +8057 行 |

**三处 SHA 一致核验**（每波都做）：本地 / GitHub / GitCode 全部一致。

### 手册回写 4 条（按最优解合并）

| 手册 | 类型 | 来源 |
|---|---|---|
| `规则-永久删除含junction目录的安全序列` | 规则 | 坑 4+5 实测 |
| `规则-AI工具备份与用户数据分家-G数据库只放纯数据` | 规则 | 续聊合并核心规则 |
| `经验-项目封存与迁移的可复用模板` | 经验 | 合并 3 个中优先级建议 |
| `经验-工作区索引差异比对与工作区外资源登记` | 经验 | 合并 2 个低优先级建议 |

**合并理由**：原建议 7 条里，中优先级 3 条都是"项目封存/迁移"场景可复用模板，低优先级 2 条都是工作区整理方法论——按场景合并比逐条写更易检索。

同步更新：04-工程规范与安全/README.md 追加 4 行 + 通用索引.md 追加 4 行。

### 06-第三方工具记忆 补入库

此前遗留：`本地AI使用手册/03-通用/06-第三方工具记忆/`（154 文件 / 1.1 MB）未入库。
**最优解**：补入库——`.gitignore` 第 39 行已放行、密钥扫描干净、属手册一部分（Qoder/WorkBuddy 反馈记忆库）。
153 文件 +8057 行（1 个文件已在先前提交入库）。

### 踩坑记录（第 3 波新增）

**坑 7：GitHub push schannel 错误与代理抖动**
- **现象**：`git push origin main` 报 `schannel: server closed abruptly (missing close_notify)`，改 `http.sslBackend=openssl` 报 `CONNECT tunnel failed, response 502`，改直连报 `Could not connect to server`
- **根因**：本机代理临时抖动，git 全局没配 `http.proxy` 但走系统代理，schannel 与 openssl 都受影响
- **解法**：等几秒后**直接重试 `git push origin main`**（不改任何配置）即成功；核验用 `gh api` 走 API 通道绕开 git 协议
- **验证**：第二次 push 成功，`gh api repos/.../branches/main` 返回 SHA 与本地一致
- **边界**：代理抖动时不要乱改 git 配置，直接重试或换 API 通道核验

### 自检与核验

| 检查 | 结果 |
|---|---|
| 写前基线 | 退出码 0（FAIL 0 + WARN 2 历史存量） |
| 写后基线 | 退出码 0（FAIL 0 + WARN 2 历史存量） |
| 新增 FAIL | 0 |
| 密钥扫描（13+6+153 文件） | 干净 |
| 暂存精确性 | 只含本会话改动，未误带其他会话文件 |
| 禁区 | 活体依赖、历史例外、证据日志内容全部未动 |

### 未做的事
- 其他会话的未提交改动未碰（`02_项目代码/dsh-preset-switcher/client.js`、手册里 10+ 个前端/后端文件、脚本库 11/12 目录等）——按规范"只提交自己的文件"

## 第 4 波续聊（2026-12-11 深夜，06 目录身份登记）

用户问"这两个东西，我不删了吗？你什么情况？"——指 `06-第三方工具记忆/` 目录。此前第 3 波已补入库，但手册导航里没登记它的身份。

### 处理：补登记而非删除

**最优解**：不删，补登记——06 目录是 Qoder/WorkBuddy 已卸载工具的历史记忆库（2026-12-08 迁入，原目录已删，唯一副本），已入库（`ec4e5d7`），属手册一部分。但手册 README 目录结构表里没有它，通用索引里只有一笔带过。

| 补在哪 | 补了什么 |
|---|---|
| 手册 `README.md` 目录结构表 | 新增 `03-通用/06-第三方工具记忆` 行，标明"历史留档：Qoder 2026-12-09 卸载、WorkBuddy 同日卸载的运行期记忆库，2026-12-08 迁入，原目录已删。只读检索用，不代表现行规则" |
| `03-通用/通用索引.md` 分类行 | 补全同样说明 |

### 提交双推（第 4 波）

- **SHA**：`19e322ef7b7d63c50ec5f0d5b7c4e1a259676683`
- **内容**：2 文件 +2/-1 行（手册 README + 通用索引）
- **三处一致**：本地 / GitHub / GitCode 全部一致
- **踩坑**：GitCode/GitHub push 首次报 `schannel: failed to receive handshake`，等 5 秒重试即过（坑 7 再次验证）

### 自检与核验

| 检查 | 结果 |
|---|---|
| 写前基线 | 退出码 0（FAIL 0 + WARN 2 历史存量） |
| 写后基线 | 退出码 0（FAIL 0 + WARN 2 历史存量） |
| 新增 FAIL | 0 |
| 三处 SHA 一致 | ✅ `19e322e` |

### 06 目录的最终定位

**留在手册里，当历史档案**。哪天用户想彻底清掉，说一声——已入 Git 双远端，删本地也不丢内容。
