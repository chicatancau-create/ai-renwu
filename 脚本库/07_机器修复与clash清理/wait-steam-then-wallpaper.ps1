<#
.SYNOPSIS
  开机自启辅助：等 Steam 启动并登录成功后再拉起 Wallpaper Engine。

.DESCRIPTION
  背景（2026-12-17）：Wallpaper Engine 与 Steam 同时开机自启，若 Steam 正在自动更新或尚未登录，
  WE 的 Steam 连接初始化会失败并弹窗「Steam 连接无法初始化」，且不会自动重连。
  本脚本替代注册表 Run 项 WallpaperEngine 的直接启动：
    1. 若 wallpaper64 已在运行，直接退出；
    2. 轮询等待 steam.exe 存在，且其 connection_log.txt 中出现晚于本次 steam.exe 启动时间的
       「Logged On」记录（即 Steam 已登录成功）；Steam 因更新重启时 StartTime 变化，会继续等新的一次登录；
    3. 超时（默认 900 秒）后仍尽力启动 WE，避免完全不起壁纸。
  路径全部从注册表 / Steam 库配置推导，不写死盘符。
#>
param(
    [int]$MaxWaitSeconds = 900,
    [int]$PollSeconds = 3
)

# 读取 Steam 安装目录（注册表 SteamPath），失败时回退到常见路径
function Get-SteamDir {
    $reg = Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue
    if ($reg -and $reg.SteamPath) {
        $p = $reg.SteamPath -replace '/', '\'
        if (Test-Path (Join-Path $p 'steam.exe')) { return $p }
    }
    foreach ($c in @('D:\steam', 'C:\Program Files (x86)\Steam')) {
        if (Test-Path (Join-Path $c 'steam.exe')) { return $c }
    }
    return $null
}

# 在 Steam 全部库目录中定位 Wallpaper Engine 主程序
function Get-WallpaperEngineExe {
    param([string]$SteamDir)
    $candidates = New-Object System.Collections.Generic.List[string]
    $vdf = Join-Path $SteamDir 'steamapps\libraryfolders.vdf'
    if (Test-Path $vdf) {
        foreach ($line in Get-Content -LiteralPath $vdf -ErrorAction SilentlyContinue) {
            if ($line -match '"path"\s+"([^"]+)"') {
                $lib = $Matches[1] -replace '\\\\', '\'
                $candidates.Add((Join-Path $lib 'steamapps\common\wallpaper_engine\wallpaper64.exe'))
            }
        }
    }
    $candidates.Add((Join-Path $SteamDir 'steamapps\common\wallpaper_engine\wallpaper64.exe'))
    foreach ($exe in $candidates) {
        if (Test-Path -LiteralPath $exe) { return $exe }
    }
    return $null
}

# 判断 Steam 是否在 $Since 之后登录成功：读 connection_log.txt 尾部最后一条 [Logged On 的时间
function Test-SteamLoggedOn {
    param([string]$LogPath, [datetime]$Since)
    if (-not (Test-Path -LiteralPath $LogPath)) { return $false }
    try {
        $tail = Get-Content -LiteralPath $LogPath -Tail 400 -ErrorAction Stop
    } catch { return $false }
    $last = $null
    foreach ($line in $tail) {
        if ($line -match '^\[(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})\] \[Logged On,') {
            $t = [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd HH:mm:ss', [Globalization.CultureInfo]::InvariantCulture)
            if ($last -eq $null -or $t -gt $last) { $last = $t }
        }
    }
    if ($last -eq $null) { return $false }
    return ($last -ge $Since.AddSeconds(-2))
}

# 以静默方式启动 Wallpaper Engine
function Start-WallpaperEngine {
    param([string]$Exe)
    $dir = Split-Path -Parent $Exe
    Start-Process -FilePath $Exe -ArgumentList '-silent' -WorkingDirectory $dir
}

# 被点源（. .\本脚本.ps1）加载时只定义函数，不执行主流程，便于单独验证函数
if ($MyInvocation.InvocationName -ne '.') {
    if (Get-Process wallpaper64 -ErrorAction SilentlyContinue) { exit 0 }
    $steamDir = Get-SteamDir
    $weExe = if ($steamDir) { Get-WallpaperEngineExe -SteamDir $steamDir } else { $null }
    if (-not $weExe) { exit 1 }
    if ($steamDir) {
        $logPath = Join-Path $steamDir 'logs\connection_log.txt'
        $deadline = (Get-Date).AddSeconds($MaxWaitSeconds)
        while ((Get-Date) -lt $deadline) {
            if (Get-Process wallpaper64 -ErrorAction SilentlyContinue) { exit 0 }
            $steam = Get-Process steam -ErrorAction SilentlyContinue | Sort-Object StartTime -Descending | Select-Object -First 1
            $steamStart = $null
            if ($steam) { try { $steamStart = $steam.StartTime } catch { $steamStart = $null } }
            if ($steamStart -and (Test-SteamLoggedOn -LogPath $logPath -Since $steamStart)) { break }
            Start-Sleep -Seconds $PollSeconds
        }
    }
    Start-WallpaperEngine -Exe $weExe
}
