# CodeWeave 双远端托管与凭据

- **日期**：2026-11-25
- **标签**：#Git #GitHub #AtomGit #CodeWeave #凭据 #历史重写
- **一句话总结**：把本地无 `.git` 的 CodeWeave 建成 GitHub + GitCode/AtomGit 双公开仓库，公开前用 filter-repo 擦掉提交里的真实邮箱；HTTPS 推代码只认 PAT，不认账号密码。

## 核心方案与经验

- 仓库落点 `G:\CodeWeave`（应用端 / 网页端 / 移动端 / 工作区），搬盘后**没有任何 `.git`**，E 盘旧历史彻底丢失，只能从工作树重建。
- 根 `.gitignore` 必排项：`node_modules/`、`build/`、`dist/`、`artifacts/`、`**/data/runtime/`、`应用端/.runtime-check-profile/`、`.env*`、`*.local`。规则要点：**模式中间带斜杠会锚定到该 `.gitignore` 所在目录**，所以 `data/runtime/` 只匹配根下那一份，子项目里的要写 `**/data/runtime/`。
- 建库一条命令：`gh repo create CodeWeave --private --source=. --remote=origin --push`；转公开用 `gh api -X PATCH repos/<owner>/<repo> -f private=false`。
- **判「是否真公开」只认匿名 `git ls-remote`**。atomgit.com / gitcode.com 是 SPA，任意路径都回 200，HTTP 状态码不能当证据；GitHub 同理以 `ls-remote` 返回 HEAD 为准。
- 远端拓扑：`origin` = GitHub `chicatancau-create/CodeWeave`，`gitcode` = `gitcode.com/zhoumoyukuai/CodeWeave`。**atomgit.com 与 gitcode.com 是同一后端**（匿名 `ls-remote` 两边 HEAD 一致），所以两条 remote 已覆盖三个地址，没有再挂第三条。
- 公开前必做三查：文件名扫 `.env`/密钥 → 全历史 `git grep` token 形态 → `git log --all --format='%ae %ce'` 看作者邮箱。内容本身干净，出问题的永远是**提交元数据**。
- 历史重写后**树对象不变**可自证：重写前后 `git rev-parse main^{tree}` 相同（本次 `c796434`，595 文件），SHA 全变但内容逐字节一致。

## 踩坑记录

- **问题**：网页上用账号密码怎么都登不进、git 弹框反复要用户名密码。
  **原因**：那个弹框是 git 凭据框不是网站登录框；HTTPS 推代码早已只认**个人访问令牌（PAT）**，密码框填账号密码必然失败。
  **解法**：用户名填平台 handle，密码填 PAT（网页右上角头像 → 个人设置 → 访问令牌 → 新建）。本机凭据存在 Windows 凭据管理器，目标名是 `git:https://<host>`（带协议前缀；`cmdkey /list:git:<host>` 查不到属假阴性——此前实测，本轮未复验）；`cmdkey /list` 输出是 GBK，接 grep 要加 `-a`（本轮实测）。同一份 token 用 `git credential approve` 可直接给第二个域名复制一份，之后不再弹框。

- **问题**：`git filter-repo` 不是 git 子命令，且本机 `python3` 是坏存根（已知，本轮改用 `python` 绕开、未单独复验 python3）。
  **原因**：未安装；脚本 shebang 指向 python3。
  **解法**：下官方单文件脚本 + 同名 sh 包装器 exec 真正的 `python`，通过 PATH 注入即可当子命令用。**mailmap 路径必须传 Windows 风格**（`C:/...`），Windows 的 python 不认 git-bash 的 `/tmp/...`。

- **问题**：重写后 push 全部报 `schannel: failed to receive handshake`，但 curl 直连两个站都是 200。
  **原因**：全局配了 `http.https://github.com.proxy = http://127.0.0.1:7897`，而该端口**没在监听**（`netstat -ano | grep 127.0.0.1:7897` 为空）；系统代理开着 `127.0.0.1:7890`。
  **解法**：单次命令内显式覆盖为直连：`git -c http.proxy= -c http.https://github.com.proxy= push ...`。注意**同一时刻 ls-remote 能通、push 仍可能超时**（本次 GitHub 侧 `Could not connect to server after 21s`，GitCode 侧成功）——读成功不能证明写链路可用。

- **问题**：`git commit` 报 `Author identity unknown`。
  **原因**：全局 `user.name` / `user.email` 被清空（很可能是上次脱敏后有人 unset 的）。
  **解法**：`git config --local` 设成不暴露的邮箱再提交，别再用真实邮箱。

- **问题**：另一个 AI 后续提交把**真实 Gmail** 又写回提交元数据。
  **原因**：脱敏只处理了历史，没管新提交的身份来源。
  **解法**：未推送的提交可就地改：`git rebase --exec 'git commit --amend --no-edit --reset-author' <已公开的基点>`，一次性按当前身份重签整段。**已经推上去的那条改不掉**，只能再重写历史 + 强推。

## 可复用内容

### 1. 装 filter-repo（无 site-packages，不改全局）

```bash
mkdir -p "$TEMP/frtools/bin"
curl -sSL --proxy http://127.0.0.1:7897 \
  -o "$TEMP/frtools/git-filter-repo.py" \
  https://raw.githubusercontent.com/newren/git-filter-repo/main/git-filter-repo
```

包装器 `$TEMP/frtools/bin/git-filter-repo`（注意 exec 的是 python，不是 python3）：

```sh
#!/bin/sh
exec python "C:/Users/Admin/AppData/Local/Temp/frtools/git-filter-repo.py" "$@"
```

```bash
chmod +x "$TEMP/frtools/bin/git-filter-repo"
export PATH="/tmp/frtools/bin:$PATH"
git filter-repo --version          # 输出版本哈希即可用
git filter-repo --mailmap "C:/Users/Admin/AppData/Local/Temp/frtools/mailmap.txt" --force
```

### 2. mailmap（把 `<已脱敏>` 换成原邮箱；提交者与作者同时生效）

```
zhoumo <zhoumo@users.noreply.local> <QQ邮箱-已脱敏>
chicatancau-create <chicatancau-create@users.noreply.github.com> <Gmail-已脱敏>
```

### 3. 自证「只改元数据、没动内容」

```bash
git rev-parse <旧提交>^{tree}; git rev-parse <新提交>^{tree}   # 必须相同
```

### 4. 给第二个域名补同一份凭据

```bash
TOK=$(printf "protocol=https\nhost=gitcode.com\n\n" | GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never git credential fill | sed -n 's/^password=//p')
printf "protocol=https\nhost=atomgit.com\nusername=<handle>\npassword=%s\n\n" "$TOK" \
  | GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never git credential approve
```

### 5. GitCode/AtomGit 建公开库（API v5）

```bash
curl -s -X POST "https://api.gitcode.com/api/v5/user/repos" \
  -H "PRIVATE-TOKEN: <已脱敏>" -H "Content-Type: application/json" \
  -d '{"name":"CodeWeave","path":"CodeWeave","private":false,"auto_init":false,"description":"..."}'
```

返回 200 且带 `full_name` / `private:false` 即为建成；默认分支建库时定 `main`。

### 6. 其余常用命令

```bash
# 匿名验证是否公开（不带凭据）
GIT_TERMINAL_PROMPT=0 git -c credential.helper="" ls-remote <repo-url> HEAD

# 代理没起时单次绕开（不改全局）
GIT_TERMINAL_PROMPT=0 git -c http.proxy= -c http.https://github.com.proxy= push origin <branch>

# 给未推送提交换作者身份
git rebase --exec 'git commit --amend --no-edit --reset-author' <base-sha>

# 强推前先回读远端真实 SHA 作证据
git ls-remote --heads --tags <remote>
```

### 7. 本次收尾状态（2026-11-25 17:30 前后实测）

- 本地 `main` 与 `codex/project-layout-20261106` 均快进到 `9ff0008`；`main` 原有 69 个提交的落后被一次性快进补齐。
- **GitCode 已推成功**：`c83a326..9ff0008`（分支 + main），匿名 `ls-remote` 已见新 SHA。
- **GitHub 未推成功**：直连 push 超时，本轮终止。下次可用系统代理 7890 试：`git -c http.https://github.com.proxy=http://127.0.0.1:7890 push origin main codex/project-layout-20261106`（未验证）。
- **遗留风险**：已公开的提交 `c83a326` 仍带真实 Gmail，要清需再跑一次 filter-repo + 强推；未推送提交已就地重签干净。
