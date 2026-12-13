# 下载 JDK1.8 / 小皮 / NGINX / Redis 到 H 盘

- **日期**：2026-11-27
- **标签**：#下载 #环境搭建 #Windows #JDK8 #phpStudy #nginx #Redis #curl
- **一句话总结**：在本机（梯子开启、国内源可用）用 4 条官方直链把 JDK 1.8、小皮 v8.1、nginx 1.30.8、Redis 5.0.14.1 下到 `H:\下载` 并逐个验完整性；摸清「小皮官网 v8.1 下载按钮不是链接」「GitHub release 直链会超时/中断」「ZIP 只看大小不够，要开条目」三个坑。

## 核心方案与经验

### 最终落点与实测字节数（2026-11-27 15:13–15:16 下载完成）
| 软件 | 文件名 | 字节数 | 来源 | 校验结果 |
|---|---|---|---|---|
| JDK 1.8 | `jdk-8u202-windows-x64.exe` | 221,852,512 | 华为云镜像 | `.VersionInfo` 为 `8.0.2020.8` / `Java Platform SE 8 U202` |
| 小皮 phpStudy | `phpStudy_v8.1_x64.zip` | 81,485,042 | public.xp.cn 官方 | ZIP 可开，4 条目，内含 `phpstudy_x64_8.1.1.3.exe`（77.88 MB） |
| NGINX | `nginx-1.30.8_windows.zip` | 2,775,867 | nginx.org 官方 | ZIP 可开，45 条目，含 `nginx-1.30.8/nginx.exe`（6.32 MB） |
| Redis | `Redis-x64-5.0.14.1.zip` | 12,617,669 | GitHub tporadowski | ZIP 可开，16 条目，含 `redis-server.exe` / `redis-cli.exe` |

- **版本选型依据**：
  - JDK 选 **Oracle 8u202**：8u202 是最后一个免账号登录、可自由商用的 Oracle 8 版本，8u203 起要 Oracle 账号。
  - 用户 `H:\下载\1.8` 里已有 Amazon Corretto `1.8.0_514`（`release` 文件 JAVA_VERSION="1.8.0_514"，197 MB），与 Oracle 8u202 可共存，不冲突、不必替换。
  - nginx 选 **1.30.8**：`https://nginx.org/en/download.html` 页面 `Stable version` 段实测指向 `nginx-1.30.8`；主线是 1.31.x（实测目录里最高 1.31.10）。
  - Redis 选 **5.0.14.1**：Windows 无官方新版，tporadowski 维护的 5.0.14.1 是当前 Windows 端事实标准；Redis 6/7 原生 Windows 无构建，需 WSL/Docker。

### 四条可用直链（国内网络实测 200/206）
```
# JDK 1.8 Oracle 8u202（华为云镜像，免登录）
https://repo.huaweicloud.com/java/jdk/8u202-b08/jdk-8u202-windows-x64.exe

# 小皮 phpStudy v8.1 x64（官方 CDN，就是官网 v8.1 按钮背后的包）
https://public.xp.cn/upgrades/phpStudy_64.zip

# nginx Windows 稳定版（版本号换掉即可换版，目录页 /download/ 可列全量）
https://nginx.org/download/nginx-1.30.8.zip

# Redis Windows 维护版
https://github.com/tporadowski/redis/releases/download/v5.0.14.1/Redis-x64-5.0.14.1.zip
```

### 并行下载 + 断点续传（实测可用）
```powershell
$ProgressPreference='SilentlyContinue'
$targets = @(
  @{ n='jdk-8u202-windows-x64.exe'; u='https://repo.huaweicloud.com/java/jdk/8u202-b08/jdk-8u202-windows-x64.exe' },
  @{ n='phpStudy_v8.1_x64.zip';      u='https://public.xp.cn/upgrades/phpStudy_64.zip' },
  @{ n='nginx-1.30.8_windows.zip';   u='https://nginx.org/download/nginx-1.30.8.zip' },
  @{ n='Redis-x64-5.0.14.1.zip';     u='https://github.com/tporadowski/redis/releases/download/v5.0.14.1/Redis-x64-5.0.14.1.zip' }
)
foreach($t in $targets){
  $out = Join-Path 'H:\下载' $t.n
  # -C - 断点续传，重跑同一条命令即可补完；-L 跟跳转（GitHub 必须）
  Start-Process curl.exe -ArgumentList @('-L','--retry','3','--retry-delay','2','-C','-','--connect-timeout','15','-o',$out,'-sS',$t.u) -NoNewWindow
}
```

## 踩坑记录

- **问题**：`https://www.xp.cn/download.html` 返回 404；`www.xp.cn/phpstudy` 页面里能搜到 `JspStudy.zip`、`PhpStudy2018.zip` 等历史版本直链，唯独最新的「下载 phpStudy v8.1」扒不出 href。
- **原因**：页面上那个 v8.1 按钮是 `<button type="button">`，点击由前端 JS 处理（或走接口下发地址），HTML 源码里根本没有目标 URL；页面里出现的 `public.xp.cn/upgrades/*.zip` 只有历史版本。
- **解法**：按官方 CDN 的命名规律直接拼 `https://public.xp.cn/upgrades/phpStudy_64.zip`，HEAD 得 `Content-Length: 81485042`、`Last-Modified: Mon, 25 Sep 2023 06:02:52 GMT`，下载后 ZIP 内就是 `phpstudy_x64_8.1.1.3.exe`，与官网标注的 v8.1 一致。

- **问题**：GitHub release 直链第一次请求 `curl: (28) Connection timed out after 15014 milliseconds`；phpStudy 那个包下到一半报 `curl: (56) Recv failure: Connection was reset`，文件停在 31,010,816 字节（远端应为 81,485,042）。
- **原因**：本机到 GitHub/国外 CDN 的连接不稳定（当前有代理），长时间单连接会被中间设备掐断；`-r 0-200000` 短请求却正常返回 206，说明是长连接持续传输阶段被断，不是域名不可达。
- **解法**：① 一律加 `-C -` 断点续传，中断后重跑同一条命令从断点继续，phpStudy 靠这个补完了剩余 50 MB；② 兜底备用镜像 `https://ghfast.top/<原URL>`、`https://gh-proxy.com/<原URL>` 实测均返回 206 可用；③ 下完必须验 ZIP 条目，不能只看文件大小（大小对得上但尾部截断时，`OpenRead` 会直接抛异常）。

- **问题**：并行下载用 `Start-Process ... -PassThru -Wait` 会把整个会话卡住 4 分钟，且拿不到每个任务的 exit code。
- **原因**：`-Wait` 阻塞当前 pwsh 进程直到所有子进程结束，而 curl 走的是 `-sS` 静默输出，中途没有任何进度可视。
- **解法**：`Start-Process` 不带 `-Wait`，在后台任务里启动；进度靠定时 `Get-ChildItem H:\下载 -File | 看 Length` + `Get-Process curl` 是否还在来判定，比 parse curl 输出稳。

- **问题**：`Get-ChildItem -Path 'C:\','D:\' ... -Recurse -File` 全盘按文件名找 4 个包，单次调用超 120 s 被自动转后台。
- **原因**：6 个盘符全量递归，目录项基数太大。
- **解法**：要么直接在 `H:\下载` 定点查（本次文件本来就都在一个目录），要么只对怀疑的盘符单独跑并接受后台化，用 `job_output -wait` 收结果。

## 可复用内容

### 下载后必做的三重校验（缺一不可）
```powershell
# 1) 大小对齐：本地字节数 vs 远端 Content-Length（-L 跟跳转，GitHub 必须）
$u='https://public.xp.cn/upgrades/phpStudy_64.zip'
& curl.exe -sSIL --max-time 20 $u | Select-String -Pattern '^content-length:'

# 2) ZIP 完整性：能打开并数出条目（比只看大小可靠，尾部截断会抛异常）
Add-Type -AssemblyName System.IO.Compression.FileSystem
$f='H:\下载\phpStudy_v8.1_x64.zip'
try{
  $z=[System.IO.Compression.ZipFile]::OpenRead($f)
  Write-Output ("条目数: " + $z.Entries.Count)
  $z.Entries | Select-Object -First 8 FullName | Format-Table -AutoSize
  $z.Dispose()
}catch{ Write-Output ("ZIP 损坏: " + $_.Exception.Message) }

# 3) EXE 身份：安装包看 PE 版本信息，确认不是"大小对但内容错"
(Get-Item 'H:\下载\jdk-8u202-windows-x64.exe').VersionInfo |
  Select-Object FileVersion,ProductName,FileDescription

# 4) 哈希留档（多文件核对时用）
Get-FileHash 'H:\下载\nginx-1.30.8_windows.zip' -Algorithm SHA256 | Select-Object Hash
```

### nginx 版本速查（不靠猜，读官网稳定版段）
```powershell
$d = (& curl.exe -sS -L --max-time 25 'https://nginx.org/en/download.html') -join "`n"
[regex]::Matches(($d -replace '\s+',' '),'Stable version.{0,300}') | ForEach-Object { $_.Value }
# 实测输出含： Stable version ... nginx-1.30.8
# 全量版本号： curl -sS https://nginx.org/download/ | 抓 nginx-(\d+\.\d+\.\d+)\.zip
```

### 安装注意（小皮）
- 压缩包内文件名 `安装路径不能包含中文或空格.txt`，即**安装路径必须纯英文无空格**，建议 `D:\phpstudy_pro` 这类。
- 包内只有 `phpstudy_x64_8.1.1.3.exe`，是安装器不是绿色版，解压后仍需运行安装。

### 交付后的状态记录（重要，避免误判）
- 2026-11-27 15:16 下载完成时，4 个文件确实在 `H:\下载` 下且校验通过。
- 2026-11-27 18:5x 为写本笔记复查时，`H:\下载` 下 4 个文件已全部消失；按文件名对 `C:\ D:\ E:\ F:\ G:\ H:\` 全盘检索均无命中，`H:\$RECYCLE.BIN` 里也没有对应条目（回收站只有旧的 `.1.8.intellij`、`1.8`、`jdk17-*` 等无关项）。
- 结论：文件是**在两次会话之间被移出或被彻底删除**，不是本任务删除的。按本机「用户删的东西不默认恢复」铁律，**未重新下载**。如仍需要，直接用上面四条直链重跑即可。
