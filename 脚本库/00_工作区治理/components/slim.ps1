# components\slim.ps1 —— 组件：工作区膨胀体检（只读，默认 dry-run）
# 扫描 01_任务归档 / 03_备份 / 02_项目代码，列出可清理项与超限任务夹，输出 Markdown/CSV。
# -Apply 仅在显式给出 -Categories 白名单类别时删除，并跳过活体保护路径。
# 由主入口 workspace.ps1 slim 调用，也可单独运行。
[CmdletBinding()]
param(
    [string]$Csv = '',
    [switch]$Apply,
    [string[]]$Categories = @(),
    [int]$BigTaskMB = 0,
    [int]$BigFileMB = 0
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$OutputEncoding = [Text.Encoding]::UTF8
Import-Module (Join-Path $PSScriptRoot '..\lib\Workspace.psm1') -Force

$root = Get-WorkspaceRoot
$cfg = Get-WorkspaceConfig
if ($BigTaskMB -le 0) { $BigTaskMB = $cfg.thresholds.bigTaskMB }
if ($BigFileMB -le 0) { $BigFileMB = $cfg.thresholds.bigFileMB }
$archive = Get-WorkspacePath 'archive'
$backup = Get-WorkspacePath 'backup'
$projects = Get-WorkspacePath 'projects'

# 可清理类别来自配置
$catRules = @()
foreach ($cat in $cfg.cleanableCategories.PSObject.Properties) {
    $patterns = @($cat.Value)
    $catRules += [pscustomobject]@{ Cat = $cat.Name; Patterns = $patterns }
}
$applyable = @($catRules | ForEach-Object { $_.Cat })

$findings = New-Object System.Collections.Generic.List[object]
function Add-Finding($cat, $path, $mb, $note) {
    $findings.Add([pscustomobject]@{ Category = $cat; SizeMB = $mb; Path = $path; Note = $note })
}

# ---------- 1. 各目录内可清理项 ----------
foreach ($base in @($archive, $backup, $projects)) {
    if (-not (Test-Path -LiteralPath $base)) { continue }
    foreach ($rule in $catRules) {
        foreach ($pat in $rule.Patterns) {
            $isWildcard = $pat -match '[\*\?]'
            $found = if ($isWildcard) {
                Get-ChildItem -LiteralPath $base -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -like $pat }
            } else {
                Get-ChildItem -LiteralPath $base -Recurse -Directory -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $pat }
            }
            foreach ($item in $found) {
                if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
                $mb = if ($item.PSIsContainer) { Get-DirSizeMB $item.FullName } else { [math]::Round($item.Length / 1MB, 2) }
                if ($mb -ge 0.5) { Add-Finding $rule.Cat $item.FullName $mb ("匹配={0}" -f $pat) }
            }
        }
    }
}

# ---------- 2. 超限任务夹 / 大文件 ----------
$bigTasks = @()
foreach ($t in (Get-TaskFolders)) {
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
$rel = { param($p) $p -replace [regex]::Escape($root + '\'), '' }

Write-Output '# 工作区膨胀体检报告'
Write-Output ''
Write-Output ("生成时间：{0}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
Write-Output ''
Write-Output '## 一、可清理项（依赖/构建/缓存/临时profile/日志）'
Write-Output ''
if ($findings.Count -eq 0) { Write-Output '未发现可清理项。' }
else {
    Write-Output ("合计约 **{0} MB** / {1} 项：" -f [math]::Round($totalClean, 1), $findings.Count)
    Write-Output ''
    Write-Output '| 类别 | 体积MB | 路径 | 备注 |'
    Write-Output '|---|---|---|---|'
    foreach ($f in ($findings | Sort-Object SizeMB -Descending)) { Write-Output ("| {0} | {1} | {2} | {3} |" -f $f.Category, $f.SizeMB, (& $rel $f.Path), $f.Note) }
}
Write-Output ''
Write-Output ("## 二、超限任务夹（>{0} MB）" -f $BigTaskMB)
Write-Output ''
if ($bigTasks.Count -eq 0) { Write-Output '无。' }
else {
    Write-Output '| 任务夹 | 体积MB | 建议 |'
    Write-Output '|---|---|---|'
    foreach ($t in ($bigTasks | Sort-Object SizeMB -Descending)) { Write-Output ("| {0} | {1} | 按 workspace.md 第7节把大素材/成品移 H:\_归档\，原位置留已移出说明.md |" -f $t.Name, $t.SizeMB) }
}
Write-Output ''
Write-Output ("## 三、大文件（>{0} MB，前 40）" -f $BigFileMB)
Write-Output ''
if ($bigFiles.Count -eq 0) { Write-Output '无。' }
else {
    Write-Output '| 体积MB | 路径 |'
    Write-Output '|---|---|'
    foreach ($f in $bigFiles) { Write-Output ("| {0} | {1} |" -f $f.SizeMB, (& $rel $f.Path)) }
}

if ($Csv) {
    $findings | Sort-Object SizeMB -Descending |
        Select-Object Category, SizeMB, @{n = 'Path'; e = { $_.Path -replace [regex]::Escape($root + '\'), '' } }, Note |
        Export-Csv -LiteralPath $Csv -NoTypeInformation -Encoding UTF8
    Write-Output ''
    Write-Output ("已导出 CSV：{0}" -f $Csv)
}

if ($Apply) {
    $cats = @($Categories | Where-Object { $applyable -contains $_ })
    if ($cats.Count -eq 0) { Write-Output ''; Write-Output ("[跳过删除] -Apply 需要 -Categories，且只接受：{0}" -f ($applyable -join ',')) }
    else {
        Write-Output ''
        Write-Output ("## 执行删除（类别：{0}）" -f ($cats -join ','))
        foreach ($t in @($findings | Where-Object { $cats -contains $_.Category })) {
            if (Test-ProtectedPath $t.Path) { Write-Output ("  跳过(活体保护) {0}" -f (& $rel $t.Path)); continue }
            try { Remove-Item -LiteralPath $t.Path -Recurse -Force -ErrorAction Stop; Write-Output ("  已删 {0} MB  {1}" -f $t.SizeMB, (& $rel $t.Path)) }
            catch { Write-Output ("  失败 {0}  {1}" -f (& $rel $t.Path), $_.Exception.Message) }
        }
    }
}
