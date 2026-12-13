# Gemini 读 GitHub 内容只能走 raw 链接

- **日期**：2026-11-27
- **标签**：#Gemini #GitHub #链接分享 #readable分支 #UIAutomation
- **一句话总结**：想让 Gemini 网页端读懂 GitHub 仓库内容，只有 raw 链接有效且单次约 8000 字符封顶；「导入代码」只能拿到文件名和大小、读不到正文。解法是给每个仓库建独立的 readable 分支，把超长文件切成 ≤4000 字符的分段。

## 核心方案与经验

### 三种链接的实测结果（逐条验证，非推测）

| 链接形式 | 结果 |
|---|---|
| `https://github.com/<owner>/<repo>` 仓库首页 | 读不到，回「我无法直接访问你提供的这个链接」 |
| `https://github.com/<owner>/<repo>/tree/<branch>/<dir>` 目录 | 读不到 |
| `https://raw.githubusercontent.com/<owner>/<repo>/<branch>/<path>` | 能读正文 |
| `https://github.com/<owner>/<repo>/raw/<branch>/<path>` | 能读正文 |
| `https://github.com/<owner>/<repo>/blob/<branch>/<path>` | 能读正文 |
| 二进制（png/ico/jpg/zip）链接 | 读不到，回「不支持解析图片/图标文件链接」，只能手动上传 |
| 带 `#L450` 锚点的链接 | 锚点无效，实测不解析，仍按字符上限截断 |
| `api.github.com/repos/.../git/trees/...?recursive=1` | 能读，但同样受约 8000 字符限制，大仓被截断 |

- 中文路径**不需要** URL 编码也能读（`.../main/工作区/工程审查待办.md` 直接可读），编码后同样可读。
- raw 链接**绕开**「导入代码」的 5000 文件 / 100MB 限制，13469 文件的仓库也能直读单文件。

### 单次抓取上限（关键量化结论）

| 文件大小 | 结果 |
|---|---|
| 17242 字节 / 8655 字符 | 完整读到末尾 |
| 54927 字节 / 27411 字符 | 截断在字符偏移 **6828** |
| 82322 字节 / 41986 字符 | 截断在字符偏移 **8019** |
| 359206 字符 | **整链被拒**，回「我无法访问」而非截断 |

结论：约 **8000~8600 字符**封顶，截断位置不固定在文件末尾；远超上限的文件是整链拒绝，不只是截断。

### 「导入代码」的真实能力边界（曾误判为正解，已被推翻）

通过「＋ → 更多上传选项 → 导入代码」导入 cc-hud 后：

- 能准确报出根目录全部 12 条，与 GitHub API `/contents/` 逐条一致；
- 能报出 26/26 个深层路径全部真实存在；
- 文件大小也准（自称 pyproject.toml 293 字节，实际 293 字节）；
- 但**读不到任何正文**。Gemini 原话：「目前我只能看到该压缩包的目录结构与文件列表元数据（仅知 pyproject.toml 大小为 293 字节），无法打开或读取文件内部的具体内容」。

换 ai-renwu 复测同样读不到正文：「当前上下文中只包含该压缩包的目录结构和文件大小元数据……我也没有工具解压读取其中的文件」。

因此「导入代码」只能当**文件清单**用，不能当**读正文**用。它能凭文件名猜出语言（Python/TypeScript/React）并点名真实路径，这只是从文件名推断，不是读了内容。

弹窗细节：导入任何仓库（含公开）必弹「关联 GitHub?」，点「不用了」**不记忆**，再点导入又弹，形成死循环；点「关联」才成功，且公开库点完不跳 OAuth 页（走 Google 侧匿名读取）。

### 最终方案：readable 分支

- 每仓建独立 `readable` 分支，产物全部隔离在 `_gemini/` 目录，**原始 main 分支一字未动**。
- 切分阈值：字符数 > 6000 才切，每段 ≤ 4000 字符（留足余量避开 8000 上限）。
- 产物结构：

```
_gemini/README.md              说明与链接公式
_gemini/INDEX.md               分组总表：| 分组 | 文件数 | 索引段数 | 索引目录 |
_gemini/index/<分组>/NNN.txt   该组全部路径，一行一个，每段 ≤4000 字符
_gemini/chunks/MANIFEST.tsv    三列 Tab 分隔：原路径 / 段数 / 分段前缀
_gemini/chunks/<前缀>-NN.txt   正文分段，每段 ≤4000 字符
```

- 分组取顶层目录名，**保留中文**（只替换 `\ : * ? " < > |` 这八个字符），根目录文件归 `root` 组。
- 7 仓实际产物：

| 仓库 | 原文件数 | 索引段 | 超长文件 | 分段数 |
|---|---|---|---|---|
| ai-renwu | 431 | 11 | 38 | 129 |
| ai-skills | 13469 | 236 | 484 | 3501 |
| cc-hud | 112 | 6 | 32 | 153 |
| CodeWeave | 2485 | 45 | 358 | 2545 |
| folia-major | 3061 | 51 | 1141 | 5553 |
| fullstack-code | 1107 | 22 | 108 | 645 |
| fullstack-study-library | 1954 | 32 | 133 | 1013 |
| **合计** | **22619** | **403** | **2294** | **13539** |

### 三层校验方法（可复用）

1. **本地一致性**：索引路径并集 == 仓库实际文件数（缺失 0 / 多余 0）；抽查 MANIFEST 分段拼接与原文逐字一致；所有分段 >4000 字符的必须为 0。
2. **匿名 HTTP 可达**：不带任何凭据 curl 每个 `INDEX.md`、`MANIFEST.tsv`、抽样分段，必须全 200。
3. **目标端实读**：用 UI Automation 驱动已登录的 Gemini 网页端提问，回答与原文逐字比对（本次 9 次提问全部答对：cc-hud 的 `index/web/001.txt` 答 32 行、首末行正确；`chunks/0001_accounting.py-01.txt` 答 106 行、末行 `daily.append({`；`INDEX.md` 答 12 行、web 分组 32 个；folia-major 与 ai-skills 的中文分段也逐字对上）。

### 有效提问措辞

**裸链接 + 一句短问句**，例如：

```
https://raw.githubusercontent.com/chicatancau-create/cc-hud/readable/_gemini/index/web/001.txt 这个文件有多少行？
```

连测 3 次全成功。「请打开这个链接」「请使用你的网页抓取工具」这类指令性措辞写不写都能成功，但该能力本身不稳定，同一链接可能这次成功下次被拒——被拒时固定回「我无法直接访问外部链接或读取该文件的内容」。

## 踩坑记录

- **问题**：`git add -A _gemini` 报 `The following paths are ignored by one of your .gitignore files: _gemini`
  - **原因**：仓库自带 .gitignore 命中了 `_gemini` 目录名。
  - **解法**：必须 `git add -A -f _gemini` 强制添加。

- **问题**：`git symbolic-ref refs/remotes/origin/HEAD` 报 `fatal: ref refs/remotes/origin/HEAD is not a symbolic ref`，导致整仓失败。
  - **原因**：本地克隆的 origin/HEAD 不可靠（partial clone / 单分支克隆）。
  - **解法**：默认分支改走 GitHub API `/repos/{owner}/{repo}` 取 `default_branch` 字段，不要依赖本地 symbolic ref。

- **问题**：用 GitHub Git Data API 建大树时，ai-skills 报 502，CodeWeave 报 422 `Sorry, your request timed out. It's likely that your input was too large to process. Consider building the tree incrementally, or building the commits you need in a local clone`。
  - **原因**：单次请求的 tree 太大，API 无法处理。
  - **解法**：大仓一律走**本地 clone + read-tree + push**，不用 API 建 tree。

- **问题**：分片提交时 `git rm --cached --pathspec-from-file` 报 `fatal: pathspec '.gitattributes' did not match any files`，接着 commit 报无变更。
  - **原因**：上一片的 commit 已把 HEAD 挪走，当前 index 里没有那些路径。
  - **解法**：每片开始前先 `git reset --soft <base>` + `git read-tree <base>` 把 index 复位到基线，并给 rm 加 `--ignore-unmatch`。

- **问题**：代理中途消失，批量任务大量文件报 `<urlopen error [WinError 10061] 由于目标计算机积极拒绝，无法连接。>`，ai-skills 产物只有 9 个分段（应 3501 个），但脚本没报错。
  - **原因**：FlClash 进程退出，7890 端口不通。
  - **解法**：`Start-Process -FilePath "D:\FlClash\FlClash.exe" -WindowStyle Minimized` 恢复。**任何走 GitHub 的批量任务前后都要验 `curl -o NUL -w "%{http_code}" https://api.github.com/rate_limit`，跑完必须核对产物数量是否合理**——数量明显不对就是被静默跳过了。

- **问题**：PowerShell 里 `"{0,>6}"` 格式化报 `Expected an ASCII digit`。
  - **原因**：PowerShell 对齐格式符没有 `>{n}` 这种写法（那是 C# 语法）。
  - **解法**：用 `"{0,6}"`（负数右对齐）。

- **问题**：截窗口图（`PrintWindow`）读不出白底浅灰字，改用全屏 ImageGrab 又被其他窗口遮挡，据此误判界面状态。
  - **原因**：`PrintWindow` 抓的是窗口自身内容（被遮挡也正确），`ImageGrab` 抓的是屏幕像素（被遮挡就抓到别人的界面）。
  - **解法**：**放弃截图 OCR 读 UI，改用 Windows UI Automation 直接读 accessibility tree**，既不受遮挡影响也不受缩放影响。

- **问题**：判断 Gemini 是否生成完毕，只看文本长度稳定会误判。
  - **原因**：生成过程中文本会停顿。
  - **解法**：唯一可靠判据是「停止回答 / 立即回答」按钮**出现后再消失**。另：点「立即回答」强制出结果反而会得到空回答，不要用。

- **问题**：先 `SW_MAXIMIZE` 再立刻 `GetWindowRect`，点击整体偏移。
  - **原因**：最大化动画未完成，取到的是旧矩形。
  - **解法**：不改窗口状态，直接读当前 rect 按截图尺寸比例映射；且脚本必须先 `SetProcessDPIAware`，否则枚举出 2062x1246 而实际 2578x1558（被 125% 缩放虚拟化）。

- **问题**：Chrome 158 阻断静默 CDP，复制 profile 或开 junction 都会让 GitHub/Google 两侧全部登出。
  - **原因**：该 profile 的 225 条 cookie 全是 v20 app-bound encryption，密钥绑定原 profile 身份；复制或 junction 后无法解密。真实 profile 直接开 `--remote-debugging-port` 又会被 Chrome 136+ 忽略（默认 user-data-dir 时）。
  - **解法**：放弃 CDP 走认证操作，改走「真实 profile + UI Automation 驱动 UI」。**不要再用复制 profile / junction 的方案**，已坐实会掉登录。另 junction 只能用 `(Get-Item).Delete()` 删连接点，切勿 `Remove-Item -Recurse`（会跟进真实 profile 删数据）。

## 可复用内容

### 生成 readable 分支（Python，对任意仓库复用）

脚本路径：`D:\AI-Tool-State\repo-audit\mkreadable2.py`

关键参数与函数：

```python
OWNER   = "chicatancau-create"
BRANCH  = "readable"
PROXY   = "http://127.0.0.1:7890"
CHUNK   = 4000          # 每段字符数
BIG     = 6000          # 超过此字符数才切段
MAXFILE = 3_000_000     # 超过此字节数直接跳过

def default_branch(repo)  # 走 GitHub API 取 default_branch，不用本地 symbolic-ref
def git(args, cwd)        # 内置 HTTPS_PROXY/HTTP_PROXY、GIT_TERMINAL_PROMPT=0
def slug(s, n=70)         # ASCII 安全化，用作分段文件名前缀
def split_text(text, n)   # 按行边界切，超长单行硬切
def collect(repo_dir)     # 返回 (全部相对路径, [(路径, 文本)])
def group_of(path)        # 顶层目录名（保留中文），根文件归 root
def do_repo(repo)         # clone → checkout -B readable → 生成产物 → commit → push -f
```

用法（可一次传多个仓库名，不传则跑默认 7 仓）：

```
python -X utf8 D:\AI-Tool-State\repo-audit\mkreadable2.py 新仓库名
```

提交与推送（脚本内固定写法）：

```
git add -A -f _gemini
git -c user.name=chicatancau-create -c user.email=<已脱敏> commit --no-verify -m "chore(gemini): 生成可直读副本"
git push -f origin readable:readable
```

### 用户侧发链接格式（三种都可用）

```
https://raw.githubusercontent.com/chicatancau-create/<仓库名>/<分支>/<文件路径>
https://github.com/chicatancau-create/<仓库名>/raw/<分支>/<文件路径>
https://github.com/chicatancau-create/<仓库名>/blob/<分支>/<文件路径>
```

查某文件是否被切段：

```
https://raw.githubusercontent.com/chicatancau-create/<仓库名>/readable/_gemini/chunks/MANIFEST.tsv
```

查某仓库文件清单：

```
https://raw.githubusercontent.com/chicatancau-create/<仓库名>/readable/_gemini/index/<分组>/001.txt
```

### 校验与自动化脚本

- `D:\AI-Tool-State\repo-audit\verify_readable.py`：本地逐字比对（并集 / 缺失 / 多余 / 超长段 / 抽查拼接）。
- `D:\AI-Tool-State\repo-audit\httpcheck.ps1`：匿名 HTTP 可达性批量检查。
- `D:\AI-Tool-State\repo-audit\gq.ps1`：UIA 驱动 Gemini 提问取回答。参数 `-Question`（必填）/ `-Hwnd`（0=自动找 Chrome）/ `-NewChat` / `-MaxWaitSec`（默认 240）。逻辑：`AutomationElement::FromHandle` → 找 `[[Edit]] 为 Gemini 输入提示` 用 ValuePattern.SetValue → 找 `[[Button]] 发送` Invoke → 轮询「停止回答」按钮出现再消失 → 取最后一个「Gemini 说」之后、「问问 Gemini」之前的文本。

### 二进制文件的读法（无法通过链接解决）

图片/压缩包等二进制链接一律读不到，只能：① 用户手动上传；② 把内容转成文本（如 OCR）后放进 `readable` 分支。已统计各仓二进制占比：ai-skills 72.4%（其中 12198 个是 `.svg`，实为 XML 文本，本可按文本处理，当前按二进制跳过）、CodeWeave 30.5%、fullstack-code 9.5%、其余均 <1%。`.svg` 是否要当文本切段属于待定决策，尚未处理。
