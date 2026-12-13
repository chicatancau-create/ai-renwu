<#
.SYNOPSIS
    高性能模式信标 —— 自动切换脚本的维护工具

.DESCRIPTION
    配合同目录的「游戏模式自动切换.ps1」使用，提供四个动作：

    -Add <软件名>
        定位软件真实 exe -> 提取进程名 -> 判断是否已被现有规则覆盖
        -> 未覆盖则写入脚本信标追加区 -> 备份 -> 重启计划任务 -> 立即切高性能

    -Scan
        全盘自检：扫描 Steam 库、注册表已安装软件、各盘大体积 exe，
        列出所有可能是「游戏 / 渲染 / 建模 / 剪辑 / 跑分」类软件，
        并标注是否已被规则覆盖，避免漏装。

    -List
        打印当前生效的全部规则（名字 / 路径 / 排除）。

    -Status
        查看当前电源方案、GPU 频率锁、日志尾部。

.EXAMPLE
    .\信标.ps1 -Add "赛博朋克2077"
    .\信标.ps1 -Add "Cinema 4D"
    .\信标.ps1 -Scan
    .\信标.ps1 -List
    .\信标.ps1 -Status
#>

[CmdletBinding()]
param(
    [string]$Add,
    [switch]$Scan,
    [switch]$List,
    [switch]$Status
)

$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$ScriptPath = Join-Path $PSScriptRoot '游戏模式自动切换.ps1'
$TaskName   = 'GameModeAutoSwitch'
$LogFile    = 'C:\ProgramData\GameModeAutoSwitch.log'
$BackupDir  = Join-Path $PSScriptRoot '备份'

# 判定一个软件是否属于「高性能场景」的关键词
$HighPerfKeywords = @(
    'game', '游戏', 'steam', 'epic', 'battle.net', '暴雪', 'wegame', 'origin', 'ubisoft',
    '原神', '崩坏', '星穹铁道', '绝区零', '米哈游',
    '3ds max', 'maya', 'blender', 'cinema 4d', 'c4d', 'houdini', 'zbrush', 'mudbox',
    'substance', 'v-ray', 'vray', 'corona', 'keyshot', 'lumion', 'enscape', 'twinmotion',
    'sketchup', 'revit', 'autocad', 'solidworks', 'inventor', 'fusion 360', 'rhino',
    'unity', 'unreal', 'ue4', 'ue5',
    'davinci', 'premiere', 'after effects', 'audition', 'media encoder', 'lightroom',
    'capcut', '剪映', 'obs studio', 'handbrake', 'vegas', 'edius', 'final cut',
    '3dmark', 'cinebench', 'furmark', 'occt', 'aida64', 'geekbench', 'vray benchmark',
    'vmware', 'virtualbox', 'qemu', 'hyper-v'
)

function Write-Head($text) {
    Write-Host ""
    Write-Host ("=" * 62) -ForegroundColor DarkCyan
    Write-Host "  $text" -ForegroundColor Cyan
    Write-Host ("=" * 62) -ForegroundColor DarkCyan
}

# ---------- 读取主脚本当前规则 ----------
function Get-Rules {
    if (-not (Test-Path -LiteralPath $ScriptPath)) {
        throw "找不到主脚本：$ScriptPath"
    }
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($ScriptPath, [ref]$null, [ref]$null)
    $parts = @()
    foreach ($s in $ast.EndBlock.Statements) {
        if ($s -is [System.Management.Automation.Language.AssignmentStatementAst]) { $parts += $s.Extent.Text }
    }
    Invoke-Expression ($parts -join "`r`n")
    return [pscustomobject]@{
        BaseNames   = @($BaseNames)
        ExtraNames  = @($ExtraNames)
        BaseDirs    = @($BaseDirs)
        ExtraDirs   = @($ExtraDirs)
        WatchNames  = @($WatchNames)
        WatchDirs   = @($WatchDirs)
        IgnoreNames = @($IgnoreNames)
    }
}

# ---------- 判断某进程名 / 路径是否已被覆盖 ----------
function Test-Covered {
    param($Rules, $ProcessName, $ExePath)
    if ($ProcessName -and ($Rules.WatchNames -contains $ProcessName)) {
        if ($Rules.IgnoreNames -contains $ProcessName) { return '被排除名单拦截' }
        return '已被进程名覆盖'
    }
    if ($ExePath) {
        foreach ($d in $Rules.WatchDirs) {
            if ($ExePath.StartsWith($d, [System.StringComparison]::OrdinalIgnoreCase)) { return '已被路径规则覆盖' }
        }
    }
    return $null
}

# ---------- 定位软件 ----------
function Find-AppCandidates {
    param([string]$Keyword)

    $results = @()

    # 1) 注册表已安装软件
    $keys = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    foreach ($k in $keys) {
        Get-ItemProperty $k -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -and $_.DisplayName -like "*$Keyword*" } |
            ForEach-Object {
                $exe = $null
                if ($_.DisplayIcon) {
                    $ico = ($_.DisplayIcon -split ',')[0].Trim('"', ' ')
                    if ($ico -like '*.exe' -and (Test-Path -LiteralPath $ico)) { $exe = $ico }
                }
                if (-not $exe -and $_.InstallLocation -and (Test-Path -LiteralPath $_.InstallLocation)) {
                    $exe = Get-ChildItem -LiteralPath $_.InstallLocation -Filter '*.exe' -Depth 2 -ErrorAction SilentlyContinue |
                           Where-Object { $_.Length -gt 500KB } | Sort-Object Length -Descending |
                           Select-Object -First 1 -ExpandProperty FullName
                }
                if ($exe) {
                    $results += [pscustomobject]@{
                        Source = '注册表'
                        Name   = $_.DisplayName
                        Exe    = $exe
                    }
                }
            }
    }

    # 2) 开始菜单快捷方式
    $smRoots = @("$env:ProgramData\Microsoft\Windows\Start Menu\Programs", "$env:APPDATA\Microsoft\Windows\Start Menu\Programs")
    $sh = New-Object -ComObject WScript.Shell
    foreach ($r in $smRoots) {
        Get-ChildItem $r -Filter '*.lnk' -Recurse -ErrorAction SilentlyContinue |
            Where-Object { $_.BaseName -like "*$Keyword*" } | ForEach-Object {
                $target = $sh.CreateShortcut($_.FullName).TargetPath
                if ($target -and (Test-Path -LiteralPath $target)) {
                    $results += [pscustomobject]@{ Source = '开始菜单'; Name = $_.BaseName; Exe = $target }
                }
            }
    }

    # 3) Steam 已安装游戏（只处理 ...\steamapps\common 结构，跳过 D:\DaVinci 这类普通目录）
    $rules = Get-Rules
    foreach ($lib in $rules.WatchDirs) {
        if ($lib -notmatch '\\steamapps\\common$') { continue }
        $parent = Split-Path $lib -Parent          # ...\steamapps
        $root   = Split-Path $parent -Parent       # ...\steam 或 F:\SteamLibrary
        $acfDir = Join-Path $root 'steamapps'
        if (-not (Test-Path -LiteralPath $acfDir)) { continue }
        Get-ChildItem $acfDir -Filter 'appmanifest_*.acf' -ErrorAction SilentlyContinue | ForEach-Object {
            $c = Get-Content $_.FullName -Raw -ErrorAction SilentlyContinue
            if ($c -match '"name"\s+"([^"]+)"' -and $matches[1] -like "*$Keyword*") {
                $gameName = $matches[1]
                $gameDir  = Join-Path $lib (($c | Select-String '"installdir"\s+"([^"]+)"').Matches.Groups[1].Value)
                if (Test-Path -LiteralPath $gameDir) {
                    $exe = Get-ChildItem -LiteralPath $gameDir -Filter '*.exe' -Recurse -Depth 3 -ErrorAction SilentlyContinue |
                           Where-Object { $_.Length -gt 2MB } | Sort-Object Length -Descending |
                           Select-Object -First 1 -ExpandProperty FullName
                    if ($exe) { $results += [pscustomobject]@{ Source = 'Steam'; Name = $gameName; Exe = $exe } }
                }
            }
        }
    }

    return $results | Sort-Object Name -Unique
}

# ---------- 写入追加区 ----------
function Update-WatchScript {
    param([string[]]$NewNames, [string[]]$NewDirs)

    $bak = Join-Path $BackupDir ("游戏模式自动切换_{0}.ps1" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
    if (-not (Test-Path -LiteralPath $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null }
    Copy-Item -LiteralPath $ScriptPath -Destination $bak -Force

    $text = [System.IO.File]::ReadAllText($ScriptPath, [System.Text.Encoding]::UTF8)

    if ($NewNames.Count -gt 0) {
        $block = "`$ExtraNames = @(`r`n" + (($NewNames | ForEach-Object { "    '$_'" }) -join ",`r`n") + "`r`n)"
    } else {
        $block = "`$ExtraNames = @(`r`n)"
    }
    $text = [regex]::Replace($text, '\$ExtraNames = @\([\s\S]*?\r?\n\)', $block, 1)

    if ($NewDirs.Count -gt 0) {
        $block2 = "`$ExtraDirs = @(`r`n" + (($NewDirs | ForEach-Object { "    '$_'" }) -join ",`r`n") + "`r`n)"
    } else {
        $block2 = "`$ExtraDirs = @(`r`n)"
    }
    $text = [regex]::Replace($text, '\$ExtraDirs = @\([\s\S]*?\r?\n\)', $block2, 1)

    [System.IO.File]::WriteAllText($ScriptPath, $text, (New-Object System.Text.UTF8Encoding($true)))

    # 语法校验，失败自动回滚
    $errs = $null
    [System.Management.Automation.Language.Parser]::ParseFile($ScriptPath, [ref]$null, [ref]$errs) | Out-Null
    if ($errs.Count -gt 0) {
        Copy-Item -LiteralPath $bak -Destination $ScriptPath -Force
        throw ("写入后语法校验失败（{0} 处），已回滚到 {1}" -f $errs.Count, $bak)
    }
    return $bak
}

# ---------- 重启计划任务 ----------
function Restart-Beacon {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

    if ($isAdmin) {
        schtasks /end /tn $TaskName 2>&1 | Out-Null
        Start-Sleep -Seconds 2
        schtasks /run /tn $TaskName 2>&1 | Out-Null
        Start-Sleep -Seconds 2
        $q = schtasks /query /tn $TaskName /fo LIST 2>&1
        return ($q -match 'Running|正在运行')
    }

    $tmp = Join-Path $env:TEMP ("beacon_restart_{0}.ps1" -f (Get-Date -Format 'HHmmss'))
    $cmd = @"
schtasks /end /tn "$TaskName"
Start-Sleep -Seconds 2
schtasks /run /tn "$TaskName"
Start-Sleep -Seconds 2
schtasks /query /tn "$TaskName" /fo LIST
"@
    Set-Content -LiteralPath $tmp -Value $cmd -Encoding UTF8
    Start-Process pwsh -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $tmp -Verb RunAs -Wait
    Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    return $true
}

# ---------- 全盘自检 ----------
# 组件类噪音：运行库、插件、安装器，不是需要限频的主程序
$NoiseKeywords = @(
    'redistributable', 'runtime', 'sdk', 'targeting pack', 'language pack',
    'installer', 'uninstall', 'update', 'updater', 'driver', '驱动',
    'plugin', 'component', 'extension', 'for 3ds max', 'for maya', 'for revit',
    'service', 'helper', 'template', 'msi', '游戏加加', 'anticheat', '反作弊',
    '本地化', '语言包', 'bun'
)

# 从注册表项推断主程序 exe
function Get-AppExe {
    param($Reg)
    if ($Reg.DisplayIcon) {
        $ico = ($Reg.DisplayIcon -split ',')[0].Trim('"', ' ')
        if ($ico -like '*.exe' -and (Test-Path -LiteralPath $ico)) { return $ico }
    }
    if ($Reg.InstallLocation -and (Test-Path -LiteralPath $Reg.InstallLocation)) {
        return (Get-ChildItem -LiteralPath $Reg.InstallLocation -Filter '*.exe' -Depth 2 -ErrorAction SilentlyContinue |
                Where-Object { $_.Length -gt 500KB -and $_.Name -notmatch 'unins|setup|install' } |
                Sort-Object Length -Descending | Select-Object -First 1 -ExpandProperty FullName)
    }
    return $null
}

# 判定一个扫描项是否已被现有规则覆盖
function Get-CoverState {
    param($Rules, $Item)
    if ($Item.类别 -eq 'Steam') { return '已覆盖（路径规则）' }

    # 第一优先：有 exe 时按进程名与路径判断（最准）
    if ($Item.Exe) {
        $pn = [System.IO.Path]::GetFileNameWithoutExtension($Item.Exe)
        if ($Rules.IgnoreNames -contains $pn) { return '排除名单（常驻）' }
        if ($Rules.WatchNames -contains $pn) { return '已覆盖' }
        foreach ($d in $Rules.WatchDirs) {
            if ($Item.Exe.StartsWith($d, [System.StringComparison]::OrdinalIgnoreCase)) { return '已覆盖（路径规则）' }
        }
    }

    # 第二优先：注册表拿不到 exe 的软件，用名称反向匹配白名单（忽略空格与结尾版本号）
    $nmNorm = ($Item.名称 -replace '\s', '') -replace '[0-9]+(\.[0-9]+)*$', ''
    foreach ($n in $Rules.WatchNames) {
        $nNorm = $n -replace '\s', ''
        if ($nNorm.Length -ge 4 -and $nmNorm -like "*$nNorm*") { return '已覆盖' }
    }
    foreach ($n in $Rules.IgnoreNames) {
        if ($nmNorm -eq ($n -replace '\s', '')) { return '排除名单（常驻）' }
    }
    return '未覆盖'
}

function Invoke-MachineScan {
    $rules = Get-Rules
    $items = @()

    # A. Steam 库（只处理 ...\steamapps\common 结构，跳过 D:\DaVinci 这类普通目录）
    foreach ($lib in $rules.WatchDirs) {
        if ($lib -notmatch '\\steamapps\\common$') { continue }
        $parent = Split-Path $lib -Parent
        $root   = Split-Path $parent -Parent
        $acfDir = Join-Path $root 'steamapps'
        if (-not (Test-Path -LiteralPath $acfDir)) { continue }
        Get-ChildItem $acfDir -Filter 'appmanifest_*.acf' -ErrorAction SilentlyContinue | ForEach-Object {
            $c = Get-Content $_.FullName -Raw -ErrorAction SilentlyContinue
            if ($c -match '"name"\s+"([^"]+)"') {
                $items += [pscustomobject]@{ 类别 = 'Steam'; 名称 = $matches[1]; Exe = $null }
            }
        }
    }

    # B. 注册表：命中高性能关键词、且不属于组件噪音的软件
    $keys = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    $seen = @{}
    foreach ($k in $keys) {
        Get-ItemProperty $k -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName } | ForEach-Object {
            $name = $_.DisplayName
            if ($seen.ContainsKey($name)) { return }
            foreach ($nk in $NoiseKeywords) { if ($name -like "*$nk*") { return } }
            foreach ($kw in $HighPerfKeywords) {
                if ($name -like "*$kw*") {
                    $seen[$name] = $true
                    $items += [pscustomobject]@{ 类别 = '已装软件'; 名称 = $name; Exe = (Get-AppExe -Reg $_) }
                    break
                }
            }
        }
    }

    # C. 各盘一级目录的大体积 exe（>=100MB）
    #    只收录名字或所在目录命中高性能关键词的，避免把网盘、IDE、安装包算进来
    $drives = (Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Free -ne $null }).Name
    foreach ($d in $drives) {
        $rootPath = "${d}:\"
        Get-ChildItem $rootPath -Directory -ErrorAction SilentlyContinue | ForEach-Object {
            $dir = $_.FullName
            if ($dir -match '\\Windows|\\Program Files|\\ProgramData|\\Users') { return }
            $big = Get-ChildItem -LiteralPath $dir -Filter '*.exe' -Recurse -Depth 3 -ErrorAction SilentlyContinue |
                   Where-Object { $_.Length -ge 100MB -and $_.Name -notmatch 'unins|setup|install' } | Select-Object -First 1
            if ($big) {
                $noiseHit = $false
                foreach ($nk in $NoiseKeywords) { if ($big.Name -like "*$nk*" -or $dir -like "*$nk*") { $noiseHit = $true; break } }
                $keywordHit = $false
                foreach ($kw in $HighPerfKeywords) {
                    if ($big.Name -like "*$kw*" -or $dir -like "*$kw*") { $keywordHit = $true; break }
                }
                if ($keywordHit -and -not $noiseHit) {
                    $items += [pscustomobject]@{ 类别 = '大体积程序'; 名称 = $big.Name; Exe = $big.FullName }
                }
            }
        }
    }

    return $items
}

# ======================================================================
#  动作分发
# ======================================================================

if (-not (Test-Path -LiteralPath $ScriptPath)) {
    Write-Host "找不到主脚本：$ScriptPath" -ForegroundColor Red
    exit 1
}

if ($List) {
    $r = Get-Rules
    Write-Head "当前生效规则（共 $($r.WatchNames.Count) 个进程名 / $($r.WatchDirs.Count) 个路径 / $($r.IgnoreNames.Count) 个排除）"

    Write-Host "`n【基础进程名 $($r.BaseNames.Count) 项】" -ForegroundColor Yellow
    ($r.BaseNames -join '、') | Write-Host

    if ($r.ExtraNames.Count -gt 0) {
        Write-Host "`n【信标追加进程名 $($r.ExtraNames.Count) 项】" -ForegroundColor Green
        ($r.ExtraNames -join '、') | Write-Host
    } else {
        Write-Host "`n【信标追加进程名】暂无" -ForegroundColor DarkGray
    }

    Write-Host "`n【游戏库路径 $($r.WatchDirs.Count) 项】" -ForegroundColor Yellow
    $r.WatchDirs | ForEach-Object { Write-Host "  $_" }

    Write-Host "`n【排除名单 $($r.IgnoreNames.Count) 项（永不触发高性能）】" -ForegroundColor DarkYellow
    ($r.IgnoreNames -join '、') | Write-Host
}

elseif ($Status) {
    Write-Head "当前状态"

    $scheme = (powercfg /getactivescheme) -join ''
    Write-Host "`n电源方案：$scheme" -ForegroundColor Green

    $smi = 'C:\Windows\System32\nvidia-smi.exe'
    if (Test-Path -LiteralPath $smi) {
        $clk = & $smi --query-gpu=clocks.current.graphics,power.draw,utilization.gpu --format=csv,noheader 2>$null
        Write-Host "GPU（核心频率 / 功耗 / 利用率）：$clk"
    }

    $q = schtasks /query /tn $TaskName /fo LIST 2>&1
    if ($q -match 'Access is denied|拒绝访问') {
        Write-Host "计划任务：需要管理员权限才能查询" -ForegroundColor DarkYellow
    } else {
        $st = ($q | Select-String 'Status|状态') -join ' '
        Write-Host "计划任务：$st"
    }

    Write-Host "`n【日志尾部 10 行】" -ForegroundColor Yellow
    if (Test-Path -LiteralPath $LogFile) {
        Get-Content -LiteralPath $LogFile -Tail 10 -Encoding UTF8 | ForEach-Object { Write-Host "  $_" }
    } else {
        Write-Host "  日志尚未生成"
    }
}

elseif ($Scan) {
    Write-Head "全盘自检：正在扫描 Steam 库、注册表、各盘大体积程序"

    $items = Invoke-MachineScan
    $rules = Get-Rules

    $covered = 0; $uncovered = 0
    $report = @()

    foreach ($it in $items) {
        $coverState = Get-CoverState -Rules $rules -Item $it
        if ($coverState -eq '未覆盖') { $uncovered++ } else { $covered++ }
        $report += [pscustomobject]@{ 类别 = $it.类别; 名称 = $it.名称; 状态 = $coverState }
    }

    Write-Host ("扫描命中 {0} 项；已覆盖 {1} 项；疑似未覆盖 {2} 项`n" -f $report.Count, $covered, $uncovered) -ForegroundColor Cyan

    $report | Sort-Object 类别, 名称 | ForEach-Object {
        $color = if ($_.状态 -eq '未覆盖') { 'Yellow' } elseif ($_.状态 -match '已覆盖|排除') { 'DarkGreen' } else { 'Gray' }
        Write-Host ("  [{0,-10}] {1,-42} {2}" -f $_.类别, $_.名称, $_.状态) -ForegroundColor $color
    }

    if ($uncovered -gt 0) {
        Write-Host "`n提示：标黄的项目可用  .\信标.ps1 -Add `"软件名`"  加入白名单。" -ForegroundColor Yellow
    }
}

elseif ($Add) {
    Write-Head "定位软件：$Add"

    $rulesBefore = Get-Rules
    $cands = @(Find-AppCandidates -Keyword $Add)

    if ($cands.Count -eq 0) {
        Write-Host "`n没有找到匹配「$Add」的已安装软件。" -ForegroundColor Red
        Write-Host "可尝试：用更短的关键词，或先确认软件确实已安装。" -ForegroundColor DarkYellow
        exit 1
    }

    Write-Host "`n找到 $($cands.Count) 个候选：" -ForegroundColor Cyan
    $i = 1
    foreach ($c in $cands) {
        $pn = [System.IO.Path]::GetFileNameWithoutExtension($c.Exe)
        Write-Host ("  {0}. [{1}] {2}" -f $i, $c.Source, $c.Name) -ForegroundColor White
        Write-Host ("     exe: {0}" -f $c.Exe) -ForegroundColor DarkGray
        Write-Host ("     进程名: {0}" -f $pn) -ForegroundColor DarkGray
        $i++
    }

    # 取第一个候选（注册表优先，其次开始菜单，最后 Steam）
    $pick = $cands[0]
    $procName = [System.IO.Path]::GetFileNameWithoutExtension($pick.Exe)

    Write-Host "`n采用：$($pick.Name)  ->  进程名 $procName" -ForegroundColor Green

    # 覆盖检查
    $cov = Test-Covered -Rules $rulesBefore -ProcessName $procName -ExePath $pick.Exe
    if ($cov) {
        Write-Host "`n该软件【$cov】，无需再添加。" -ForegroundColor Green
        if ($cov -eq '被排除名单拦截') {
            Write-Host "注意：它在排除名单里，属于常驻服务类，加进去会导致一直高性能。" -ForegroundColor DarkYellow
        }
    } else {
        Write-Host "`n该软件尚未覆盖，开始写入信标..." -ForegroundColor Yellow

        $newNames = @($rulesBefore.ExtraNames)
        if ($newNames -notcontains $procName) { $newNames += $procName }

        $bak = Update-WatchScript -NewNames $newNames -NewDirs $rulesBefore.ExtraDirs
        Write-Host "  [1/3] 已写入追加区，原脚本备份：$bak" -ForegroundColor Green

        $null = Restart-Beacon
        Write-Host "  [2/3] 计划任务已重启" -ForegroundColor Green

        # 若该进程正在运行，立即切高性能
        $running = Get-Process -Name $procName -ErrorAction SilentlyContinue
        if ($running) {
            powercfg /setactive 'fcc219db-36f2-4d69-96a7-6ffedffb4677' | Out-Null
            & 'C:\Windows\System32\nvidia-smi.exe' -rgc 2>&1 | Out-Null
            Write-Host "  [3/3] 检测到该软件正在运行，已立即切换到「游戏性能」+ GPU 解除限频" -ForegroundColor Green
        } else {
            Write-Host "  [3/3] 该软件当前未运行；下次启动后 4 秒内会自动切高性能" -ForegroundColor Green
        }
    }

    # 添加完成后自动跑一次自检，避免遗漏
    Write-Host "`n正在执行全盘自检，查找还有没有漏掉的高性能软件..." -ForegroundColor Cyan
    $items = Invoke-MachineScan
    $rulesAfter = Get-Rules
    $missing = @()
    foreach ($it in $items) {
        if ($it.类别 -eq 'Steam') { continue }
        if ((Get-CoverState -Rules $rulesAfter -Item $it) -eq '未覆盖') { $missing += $it.名称 }
    }
    if ($missing.Count -gt 0) {
        Write-Host ("`n自检发现 {0} 个可能相关但尚未覆盖的程序：" -f $missing.Count) -ForegroundColor Yellow
        $missing | Select-Object -First 15 | ForEach-Object { Write-Host "  · $_" -ForegroundColor DarkYellow }
        if ($missing.Count -gt 15) { Write-Host ("  ... 另外 {0} 项" -f ($missing.Count - 15)) -ForegroundColor DarkGray }
    } else {
        Write-Host "`n自检完成：没有发现遗漏。" -ForegroundColor Green
    }
}

else {
    Write-Host @"
高性能模式信标  v1

  用法：
    .\信标.ps1 -Add "软件名"     定位并添加软件（添加后自动全盘自检）
    .\信标.ps1 -Scan             只做全盘自检
    .\信标.ps1 -List             查看当前全部规则
    .\信标.ps1 -Status           查看当前电源方案与日志

  主脚本：$ScriptPath
  日志：  $LogFile
"@ -ForegroundColor Gray
}