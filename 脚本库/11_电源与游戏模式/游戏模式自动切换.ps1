# 游戏 / 高性能场景自动切换（系统级常驻，SYSTEM 权限）  v5
#
# 作用
#   办公时        ->「办公静音」电源计划 + GPU 核心频率锁 210~1500MHz
#   需要高性能时  ->「游戏性能」电源计划 + GPU 频率解除限制
#   需求消失后自动切回。全程无需手动操作。
#
# 三层触发（任一满足即切高性能）
#   1. 进程名白名单    —— 精确命中，启动即切，无延迟
#   2. 游戏库路径匹配  —— exe 位于 Steam 库目录下即视为游戏，自动覆盖今后新装的 Steam 游戏
#   3. 负载兜底        —— GPU 利用率 >= 50% 或 CPU 利用率 >= 70%，各需连续 4 次采样
#   退出：三条同时不满足并持续 15 次采样（约 75 秒），避免抖动
#
# EC 层约束
#   OpenRevo 的功率档位是用户手动设定的硬上限。本脚本只读取该档位写入日志，
#   绝不修改 config.json、绝不切档。切到「游戏性能」后，实际性能天花板仍由 EC 决定，
#   本脚本只负责把 Windows 侧的调度、GPU 限频全部放开，不在 EC 之上再叠加限制。
#
# 维护工具：同目录 信标.ps1（添加软件 / 全盘自检 / 查看规则）
#
# 历史
#   2026-12-06 初版：只监控 cs2 / stellaris
#   2026-12-06 晚 v2：白名单 + 负载兜底
#   2026-12-06 夜 v3：新增游戏库路径级匹配与常驻进程排除名单，
#                     白名单按类别重排并补齐本机已装的全部游戏与专业软件，
#                     拆出「信标追加区」供 信标.ps1 自动写入
#   2026-12-13 v5：GPU 触发分档（>=65% 单独触发；50~65% 需 CPU>=20%），
#                  降低视频/浏览器硬件加速误判；日志超过 2MB 自动轮转
#
# 部署：计划任务 GameModeAutoSwitch（SYSTEM / 开机启动 / 最高权限 / 隐藏窗口）
# 日志：C:\ProgramData\GameModeAutoSwitch.log

$OfficeGuid   = '2dea5c8d-cb81-43c5-a07a-7016ac2ec772'
$GameGuid     = 'fcc219db-36f2-4d69-96a7-6ffedffb4677'
$LogFile      = 'C:\ProgramData\GameModeAutoSwitch.log'
$Smi          = 'C:\Windows\System32\nvidia-smi.exe'
$OfficeGpuMax = 1500

# ---- 负载兜底参数 ----
$GpuThreshold     = 50    # GPU 利用率阈值（%）
$GpuHighThreshold = 65    # GPU 高阈值：单独达到即触发（不看 CPU），挡住「GPU 中等+CPU 空闲」的视频硬件加速误判
$CpuCompanion     = 20    # GPU 处于 50~65% 时，CPU 需至少达到此值才算真实负载
$CpuThreshold     = 70    # CPU 利用率阈值（%，真实占用 0-100）
$RiseSamples      = 4     # 连续达标多少次才切高性能（4 次约 20 秒）
$FallSamples      = 15    # 连续不达标多少次才切回办公（15 次约 75 秒）
$PollSeconds      = 4     # 轮询间隔（秒）
$LogMaxBytes      = 2MB   # 日志超过此大小自动归档为 .1，防止无限增长

# ---- 基础进程名白名单 ----
# 只放「运行中即代表正在消耗性能」的主进程。
# 切勿放常驻客户端或后台服务，否则开机就一直高性能、风扇狂转。
$BaseNames = @(
    # 游戏：本机已装，进程名已按实际 exe 核实
    'cs2',
    'stellaris',
    'dontstarve_steam_x64',
    'dontstarve_steam',
    'castle',
    'Plain Craft Launcher 2',
    'Eternum',
    # 游戏：主流作品，便于今后直接安装游玩
    'dota2', 'valorant', 'League of Legends', 'r5apex', 'overwatch',
    'RainbowSix', 'RainbowSix_DX11', 'EscapeFromTarkov', 'RustClient', 'TslGame',
    'hoi4', 'eu4', 'ck3', 'victoria3', 'Cyberpunk2077', 'eldenring', 'Sekiro',
    'armoredcore6', 'Satisfactory', 'GenshinImpact', 'YuanShen', 'StarRail',
    'ZenlessZoneZero', 'BH3', 'GTA5', 'RDR2',
    # 建模 / 渲染 / 剪辑 / 合成 / 录制
    '3dsmax', 'blender', 'maya', 'unrealeditor', 'UE4Editor', 'UE5Editor',
    'Resolve', 'Adobe Premiere Pro', 'Adobe Audition', 'AfterFX', 'obs64',
    'CapCut', 'handbrake', 'vray',
    # 虚拟机 / 跑分 / 压测
    'vmware-vmx', 'qemu-system-x86_64', '3DMark', 'Cinebench'
)

# ---- 基础游戏库路径白名单 ----
# exe 完整路径落在这些目录下即视为游戏，无需逐个登记进程名。
# 今后在 Steam 装的任何游戏都会被自动覆盖，不必再改脚本。
$BaseDirs = @(
    'F:\SteamLibrary\steamapps\common',
    'D:\steam\steamapps\common',
    'D:\DaVinci'
)

# ---- 信标追加区（由 信标.ps1 自动维护，请勿手工改动）----
# KVMem 按用户要求加入：仅推理进程触发，控制台与浏览器不触发；模型停止后按既有规则回落。
$ExtraNames = @(
    'strata-poly'
)
$ExtraDirs = @(
)
$WatchNames = $BaseNames + $ExtraNames
$WatchDirs  = $BaseDirs + $ExtraDirs

# ---- 排除名单 ----
# 即使进程名或路径命中，也一律忽略的常驻进程（壁纸、客户端、后台服务、浏览器内核）。
# 这份名单是防止「一开机就高性能」的安全阀。
$IgnoreNames = @(
    'wallpaper64', 'wallpaper32',
    'CapCutService',
    'steam', 'steamwebhelper', 'steamservice',
    'vmware-authd', 'vmware-usbarbitrator64', 'vmnetdhcp', 'vmnat',
    'obs-browser-page',
    'Adobe CEF Helper', 'CCLibrary', 'AdobeIPCBroker', 'Adobe Desktop Service',
    'Creative Cloud', 'node',
    'LeagueClient', 'LeagueClientUx',
    'EpicGamesLauncher', 'Battle.net', 'GalaxyClient', 'UbisoftConnect',
    'NVIDIA Overlay', 'nvcontainer'
)

function Write-Log($msg) {
    $line = '{0} {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg
    # 日志轮转：超过阈值就把当前日志挪成 .1（覆盖旧档），最多保留一份旧档
    try {
        if ((Test-Path -LiteralPath $LogFile) -and ((Get-Item -LiteralPath $LogFile).Length -gt $LogMaxBytes)) {
            Move-Item -LiteralPath $LogFile -Destination ($LogFile + '.1') -Force -ErrorAction SilentlyContinue
        }
    } catch { }
    Add-Content -LiteralPath $LogFile -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue
}

# 一次进程快照完成名字与路径两轮匹配，避免每个轮询周期重复查询进程表
function Get-HighPerfTrigger {
    $procs = @(Get-Process -ErrorAction SilentlyContinue)

    $live = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($pr in $procs) { [void]$live.Add($pr.Name) }

    # 第一轮：进程名精确命中
    foreach ($n in $WatchNames) {
        if ($IgnoreNames -contains $n) { continue }
        if ($live.Contains($n)) { return ('名字:{0}' -f $n) }
    }

    # 第二轮：exe 路径落在游戏库目录下
    foreach ($pr in $procs) {
        if ($IgnoreNames -contains $pr.Name) { continue }
        $path = $null
        try { $path = $pr.Path } catch { continue }
        if ([string]::IsNullOrEmpty($path)) { continue }
        foreach ($d in $WatchDirs) {
            if ($path.StartsWith($d, [System.StringComparison]::OrdinalIgnoreCase)) {
                return ('路径:{0} -> {1}' -f $pr.Name, $path)
            }
        }
    }
    return $null
}

function Get-GpuUtil {
    if (-not (Test-Path -LiteralPath $Smi)) { return -1 }
    $out = & $Smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>$null
    if (-not $out) { return -1 }
    $v = ($out | Select-Object -First 1).Trim()
    if ($v -match '^\d+$') { return [int]$v }
    return -1
}

function Get-CpuUtil {
    # 必须用 % Processor Time（真实占用 0-100）。
    # 不能用 % Processor Utility：该指标按睿频倍率放大，本机空闲 8% 时读数 186%，
    # 会让 70% 阈值永久超限、切不回办公模式（2026-12-06 实测踩到）。
    $c = (Get-Counter '\Processor Information(_Total)\% Processor Time' -MaxSamples 1 -SampleInterval 1 -ErrorAction SilentlyContinue).CounterSamples[0].CookedValue
    if ($c -eq $null) {
        $c = (Get-Counter '\Processor(_Total)\% Processor Time' -MaxSamples 1 -SampleInterval 1 -ErrorAction SilentlyContinue).CounterSamples[0].CookedValue
    }
    if ($c -eq $null) { return -1 }
    return [int]$c
}

function Set-HighPerf {
    powercfg /setactive $GameGuid | Out-Null
    & $Smi -rgc 2>&1 | Out-Null
}

function Set-OfficeMode {
    powercfg /setactive $OfficeGuid | Out-Null
    & $Smi -lgc 210,$OfficeGpuMax 2>&1 | Out-Null
}

# ---- EC 层只读探测（OpenRevo 控制中心）----
# 用户的功率档位是硬上限：本脚本只读不写，永不修改 config.json、永不切档。
# 读取仅用于日志标注，让「切了高性能为什么还不够快」有据可查。
$EcConfig   = 'C:\Users\Admin\AppData\Roaming\OpenRevo\config.json'
$EcModeName = @{ 1 = '办公'; 2 = '均衡'; 3 = '狂暴'; 4 = '极客调校' }
function Get-EcMode {
    try {
        $fs = [System.IO.File]::Open($EcConfig, 'Open', 'Read', 'ReadWrite')
        $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8)
        $txt = $sr.ReadToEnd(); $sr.Close(); $fs.Close()
        $m = [int]($txt | ConvertFrom-Json).power_mode
        if ($EcModeName.ContainsKey($m)) { return ('EC={0}({1})' -f $EcModeName[$m], $m) }
        return ('EC={0}' -f $m)
    } catch { return 'EC=未取到' }
}

Write-Log ("===== 启动 v5（名字 {0} 项 + 路径 {1} 项 + 负载兜底）：GPU>={2}%(或>={4}%) / CPU>={3}% =====" -f $WatchNames.Count, $WatchDirs.Count, $GpuThreshold, $CpuThreshold, $GpuHighThreshold)
foreach ($d in $WatchDirs) {
    if (-not (Test-Path -LiteralPath $d)) { Write-Log "警告：路径白名单目录不存在 -> $d" }
}

# 启动即确保处于办公状态
Set-OfficeMode
Write-Log "初始化完成：办公静音 + GPU 限频 ${OfficeGpuMax}MHz"
Write-Log ("EC 档位（只读，本脚本不写入）：{0}" -f (Get-EcMode))

$isHigh   = $false
$riseHits = 0
$fallHits = 0

while ($true) {
    $matched = Get-HighPerfTrigger

    $gpu = Get-GpuUtil
    $cpu = Get-CpuUtil

    # GPU 触发分两档：>=65% 单独算；50~65% 需 CPU 也 >=20%，避免视频/浏览器硬件加速误判
    $gpuHit  = ($gpu -ge 0) -and (($gpu -ge $GpuHighThreshold) -or (($gpu -ge $GpuThreshold) -and ($cpu -ge $CpuCompanion)))
    $cpuHit  = ($cpu -ge 0) -and ($cpu -ge $CpuThreshold)
    $loadHit = $gpuHit -or $cpuHit
    $need    = ($null -ne $matched) -or $loadHit

    if ($need) {
        $riseHits = $riseHits + 1
        $fallHits = 0
    } else {
        $fallHits = $fallHits + 1
        $riseHits = 0
    }

    if (-not $isHigh) {
        if ($null -ne $matched) {
            $isHigh = $true
            Set-HighPerf
            Write-Log "进入高性能：$matched（GPU=${gpu}% CPU=${cpu}% $(Get-EcMode)）"
        } elseif ($riseHits -ge $RiseSamples) {
            $isHigh = $true
            Set-HighPerf
            Write-Log "进入高性能：持续负载（GPU=${gpu}% CPU=${cpu}% $(Get-EcMode)）"
        }
    } else {
        if ($fallHits -ge $FallSamples) {
            $isHigh = $false
            Set-OfficeMode
            Write-Log "回到办公：负载已回落（GPU=${gpu}% CPU=${cpu}% $(Get-EcMode)）"
        }
    }

    Start-Sleep -Seconds $PollSeconds
}