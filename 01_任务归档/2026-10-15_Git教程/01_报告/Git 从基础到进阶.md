# Git 从基础到进阶

面向 Windows + PowerShell/cmd。所有命令都可直接复制。
写作日期：2026-10-15。

---

## 第 0 章：先装四个位置进脑子

Git 的一切行为都能用这张图解释。看不懂任何报错时，回到这里。

```
        工作区              暂存区               本地仓库              远端仓库
      (你的文件)        (Index/Stage)         (.git 里的提交)      (GitHub/GitCode)
          │                  │                     │                   │
          │  git add      ──>│                     │                   │
          │                  │  git commit  ──────>│                   │
          │                  │                     │  git push  ──────>│
          │                  │                     │                   │
          │  <──────── git restore / checkout ─────│                   │
          │                  │                     │  <──── git clone ─│
          │  <───────────────┴──── git pull ───────┴───────────────────│
```

**四条铁律，背下来：**

1. **`git add` 不上传任何东西**，只是把改动放进待打包清单（暂存区）。
2. **`git commit` 不上传任何东西**，只是在**本地** `.git` 里存了一个快照。
3. **只有 `git push` 会让别人看到。** 前面三步全在你自己电脑上。
4. **`git pull` 拉的是「提交」，不是「文件」。** 它 = `git fetch` + 合并远端新提交。
   你本地删了个文件，那是**工作区的未提交改动**，`pull` 不管这个。

> 今天你踩的「删了文件 pull 不回来」就是第 4 条。正确命令是 `git restore t.txt`。

---

## 第 1 章：基础

### 1.1 一次性配置

```powershell
git config --global user.name  "你的名字"
git config --global user.email "you@example.com"
git config --global init.defaultBranch main
git config --global core.autocrlf true      # Windows: 提交时转 LF, 检出时转 CRLF
git config --global core.longpaths true     # Windows 路径超 260 字符会失败, 开这个
git config --global pull.rebase false       # 显式声明 pull 策略, 免得每次警告
```

配置有三个层级，**就近覆盖**：

| 层级         | 文件                       | 作用域  |
| ---------- | ------------------------ | ---- |
| `--system` | `Git 安装目录/etc/gitconfig` | 全机   |
| `--global` | `C:\Users\你\.gitconfig`  | 当前用户 |
| `--local`  | `仓库/.git/config`         | 单个仓库 |

查某条配置**到底来自哪个文件**（排障必备）：

```powershell
git config --list --show-origin
git config --get user.name
```

> **今天的一个坑**：`user.name` 是 `zhoumo`，而 GitCode 的用户名是 `zhoujinwei`。
> GCM 弹窗会**拿 `user.name` 当默认用户名**，于是认证失败。这两件事没有必然关系，别混。

别名（可选，很省手）：

```powershell
git config --global alias.st  status
git config --global alias.co  checkout
git config --global alias.ci  commit
git config --global alias.br  branch
git config --global alias.lg  "log --oneline --graph --decorate --all"
```

### 1.2 建库与取库

```powershell
git init                 # 把当前目录变成仓库(建 .git)
git init /d/demo         # 在指定路径建
git clone <url>          # 克隆到「当前目录」下的同名文件夹
git clone <url> myname   # 克隆并指定目录名
git clone -b dev <url>   # 只检出指定分支
git clone --depth 1 <url>  # 浅克隆, 只取最近一次提交, 大仓库省时间
```

> **今天的坑**：你在 `E:\node` 里先 `git init`，又 `git clone`，结果克隆出
> `E:\node\node` —— 一个**仓库套仓库**。外层那个空仓库把你的 `git add` 全吃掉，
> 报 `pathspec did not match any files`。
> **规则：一个目录只放一个仓库；克隆前先 `cd` 到父目录，别在仓库里克隆。**

### 1.3 日常三件套

```powershell
git status              # 现在什么状态(永远先敲这个)
git status -s           # 精简版
git add 文件.txt        # 暂存指定文件
git add .               # 暂存当前目录所有改动
git add -p              # 逐块(hunk)确认暂存, 高级但强烈推荐
git commit -m "说明"    # 提交
git commit              # 不带 -m 会打开编辑器
git commit -am "说明"   # 跳过 add, 直接提交「已跟踪文件」的改动(不含新文件)
```

**`git status -s` 输出怎么读：**

```
 M a.txt    右列 M = 工作区改了但没 add
M  b.txt    左列 M = 已 add, 没 commit
A  c.txt    新增并已暂存
D  d.txt    已暂存的删除
?? e.txt    未跟踪(git 完全不管它)
UU f.txt    合并冲突待解决
```

**`-m` 必须连写。** `git commit - m "x"` 会被拆成 `-` `m` `"x"` 三个参数，
git 把它们当文件名 → `error: pathspec ... did not match any file(s)`。这是今天的第 2 个坑。

### 1.4 看历史与看差异

```powershell
git log                              # 完整历史
git log --oneline                    # 一行一个
git log --oneline --graph --all      # 带分支图, 最常用
git log -5 --oneline                 # 最近 5 条
git log --since="2 weeks ago"
git log --author="张三"
git log -p -2                        # 最近两条的完整 diff
git log --stat                       # 每条改了哪些文件、几行
git log -- 文件.txt                  # 只看这个文件的历史
git log --follow -- 改名前.txt       # 穿越改名继续追
git log -S"函数名"                   # 搜「哪次提交增删了这段代码」(pickaxe, 神器)
git log --grep="关键词"              # 搜提交说明

git show HEAD                        # 看某次提交干了什么
git show 738117a                     # 同上, 用短哈希

git diff                             # 工作区 vs 暂存区 (还没 add 的)
git diff --cached                    # 暂存区 vs 最新提交 (add 了没 commit 的)
git diff HEAD                        # 工作区 vs 最新提交 (两者之和)
git diff main..dev                   # 两个分支之间
git diff --stat
```

**三个 diff 的区别是新手最大的困惑源**，对应上面那张图的三段箭头。

### 1.5 分支

```powershell
git branch                       # 列出本地分支, * 是当前所在
git branch -vv                   # 附带追踪关系和最新提交
git switch -c feature/login      # 新建并切过去(现代写法)
git checkout -b feature/login    # 同上(老写法, 仍然通用)
git switch main                  # 切分支
git switch -                     # 切回上一个分支
git branch feature/only-view     # 只建不切
git branch -d feature/login      # 删除(已合并才允许)
git branch -D feature/login      # 强删(未合并也删, 会丢)
git branch -m 旧名 新名          # 改名
git branch --contains 738117a    # 这个提交在哪些分支上
```

合并：

```powershell
git switch main
git merge feature/login          # 快进或三方合并
git merge --no-ff feature/login  # 强制留一个合并节点, 便于回溯
git merge --squash feature/login # 把分支压成一次改动, 不留历史
git merge --abort                # 冲突搞不定, 退回合并前
```

**解决冲突**：合并冲突后文件里会出现

```
<<<<<<< HEAD
你的版本
=======
对方的版本
>>>>>>> feature/login
```

流程：`git status` 找 `UU` 文件 → 手工编辑删掉标记留下对的 → `git add 该文件` → `git commit`。
偷懒版：`git restore --ours 文件`（留自己的）/ `--theirs 文件`（留对方的），或 `git mergetool`。

### 1.6 远端

```powershell
git remote -v                          # 看配了哪些远端
git remote add origin <url>            # 添加
git remote set-url origin <新url>      # 换地址(改名/换域名用这个)
git remote rename origin upstream

git push -u origin main                # 首次推送并绑定追踪关系, 以后只敲 git push
git push                               # 推当前分支
git push origin --delete 旧分支        # 删远端分支
git fetch                              # 只下载远端提交, 不动你的工作(安全)
git pull                               # = fetch + merge
git pull --rebase                      # = fetch + rebase, 历史更干净
git ls-remote --heads origin           # 远端有哪些分支和哈希(不下载任何东西)
git fetch --prune                      # 清掉本地已失效的远端引用
```

**`fetch` 和 `pull` 的区别**：`fetch` 只把远端提交下载到本地的 `origin/main`，
你自己的工作完全不受影响，可以先 `git log main..origin/main` 看看要进来什么；
`pull` 会立刻合并，可能直接给你制造冲突。**不确定就先 `fetch`。**

> 今天你说「从远端拉文件下来」——`git pull` 的语义里没有「补齐文件」这一项。
> 想从远端拿某个文件，用 `git restore --source=origin/main 文件名`，
> 或者干脆 `git clone` 一份新的。

### 1.7 忽略文件

`.gitignore` 放在仓库根目录：

```gitignore
node_modules/
*.log
dist/
.env
.DS_Store
__pycache__/
```

常用语法：`/build` 只匹配根目录、`build/` 匹配任意层级、`!keep.log` 反向豁免、`docs/*.md` 单层通配、`docs/**/*` 跨层。

**关键陷阱**：`.gitignore` **只对未跟踪文件生效**。已经提交过的文件再加进 ignore 是不起作用的，要先取消跟踪：

```powershell
git rm --cached 文件路径      # 从 git 里移除, 但保留本地文件
git rm -r --cached node_modules
```

想删掉**未跟踪**的文件（`.gitignore` 里那些垃圾）：

```powershell
git clean -n -d              # 先看会删什么(演练, 不真删) —— 永远先跑这个
git clean -f -d              # 真删
git clean -x -f -d           # 连 .gitignore 匹配的也删
```

### 1.8 撤销（基础版，先记这四条）

| 你想干什么 | 命令 |
| --- | --- |
| 文件改了还没 `add`，想还原 | `git restore 文件` |
| 已经 `add` 了，想撤回暂存 | `git restore --staged 文件` |
| 已 add，想**彻底**撤销（暂存+工作区都回 HEAD） | `git restore --source=HEAD --staged --worktree 文件` |
| 刚 commit 完发现漏了东西 | `git commit --amend -m "新说明"` |
| commit 错了想退回、改动留在工作区 | `git reset --soft HEAD~1` |

> `git restore 文件` 取的是**索引**里的内容，不是 HEAD。所以「先 `restore` 再 `--staged`」
> 是撤不干净的，顺序必须是**先 `--staged` 再 `restore`**，或者直接用上面那条一步到位的。

`--amend` 会**改写**最后一次提交。**一旦这个提交已经 push 出去、别人可能拉过了，就别 amend**，
改用新提交补救。

---

## 第 2 章：进阶

### 2.1 reset 的三档（区别在动哪一层）

```powershell
git reset --soft  HEAD~1   # 只退提交, 改动留在暂存区(等于撤销 commit 这一步)
git reset --mixed HEAD~1   # 退提交 + 取消暂存, 改动留在工作区(默认档)
git reset --hard  HEAD~1   # 退提交 + 丢暂存 + 丢工作区改动  ← 危险, 未保存改动直接没了
```

配合 reflog，`--hard` 也不是不能救（见 2.4）。

跨分支移动指针：`git reset --hard origin/main`（把当前分支变成和远端一模一样）。

### 2.2 已推送的历史怎么撤

**不要 `git push --force`。** 用 revert 生成一个「反做提交」：

```powershell
git revert 738117a            # 生成新提交, 内容正好抵消那次改动
git revert -n 738117a         # -n 不自动提交, 可以攒多个再一起提交
git revert 738117a^..abc123   # 反做一段区间
```

非要改写已推送历史时（比如自己的特性分支），**用 `--force-with-lease` 而不是 `--force`**：

```powershell
git push --force-with-lease
```

它会在推之前检查远端有没有别人新推的东西，有就拒绝，避免你覆盖掉同事的提交。

### 2.3 rebase：把历史捋直

```powershell
git switch feature
git rebase main               # 把 feature 的重放到 main 最新提交之后
git rebase -i HEAD~3          # 交互式: 合并/改说明/重排最近 3 条提交
git rebase --continue         # 解决冲突后继续
git rebase --abort            # 放弃, 回到 rebase 前
git rebase --skip             # 跳过当前这个提交
```

`rebase -i` 每行前面的动作：

- `pick` 保留
- `r` / `reword` 只改提交说明
- `s` / `squash` 和上一条合并（保留两条说明）
- `f` / `fixup` 和上一条合并（丢掉这条说明）
- `d` / `drop` 删除
- `e` / `edit` 停下来让你改

**原则：只 rebase 自己还没推出去的本地分支。公共分支上 rebase = 给所有人制造麻烦。**

`git merge` 保留真实历史但图会乱；`git rebase` 历史线性好看但改写了提交号。团队一般约定：
特性分支内部 rebase，合进主干用 `merge --no-ff`。

### 2.4 reflog：git 的后悔药

`git reflog` 记录**你本地 HEAD 走过的每一步**，包括被 reset/branch -D/rebase 弄「丢」的提交。
这些提交对象默认 30~90 天内还在 `.git` 里。

```powershell
git reflog                       # 看历史指针位置
# HEAD@{0} reset: moving to HEAD~1
# HEAD@{1} commit: 那个你以为没了的提交
# HEAD@{2} ...

git reset --hard "HEAD@{1}"      # 回到那个状态(引号别省, PowerShell 会把 {} 吃掉)
git show "HEAD@{2}"              # 先看清楚是不是它, 再动手
git branch rescue "HEAD@{3}"     # 更稳: 给救回来的提交建个分支
```

**误删分支 / 误 hard reset / rebase 搞砸，第一反应都是 `git reflog`，不是重装。**

其他抢救手段：

```powershell
git fsck --lost-found            # 列出悬空(dangling)提交和对象
git show <悬空哈希>
git stash list                   # 有时东西在 stash 里
```

### 2.5 stash：临时收摊

改到一半要切分支去修个急活：

```powershell
git stash push -u -m "改登录到一半"   # -u 连未跟踪文件一起收
git stash                            # 简写(不含未跟踪文件)
git stash list
git stash show -p stash@{0}          # 看内容
git stash pop                        # 取出并删除这条
git stash apply stash@{1}            # 取出但保留(可以多次 apply)
git stash drop stash@{0}
git stash clear                      # 全清, 不可逆
```

### 2.6 cherry-pick：只摘一个提交

```powershell
git switch main
git cherry-pick 738117a         # 把某个提交单独复制过来
git cherry-pick -x 738117a      # 在提交说明里注明来源(便于追溯)
git cherry-pick A..B            # 一段区间(不含 A)
git cherry-pick A^..B           # 含 A
git cherry-pick --abort
```

### 2.7 tag：版本标记

```powershell
git tag v1.0.0                          # 轻量标签
git tag -a v1.0.0 -m "首个正式版"       # 附注标签(推荐, 含作者/日期/说明)
git tag -a v0.9.0 30c181f -m "补打"     # 给历史提交补打
git tag -l "v1.*"
git show v1.0.0
git push origin v1.0.0                  # tag 不会随 push 自动上去, 要单独推
git push origin --tags
git push origin --delete v1.0.0         # 删远端
git tag -d v1.0.0                       # 删本地
git describe --tags                     # 用最近的 tag 描述当前提交
```

### 2.8 worktree：一个仓库多个工作目录

不用 clone 两份，就能同时开着 main 修 bug、feature 继续写：

```powershell
git worktree add ../hotfix -b hotfix main   # 在 E:\hotfix 开出 main 的另一个工作区
git worktree list
git worktree remove ../hotfix
git worktree prune                            # 手动删了目录后清理登记
```

好处：共享同一个 `.git` 对象库，省磁盘省时间。

### 2.9 找 bug：bisect 二分定位

「上次是好的，现在坏了」——让 git 自动二分找元凶：

```powershell
git bisect start
git bisect bad                  # 当前提交是坏的
git bisect good v1.0.0          # 这个版本是好的
# git 会逐个检出中间点, 你测一次就报一次:
git bisect good
git bisect bad
# ... 直到它打印出第一个坏提交的哈希
git bisect reset                # 回到原来的分支
```

可以自动化：`git bisect start v2 v1 -- <脚本>`，或 `git bisect run npm test`。

### 2.10 追责与查看

```powershell
git blame -L 10,25 src/app.js    # 每行是谁哪次提交写的, 可限定行区间
git shortlog -sne                # 提交数排行(按作者)
git grep -n "关键词"              # 在工作区里搜代码(比全仓搜索快)
git grep "关键词" $(git rev-list --all)   # 在全部历史里搜(慢, 威力大)
git ls-files                     # 哪些文件被 git 跟踪
git ls-files --others --exclude-standard   # 未跟踪且未被忽略的文件
git cat-file -p <哈希>           # 直接看对象内容(理解原理用)
```

### 2.11 hooks：提交/推送前后自动做事

脚本放在 `仓库/.git/hooks/`，去掉 `.sample` 后缀即可生效（`pre-commit.sample` → `pre-commit`）。

常用钩子：`pre-commit`（提交前跑 lint，非 0 就阻止提交）、`commit-msg`（校验提交说明格式）、
`pre-push`（跑测试）、`post-merge`（自动 `npm install`）。

全项目共享钩子的正规做法是换目录：

```powershell
git config core.hooksPath .githooks
```

或者用 husky / pre-commit 这类工具管理。

### 2.12 submodule 与 monorepo

```powershell
git submodule add <url> libs/foo
git submodule update --init --recursive   # 克隆带子模块的仓库后必敲, 否则目录是空的
git submodule update --remote             # 拉子模块的最新
```

子模块是「仓库里的仓库」，指针存的是提交哈希而不是分支，心智负担大。
能用包管理（npm/Maven/pip）就别用 submodule。多仓库协同可考虑 monorepo + `sparse-checkout`：

```powershell
git sparse-checkout init --cone
git sparse-checkout set apps/web packages/ui
```

### 2.13 大文件与仓库瘦身

Git 不适合存大二进制，历史里存过一次就永久占空间。

```powershell
git lfs install                    # 需先装 Git LFS
git lfs track "*.psd"
git add .gitattributes
```

查谁占的地方大：`git count-objects -vH`，或 `git rev-list --objects --all | 排序`。

**改写历史删大文件**用 `git filter-repo`（`pip install git-filter-repo`）：

```powershell
git filter-repo --path secrets/ --invert-paths    # 从全部历史里删掉某目录
```

注意：这会改所有提交哈希，所有人必须重新克隆。老文档里的 `filter-branch` 已被官方弃用，别用。

### 2.14 认证：HTTPS 凭据 与 SSH

两条路，选一条即可。

**HTTPS + 访问令牌（PAT）**

```powershell
# 非内置托管站要显式声明, 否则凭据管理器会去猜 OAuth 流程
git config --global credential.https://gitcode.com.provider generic
```

Windows 上凭据存在「Windows 凭据管理器」，目标名是 **`git:https://域名`**（带 `https://`）。

```powershell
cmdkey /list                          # 全量列出再找 git:
cmdkey /delete:git:https://gitcode.com   # 删掉坏凭据重来
```

三个必踩的坑（今天全踩了）：

1. **用户名要填平台 handle（`@` 后面那个），不是 `user.name`。** 凭据弹窗会默认拿 `user.name` 填，
   错了就报 `Access denied`，而且远端回的是「密码认证已停用，请用令牌」这种误导性文案。
2. **认证失败一次，git 会把那条凭据删掉。** 所以列表里查不到 ≠ 你没存过。
3. **粘令牌时确认剪贴板里是令牌本身**，别把整条命令粘进密码框。
   正常令牌是 16~64 位字母数字加 `-` `_`，**不含空格、反斜杠、引号**。

**SSH 公钥**

```powershell
ssh-keygen -t ed25519 -C "you@example.com"      # 一路回车,  passphrase 自己权衡
Get-Content $HOME\.ssh\id_ed25519.pub | Set-Clipboard   # 复制公钥
# 粘到平台的「SSH 公钥」设置页
ssh -T git@gitcode.com                           # 测连通
git remote set-url origin git@gitcode.com:zhoujinwei/nodejs.git   # 换成 SSH 地址
```

SSH 一次配好不用再管令牌；HTTPS 的好处是走 443 端口，公司网络/代理更不容易挡。

### 2.15 原理：对象模型（看懂这个，git 就没有黑箱）

`.git/objects` 里只有四种对象，全部用 SHA 寻址：

| 类型 | 存什么 |
| --- | --- |
| `blob` | 一个文件的内容（不含文件名） |
| `tree` | 一个目录：文件名 → blob/tree 的哈希 |
| `commit` | 一个顶层 tree + 父提交哈希 + 作者 + 说明 |
| `tag` | 附注标签：指向某对象的指针 + 标签信息 |

所以：

- **提交是「快照」不是「差异」**。`diff` 是算出来的，不是存下来的。
- **分支就是一个存了 40 位哈希的文本文件**：`cat .git/refs/heads/main` 能看到。
  「切分支」就是改这个指针 + 重写工作区。
- **`HEAD` 是指向「当前分支」的指针**，`HEAD~1` 是父提交，`HEAD^2` 是合并的第二父。
- **`main`、`origin/main` 是两个独立的东西**：前者是你的本地分支，后者是「远端上次被我看到的样子」。
  这就是为什么 `git log main..origin/main` 能告诉你「远端比你新几个提交」。

亲手看一眼（在任意仓库里）：

```powershell
cat .git/HEAD                 # 通常是 ref: refs/heads/main
cat .git/refs/heads/main      # 一个提交哈希
git cat-file -t HEAD          # commit
git cat-file -p HEAD          # 它的树、父、作者
git cat-file -p HEAD^{tree}   # 顶层 tree 的内容
```

---

## 第 3 章：事故恢复手册

| 症状 | 先跑 | 解法 |
| --- | --- | --- |
| 误 `reset --hard` / 提交「没了」 | `git reflog` | `git branch rescue "HEAD@{n}"` |
| 误删分支 | `git reflog` | 找到该分支最后一次提交，`git branch 名 <哈希>` |
| commit 说明写错 | `git log -1` | 未推送：`git commit --amend -m "对的"` |
| 提交到了错误分支 | `git log --oneline -3` | 记哈希 → 切正确分支 `git cherry-pick <哈希>` → 回原分支 `git reset --hard HEAD~1` |
| 漏了一个文件没提交 | `git status` | `git add 漏的文件 && git commit --amend --no-edit` |
| rebase 中途卡住 | `git status` | 解冲突 → `git add` → `git rebase --continue`；或 `git rebase --abort` 全盘撤销 |
| push 被拒 (non-fast-forward) | `git fetch` + `git log HEAD..origin/main` | 先 `git pull --rebase` 再 push；**别直接 `--force`** |
| 把大文件/密钥提交进去了 | `git count-objects -vH` | 未推送：`filter-repo`；**已推送：立刻吊销密钥，光删文件没用** |
| `.gitignore` 加了没用 | `git ls-files 文件名` | 有输出=已被跟踪，`git rm --cached 文件` 再提交 |
| 克隆下来目录是空的 | `git submodule status` | 子模块没初始化，`git submodule update --init --recursive` |
| Windows 报路径太长 | — | `git config --global core.longpaths true` |
| 换行符天天变 `M` 一堆文件 | `git config core.autocrlf` | 统一策略 + 加 `.gitattributes`（`* text=auto`） |

---

## 第 4 章：练手沙盒（已实测跑通）

`03_工具脚本` 下的 **`练手沙盒.ps1`** 是验证过的：它在 `%TEMP%\git-dojo` 建一个隔离仓库，
依次演示「三个区的差异 → 制造并解决合并冲突 → `reset --hard` 后用 reflog 救回 → stash /
cherry-pick / tag」，最后打印分支图。全程不碰你的真实仓库。

```powershell
cd G:\AIrenwu\01_任务归档\2026-10-15_Git教程
powershell -NoProfile -ExecutionPolicy Bypass -File .\03_工具脚本\练手沙盒.ps1
```

练完清理：`Remove-Item "$env:TEMP\git-dojo" -Recurse -Force`

**这个脚本里有三个「不写就会错」的细节，本身就是知识点：**

1. **`git init -q -b main`** —— 不带 `-b main` 时，git 默认建的是 `master`，
   后面所有 `git switch main` 都会 `fatal: invalid reference: main`。
   要么每次显式 `-b main`，要么一次性 `git config --global init.defaultBranch main`。
2. **别用 PowerShell 的 `>` 写文件** —— Windows PowerShell 5.1 的 `>` 输出的是 **UTF-16LE**，
   git 会把它当**二进制文件**，`git diff --stat` 变成 `Bin 12 -> 22 bytes`、`0 insertions`，
   差异演示直接废掉。脚本里用的是 .NET 写入 UTF-8 无 BOM：
   ```powershell
   $U = New-Object Text.UTF8Encoding($false)
   [IO.File]::WriteAllText((Join-Path (Get-Location) a.txt), "内容`n", $U)
   ```
3. **reflog 的编号要数对** —— `reset --hard HEAD~1` 之后，reflog 是
   `HEAD@{0}` = 那次 reset、`HEAD@{1}` = **被丢掉的那个提交**、`HEAD@{2}` = reset 前的正常位置。
   救错一个，救回来的是「当前状态」，看起来成功其实什么都没救。
   所以：**先 `git reflog` 看清楚每一行是什么，再用 `git branch rescue "HEAD@{n}"` 试探**，
   确认 `git log --oneline -1 rescue` 是你要的那个提交，才动 `reset --hard`。

手动敲一遍的最小版本（等价于脚本第 1 节）：

```powershell
mkdir $env:TEMP\g -Force | Out-Null; cd $env:TEMP\g; git init -q -b main
git config user.name t; git config user.email t@x.com; git config core.autocrlf false
'a' | Out-File -Encoding ascii a.txt
git add a.txt; git commit -qm init
'b' | Out-File -Encoding ascii -Append a.txt
git status -s          #  M a.txt   ← 工作区改了, 没 add
git diff --stat        # 工作区 vs 暂存区
git add a.txt
git status -s          # M  a.txt   ← 注意 M 跑到左列了 = 已暂存
git diff --cached --stat   # 暂存区 vs 最新提交
git restore --staged a.txt # 索引退回 HEAD, 工作区仍是新内容 → " M a.txt"
git restore a.txt          # 工作区从索引取回 → 干净
git status -s
```

**顺序有坑，别反着来**：`git restore 文件` 是从**索引**取内容，不是从 HEAD。
所以「已 add 之后想彻底撤销」必须**先 `--staged` 再还原工作区**；反过来做会卡在半路
（实测：先 `restore a.txt` 再 `restore --staged a.txt`，结果是 ` M a.txt` 而不是干净）。
嫌麻烦就一步到位：

```powershell
git restore --source=HEAD --staged --worktree a.txt   # 索引 + 工作区一起退回 HEAD
```

**盯住 `git status -s` 里那个 `M` 在左列还是右列** —— 这一个细节就把三个区讲完了。

---

## 第 5 章：今天这五个坑对照表

把你今天实际遇到的事，对回上面的原理：

| 现象 | 你以为 | 实际 | 正解 |
| --- | --- | --- | --- |
| `git add` 后远端没有 | add 会上传 | add 只进暂存区 | `add` → `commit` → `push` 三步缺一不可 |
| `git commit - m "x"` 报 pathspec | 命令写错了 | `-m` 被空格拆开 | `-m` 必须连写 |
| `git pull` 说 Already up to date，文件还是没了 | pull 会补齐文件 | pull 只合并**提交** | `git restore 文件` |
| 在 `E:\node` 里克隆出 `E:\node\node`，add 找不到文件 | 目录不对 | 仓库套了仓库，外层空仓库抢走了命令 | 一个目录一个仓库；先 `cd` 到父目录 |
| push 报「密码认证已停用」 | 令牌过期 | 用户名被填成 `user.name` 而非平台 handle | 存凭据时用户名填 `@` 后面那个 handle |

---

## 第 6 章：学习顺序建议

1. **第 0 章 + 第 1 章 + 第 4 章沙盒**，练到不用查表能说出 `git diff` / `--cached` / `HEAD` 各自比的是哪两个区。
2. **第 2.1、2.4、2.5**（reset 三档、reflog、stash）—— 这三个决定你敢不敢动手。
3. **第 2.2、2.3**（revert、rebase）—— 开始碰多人协作。
4. **第 3 章**当字典放着，出事再查。
5. **第 2.15 对象模型** 最后读；读完前面所有命令都会变成显然的。

每天至少用一次这三条：`git status -s`、`git log --oneline --graph --all`、`git diff`。
**先看清状态再敲命令**，能避开九成的事故。
