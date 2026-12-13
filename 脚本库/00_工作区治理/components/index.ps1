# components\index.ps1 —— 组件：任务索引的覆盖校验与按月统计（只读）
# 任务表已拆分到 01_任务归档\_索引\YYYY-MM.md；本组件负责核对每个任务夹是否已进索引。
# 由主入口 workspace.ps1 index 调用，也可单独运行。
#   -Verify   报告各月任务夹数、已索引/未索引（默认行为）
#   -Missing  只列出未进索引的任务夹（供手工补录到对应 _索引\YYYY-MM.md）
[CmdletBinding()]
param(
    [switch]$Verify,
    [switch]$Missing
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$OutputEncoding = [Text.Encoding]::UTF8
Import-Module (Join-Path $PSScriptRoot '..\lib\Workspace.psm1') -Force

$tasks = Get-TaskFolders
$idxText = Get-IndexText
$idxDir = Get-WorkspacePath 'indexDir'

$byMonth = $tasks | Group-Object { $_.Name.Substring(0, 7) } | Sort-Object Name
$notIndexed = @($tasks | Where-Object { -not $idxText.Contains($_.Name) })

if ($Missing) {
    if ($notIndexed.Count -eq 0) { Write-Output '全部任务夹均已进索引。'; exit 0 }
    Write-Output ("未进索引的任务夹 {0} 个：" -f $notIndexed.Count)
    foreach ($m in ($notIndexed | Sort-Object Name)) { Write-Output ("  {0}" -f $m.Name) }
    exit 1
}

Write-Output '# 任务索引覆盖校验'
Write-Output ''
Write-Output ("任务夹总数：{0}" -f $tasks.Count)
Write-Output ("索引目录：{0}" -f ($idxDir -replace [regex]::Escape((Get-WorkspaceRoot) + '\'), ''))
Write-Output ''
Write-Output '| 月份 | 任务夹数 | 索引文件 |'
Write-Output '|---|---|---|'
foreach ($g in $byMonth) {
    $f = Join-Path $idxDir ("{0}.md" -f $g.Name)
    $has = if (Test-Path -LiteralPath $f) { '有' } else { '缺' }
    Write-Output ("| {0} | {1} | {2} |" -f $g.Name, $g.Count, $has)
}
Write-Output ''
if ($notIndexed.Count -eq 0) {
    Write-Output '[PASS] 全部任务夹均已进索引。'
    exit 0
} else {
    Write-Output ("[FAIL] {0} 个任务夹未进索引（用 -Missing 查看，补录到对应 _索引\YYYY-MM.md）：" -f $notIndexed.Count)
    foreach ($m in ($notIndexed | Sort-Object Name)) { Write-Output ("  - {0}" -f $m.Name) }
    exit 1
}
