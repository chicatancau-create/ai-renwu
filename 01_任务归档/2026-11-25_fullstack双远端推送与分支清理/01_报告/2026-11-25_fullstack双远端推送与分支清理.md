# fullstack-code 双远端推送与鸿蒙分支重组

- **日期**：2026-11-25（实际推送操作发生于 2026-11-05，本轮补归档）
- **标签**：#git #双远端 #强推体检 #harmonyos #git-plumbing #多会话索引
- **一句话总结**：在一个 GitHub+AtomGit 双远端仓库里，按目录拆提交、按体检结果决定是否强推，并用临时索引在不切分支的前提下给另一条分支造了删除提交，两端最终 SHA 完全对齐。

## 核心方案与经验

- **远端结构**：`origin` = GitHub（按 URL 配代理 `http.https://github.com.proxy=http://127.0.0.1:7897`，只对 github.com 生效），`atomgit` = GitCode。本地 `main` 的 upstream 只配在 `atomgit`，所以裸 `git push` 只会推一边——必须显式 `git push origin main` + `git push atomgit main`。推完用 `git ls-remote <remote> refs/heads/<b>` 取**实际远端 SHA** 比对本地，tracking ref 只是缓存，不能当证据。
- **推前体检（用户定的规矩）**：用户说「以本地为最终版本、可以强推」时不要反复追问，但要先只读体检：`git fetch <r> --prune` → `git rev-list --left-right --count <r>/main...main`（左=远端独有，右=本地独有）→ `git diff --stat <r>/main main` → `git ls-remote --heads <r>` 看分支集合。**两端都只落后本地**才直接推；出现远端独有提交、树内容差异、分支多缺，就停下把差异列给用户。
- **分叉的处理**：GitHub 端出现过 1 个本地没有的提交（删 `package-lock.json`），按仓库既有做法 `git merge origin/main -m "merge: sync GitHub main"` 再推，不做历史改写。合并后用 `git diff --stat <合并前> <合并后>` 确认文件树一致（内容本来就在本地被等效删掉）。
- **按目录分批提交**：`git add -A -- <目录>` 显式路径（不用 `git add .`），提交前 `git diff --cached --name-status` 复核，再 `git status --porcelain -uall | grep -v '^...<目录>/'` 确认没有范围外改动混进来。一次提交只做一件事（Node 练习换题 / uni-app 目录重组 / 鸿蒙工程重组 / 工程改名）。
- **不切分支给另一条分支造提交**（不碰用户工作树和 IDE 状态，适合 DevEco/HBuilderX 正在开着的工程）：
  ```bash
  TMPIDX="/tmp/idx.$$"; export GIT_INDEX_FILE="$TMPIDX"
  git read-tree <branch>
  git rm -r --cached --quiet <path1> <path2>
  TREE=$(git write-tree)
  COMMIT=$(git commit-tree "$TREE" -p <branch> -m "说明")
  unset GIT_INDEX_FILE; rm -f "$TMPIDX"
  git diff --name-status <branch> "$COMMIT"   # 验越界/只删目标
  git update-ref refs/heads/<branch> "$COMMIT"
  ```
  本次用它删掉 `cross-platform-app` 分支上的两个旧鸿蒙工程：133 个文件纯删除，Harmony 之外零改动，两端快进推送。
- **改名配对怎么读**：`git diff --cached -M --name-status` 结果用 `awk -F'\t' '$1 ~ /^R/ {split($2,a,"/");split($3,b,"/");print a[2]" -> "b[2]}'` 统计成「旧目录→新目录」矩阵，能看清整体搬迁规模。注意样板文件（hvigor 配置、默认图标、测试模板）逐字节相同，会被跨项目误配成 R100 —— rename 只是显示层启发式，**树内容不受影响**，判「是否整体搬迁」要结合文件数与源码引用一起看。
- **HarmonyOS 工程改名成本判断**：`build-profile.json5` 里 `signingConfigs` 为空数组时，改 `bundleName` 只动 `AppScope/app.json5` + `AppScope/resources/base/element/string.json` 两处，DevEco 下次构建重新生成自动签名；装机时按新 bundleName 当**新应用**，设备上旧包不会被覆盖。bundleName 合法字符可用 `[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+` 校验。
- **DevEco 产物边界**：`.hvigor/`、`.idea/`、`.preview/`、`oh_modules/` 由各工程自带的 `.gitignore` 挡住；磁盘上 205+385 个文件，实际入库只有 17 个源文件/文档。提交前专门 grep 一遍暂存集里有没有 `protoBin`、`.abc`、`oh_modules/` 等产物路径。
- **判断"删除是否真移动"**：别只看 `D`/`??` 数量。比内容指纹（`git hash-object`）和文件数，能确认旧工程是整体搬进新目录还是被拆散——本次 `yingye`（音乐，含 10 张 `music_cover_*.png`）是真删除，`MyApplication` 的商城页并入 `ShoppingMallApp-ai`，另建的 `ShoppingMallApp` 是 Hello World 空模板。

## 踩坑记录

- **问题**：`git add` 之后用 `git status --porcelain -uall | wc -l` 判断工作树是否干净，结果非 0，被误读成「还有东西没暂存」。
- **原因**：porcelain 第一列是**索引状态**，已暂存的条目同样会列出来。
- **解法**：判断「工作树相对索引」的差异用 `git diff --name-only | wc -l`；`git status` 只用来读两列语义（`XY`）。

- **问题**：索引里有 3 条 `AD`（已暂存新增、磁盘上已删），此时直接 `git commit` 会把磁盘上根本不存在的文件写进仓库。
- **原因**：上一轮会话残留的暂存 + 多会话共享同一个 `.git/index`。
- **解法**：提交前先 `git status --porcelain | grep '^AD'` 专门查这类条目；本次 3 个 blob 全是 `e69de29`（0 字节空壳，真内容已在另一个工程的同名文件里），`git restore --staged <path>` 安全取消暂存，什么都不丢。

- **问题**：一条长循环里带中文与 `-E 'AVPlayer|音乐'` 的 bash 命令报 `unexpected EOF while looking for matching`。
- **原因**：命令在引号/模式处被截断，半截字符串未闭合（超长单行命令的可靠性差）。
- **解法**：拆小、一次只跑一段；`git grep` 的中文/正则模式尽量放进脚本或用 Grep 工具，不塞进超长单行。

- **问题**：同一时刻 `git ls-remote` 显示两端一致，而 `rev-list --left-right --count` 显示一端 9/1 分叉。
- **原因**：本地 tracking ref（`origin/main`）是上次 fetch 的缓存快照，线上已变。
- **解法**：下结论前先 `git fetch <r> --prune`；两者都以 fetch 之后的数据为准，最后再用 `ls-remote` 回读实际 SHA 作为推送成功证据。

- **问题**：rename 检测把音乐工程的样板文件显示成「rename 到新商城工程」，看起来像音乐工程被改名留存。
- **原因**：跨项目逐字节相同的模板文件触发 R100 配对。
- **解法**：用目录配对矩阵 + 内容指纹 + 文件数综合判断；git 不存储 rename，显示层配对不影响提交内容，不必为好看去改写历史。

## 可复用内容

```bash
# 1) 双远端推前体检（只读）
git fetch origin --prune && git fetch atomgit --prune
for r in origin atomgit; do
  echo -n "$r main: "; git rev-list --left-right --count $r/main...main
done
for r in origin atomgit; do git ls-remote --heads $r; done

# 2) 按目录分批提交 + 范围复核
git add -A -- 跨平台应用开发/wofule
git -c core.quotePath=false diff --cached --name-status
git -c core.quotePath=false status --porcelain -uall | grep -v '^...跨平台应用开发/wofule/'

# 3) 推两端并回读实际 SHA
git push origin main && git push atomgit main
git ls-remote origin refs/heads/main; git ls-remote atomgit refs/heads/main

# 4) 异常索引条目排查（AD = 暂存新增但磁盘已删）
git status --porcelain | grep '^AD'
git restore --staged <path>

# 5) 不切分支在别的分支上造删除提交
TMPIDX="/tmp/idx.$$"; export GIT_INDEX_FILE="$TMPIDX"
git read-tree cross-platform-app
git rm -r --cached --quiet Harmony/MyApplication Harmony/yingye
TREE=$(git write-tree)
COMMIT=$(git commit-tree "$TREE" -p cross-platform-app -m "refactor: 移除旧工程")
unset GIT_INDEX_FILE; rm -f "$TMPIDX"
git diff --name-status cross-platform-app "$COMMIT"   # 应全部为 D 且在目标路径下
git update-ref refs/heads/cross-platform-app "$COMMIT"

# 6) 非 ASCII 路径不被八进制转义骗
git -c core.quotePath=false diff --cached -M --name-status
```

```json5
// HarmonyOS 改名只动这两处（signingConfigs 为空数组时）
// AppScope/app.json5
{ "app": { "bundleName": "com.example.shoppingmallappai", "label": "$string:app_name" } }
// AppScope/resources/base/element/string.json
{ "string": [ { "name": "app_name", "value": "ShoppingMallApp-ai" } ] }
```

```text
本次会话落地结果（2026-11-05，均为快进推送，未改写已发布历史）：
main              059df7f → 5cfac24 → eb8bddf → b966ac0
cross-platform-app fb6d0d3 → 6662dea
Harmony/ 最终 = ShoppingMallApp（空模板）+ ShoppingMallApp-ai（商城 AI 版，原 com.example.mymall）
```
