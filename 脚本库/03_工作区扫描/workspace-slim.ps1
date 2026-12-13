# workspace-slim.ps1 —— 工作区膨胀体检（只读，默认 dry-run）
# 对应 .agents/rules/workspace.md 第 7 节「体积与入库」。
# 扫描 01_任务归档 / 03_备份 / 02_项目代码，列出可清理项与超限任务夹，输出 Markdown/CSV 清单。
# 默认只读不改任何文件；-Apply 仅在显式给出 -Categories 白名单类别时删除，且需 -Confirm:$false 交互确认已跳过。
#
# 用法：
#   pwsh -NoProfile -File 脚本库\03_工作区扫描\workspace-slim.ps1
#   pwsh -NoProfile -File 脚本库\03_工作区扫描\workspace-slim.ps1 -Csv slim.csv
#   # 谨慎：仅清理白名单可重建类别（deps/build/cache/logs/tmpprofile）
#   pwsh -NoProfile -File 脚本库\03_工作区扫描\workspace-slim.ps1 -Apply -Categories deps,build,cache
#
# 注意：不递归 03_备份 内的 Junction（archived-cleanup-20261115\node_modules 指向活体依赖）。

[CmdletBinding()]
param(
    [string]$Csv = '',
    [switch]$Apply,
    [string[]]$Categories = @(),
    [int]$BigTaskMB = 200,
    [int]$BigFileMB = 10
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$OutputEncoding = [Text.Encoding]::UTF8

# 仓库根由脚本位置推导（脚本库\03_工作区扫描\ -> 上两级）
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$archive = Join-Path $root '01_任务归档'
$backup = Join-Path $root '03_备份'
$projects = Join-Path $root '02_项目代码'

# 可清理类别定义（目录名/文件名 -> 类别）
$catRules = @(
    @{ Cat = 'deps';       Names = @('node_modules', '.venv', 'venv', '__pycache__', 'site-packages') },
    @{ Cat = 'build';      Names = @('bin', 'obj', 'dist', 'build', 'target', '.next', '.nuxt') },
    @{ Cat = 'cache';      Names = @('Cache', 'GPUCache', 'Code Cache', 'DawnWebGPUCache', 'DawnGraphiteCache', '.pnpm-store', '.cache') },
    @{ Cat = 'tmpprofile'; Pattern = 'verify-profile-*' },
    @{ Cat = 'logs';       Pattern = '*.log' }
)
$applyable = @('deps', 'build', 'cache', 'tmpprofile', 'logs')

# 活体/禁区保护：这些路径下的任何东西都不允许被 -Apply 删除（见 01_任务归档\README.md 活体依赖表）
$protected = @(
    '01_任务归档\2026-10-10_桌面核心脚本',           # WindowCenter watch.py
    '01_任务归档\2026-11-25_电源按钮锁死休眠',          # 硬编码 $root 的 48 脚本 + 未知写入者 log
    '01_任务归档\2026-11-27_瑞克莫蒂S01视频讲解准备\05_第一集精讲',  # CapCut 活体素材
    '02_项目代码\dsh-preset-switcher',                  # DSH link: 引用
    '03_备份\archived-cleanup-20261115'                 # Junction 指向活体依赖
)
function Test-Protected([string]$p) {
    $rel = $p -replace [regex]::Escape($root + '\'), ''
    foreach ($pr in $protected) { if ($rel -eq $pr -or $rel.StartsWith($pr + '\')) { return $true } }
    return $false
}

function Get-DirSizeMB([string]$p) {
    if (-not (Test-Path -LiteralPath $p)) { return 0 }
    $s = (Get-ChildItem -LiteralPath $p -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    return [math]::Round($s / 1MB, 2)
}

$findings = New-Object System.Collections.Generic.List[object]
function Add-Finding($cat, $path, $mb, $note) {
    $findings.Add([pscustomobject]@{ Category = $cat; SizeMB = $mb; Path = $path; Note = $note })
}

# ---------- 1. 各目录内可清理项 ----------
foreach ($base in @($archive, $backup, $projects)) {
    if (-not (Test-Path -LiteralPath $base)) { continue }
    foreach ($rule in $catRules) {
        if ($rule.Names) {
            foreach ($n in $rule.Names) {
                Get-ChildItem -LiteralPath $base -Recurse -Directory -Force -ErrorAction SilentlyContinue |
                    Where-Object { $_.Name -eq $n -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } |
                    ForEach-Object {
                        $mb = Get-DirSizeMB $_.FullName
                        if ($mb -ge 1) { Add-Finding $rule.Cat $_.FullName $mb ("目录名={0}" -f $n) }
                    }
            }
        }
        if ($rule.Pattern) {
            Get-ChildItem -LiteralPath $base -Recurse -Force -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -like $rule.Pattern -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } |
                ForEach-Object {
                    $mb = if ($_.PSIsContainer) { Get-DirSizeMB $_.FullName } else { [math]::Round($_.Length / 1MB, 2) }
                    if ($mb -ge 0.5) { Add-Finding $rule.Cat $_.FullName $mb ("匹配={0}" -f $rule.Pattern) }
                }
        }
    }
}

# ---------- 2. 超限任务夹 / 大文件 ----------
$bigTasks = @()
foreach ($t in Get-ChildItem -LiteralPath $archive -Directory -ErrorAction SilentlyContinue) {
    $mb = Get-DirSizeMB $t.FullName
    if ($mb -gt $BigTaskMB) { $bigTasks += [pscustomobject]@{ Name = $t.Name; SizeMB = $mb } }
}
$bigFiles = @(Get-ChildItem -LiteralPath $archive, $backup -Recurse -File -Force -ErrorAction SilentlyContinue |
    Where-Object { $_.Length -gt ($BigFileMB * 1MB) } |
    Sort-Object Length -Descending |
    Select-Object -First 40 |
    ForEach-Object { [pscustomobject]@{ SizeMB = [math]::Round($_.Length / 1MB, 1); Path = $_.FullName } })

# ---------- 输出 ----------
$totalClean = ($findings | Measure-Object SizeMB -Sum).Sum
if (-not $totalClean) { $totalClean = 0 }

Write-Output '# 工作区膨胀体检报告'
Write-Output ''
Write-Output ("生成时间：{0}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
Write-Output ("仓库根：{0}" -f $root)
Write-Output ''
Write-Output '## 一、可清理项（依赖/构建/缓存/临时profile/日志）'
Write-Output ''
if ($findings.Count -eq 0) {
    Write-Output '未发现可清理项。'
} else {
    Write-Output ("合计约 **{0} MB** / {1} 项：" -f [math]::Round($totalClean, 1), $findings.Count)
    Write-Output ''
    Write-Output '| 类别 | 体积MB | 路径 | 备注 |'
    Write-Output '|---|---|---|---|'
    foreach ($f in ($findings | Sort-Object SizeMB -Descending)) {
        Write-Output ("| {0} | {1} | {2} | {3} |" -f $f.Category, $f.SizeMB, ($f.Path -replace [regex]::Escape($root + '\'), ''), $f.Note)
    }
}
Write-Output ''
Write-Output ("## 二、超限任务夹（>{0} MB）" -f $BigTaskMB)
Write-Output ''
if ($bigTasks.Count -eq 0) { Write-Output '无。' }
else {
    Write-Output '| 任务夹 | 体积MB | 建议 |'
    Write-Output '|---|---|---|'
    foreach ($t in ($bigTasks | Sort-Object SizeMB -Descending)) {
        Write-Output ("| {0} | {1} | 按 workspace.md 第7节把大素材/成品移 H:\_归档\，原位置留已移出说明.md |" -f $t.Name, $t.SizeMB)
    }
}
Write-Output ''
Write-Output ("## 三、大文件（>{0} MB，前 40）" -f $BigFileMB)
Write-Output ''
if ($bigFiles.Count -eq 0) { Write-Output '无。' }
else {
    Write-Output '| 体积MB | 路径 |'
    Write-Output '|---|---|'
    foreach ($f in $bigFiles) { Write-Output ("| {0} | {1} |" -f $f.SizeMB, ($f.Path -replace [regex]::Escape($root + '\'), '')) }
}

if ($Csv) {
    $findings | Sort-Object SizeMB -Descending |
        Select-Object Category, SizeMB, @{n = 'Path'; e = { $_.Path -replace [regex]::Escape($root + '\'), '' } }, Note |
        Export-Csv -LiteralPath $Csv -NoTypeInformation -Encoding UTF8
    Write-Output ''
    Write-Output ("已导出 CSV：{0}" -f $Csv)
}

# ---------- Apply（仅白名单类别） ----------
if ($Apply) {
    $cats = @($Categories | Where-Object { $applyable -contains $_ })
    if ($cats.Count -eq 0) {
        Write-Output ''
        Write-Output ("[跳过删除] -Apply 需要 -Categories，且只接受：{0}" -f ($applyable -join ','))
    } else {
        Write-Output ''
        Write-Output ("## 执行删除（类别：{0}）" -f ($cats -join ','))
        $targets = @($findings | Where-Object { $cats -contains $_.Category })
        foreach ($t in $targets) {
            if (Test-Protected $t.Path) { Write-Output ("  跳过(活体保护) {0}" -f ($t.Path -replace [regex]::Escape($root + '\'), '')); continue }
            try {
                Remove-Item -LiteralPath $t.Path -Recurse -Force -ErrorAction Stop
                Write-Output ("  已删 {0} MB  {1}" -f $t.SizeMB, ($t.Path -replace [regex]::Escape($root + '\'), ''))
            } catch {
                Write-Output ("  失败 {0}  {1}" -f ($t.Path -replace [regex]::Escape($root + '\'), ''), $_.Exception.Message)
            }
        }
    }
}
