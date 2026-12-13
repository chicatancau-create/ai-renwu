# components\archive.ps1 —— 组件：老任务按月打包迁出（默认 dry-run）
# 把指定月份的任务夹打包成 <YYYY-MM>_任务归档.zip 放到 H 盘历史任务归档区，校验后移除原夹。
# 活体保护路径（config.protected）与 -Exclude 指定夹不打包。
# 由主入口 workspace.ps1 archive 调用，也可单独运行。
#   -Month 2026-10            列出该月将被打包的任务夹与体积（dry-run）
#   -Month 2026-10 -Apply     真正打包→解压校验→移除原夹
#   -EndDay 15                        只收 1~15 号（上旬）；不传则用 config.archive.monthEndDay，再无则全月
#   -Exclude '2026-10-10_桌面核心脚本'  额外排除
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Month,
    [switch]$Apply,
    [int]$EndDay = 0,
    [string[]]$Exclude = @()
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$OutputEncoding = [Text.Encoding]::UTF8
Import-Module (Join-Path $PSScriptRoot '..\lib\Workspace.psm1') -Force

if ($Month -notmatch '^\d{4}-\d{2}$') { throw "-Month 需为 YYYY-MM，收到：$Month" }

# 日号范围：显式 -EndDay 优先；否则看配置 archive.monthEndDay（如 2026-11=15）；再无则全月
$cfg = Get-WorkspaceConfig
if ($EndDay -le 0 -and $cfg.archive -and $cfg.archive.monthEndDay -and $cfg.archive.monthEndDay.$Month) {
    $EndDay = [int]$cfg.archive.monthEndDay.$Month
}
$all = @(Get-TaskFolders | Where-Object {
        $_.Name -like "$Month-*" -and ($EndDay -le 0 -or [int]$_.Name.Substring(8, 2) -le $EndDay)
    } | Sort-Object Name)
if ($all.Count -eq 0) { Write-Output ("没有 {0}（1~{1} 号）的任务夹。" -f $Month, $(if ($EndDay -gt 0) { $EndDay } else { '月底' })); exit 0 }

$packList = @()
$skipped = @()
foreach ($t in $all) {
    if ((Test-ProtectedPath $t.FullName) -or ($Exclude -contains $t.Name)) { $skipped += $t; continue }
    $packList += $t
}

$totalMB = 0
Write-Output ("== {0} 归档计划（{1}）==" -f $Month, ($(if ($Apply) { 'APPLY' } else { 'DRY-RUN' })))
Write-Output ''
Write-Output ("将打包 {0} 个任务夹：" -f $packList.Count)
foreach ($t in $packList) { $mb = Get-DirSizeMB $t.FullName; $totalMB += $mb; Write-Output ("  {0,-46} {1,8} MB" -f $t.Name, $mb) }
Write-Output ("合计约 {0} MB" -f [math]::Round($totalMB, 1))
if ($skipped.Count -gt 0) {
    Write-Output ''
    Write-Output ("跳过 {0} 个（活体保护/显式排除）：" -f $skipped.Count)
    foreach ($t in $skipped) { Write-Output ("  {0}" -f $t.Name) }
}
if ($packList.Count -eq 0) { Write-Output ''; Write-Output '没有可打包的任务夹。'; exit 0 }
if (-not $Apply) { Write-Output ''; Write-Output 'DRY-RUN：加 -Apply 才会真正打包并移除原夹。'; exit 0 }

# ---- Apply ----
$packDir = Get-ExternalPath 'monthlyPackDir'
if (-not (Test-Path -LiteralPath $packDir)) { New-Item -ItemType Directory -Path $packDir -Force | Out-Null }
$zip = Join-Path $packDir ("{0}_任务归档.zip" -f $Month)
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }

$tmp = Join-Path $env:TEMP ('pack_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp -Force | Out-Null
foreach ($t in $packList) { Copy-Item -LiteralPath $t.FullName -Destination $tmp -Recurse -Force }
Compress-Archive -Path (Join-Path $tmp '*') -DestinationPath $zip -CompressionLevel Optimal -Force
Remove-Item -LiteralPath $tmp -Recurse -Force

# 解压校验：文件数与顶层夹数一致才删源
$v = Join-Path $env:TEMP ('verify_' + [guid]::NewGuid().ToString('N'))
Expand-Archive -LiteralPath $zip -DestinationPath $v -Force
$srcCount = (Get-ChildItem -LiteralPath $packList.FullName -Recurse -Force -File | Measure-Object).Count
$dstCount = (Get-ChildItem -LiteralPath $v -Recurse -Force -File | Measure-Object).Count
$dstTop = (Get-ChildItem -LiteralPath $v -Directory).Count
Remove-Item -LiteralPath $v -Recurse -Force
Write-Output ''
Write-Output ("zip: {0}（{1} MB）" -f $zip, [math]::Round((Get-Item -LiteralPath $zip).Length / 1MB, 2))
Write-Output ("校验：源文件 {0} / 解压文件 {1} / 解压顶层夹 {2}（应等于 {3}）" -f $srcCount, $dstCount, $dstTop, $packList.Count)
if ($srcCount -eq $dstCount -and $dstTop -eq $packList.Count) {
    foreach ($t in $packList) { Remove-Item -LiteralPath $t.FullName -Recurse -Force; Write-Output ("  已移除 {0}" -f $t.Name) }
    Write-Output '打包完成。请在 01_任务归档\_索引\<YYYY-MM>.md 保留任务名与 zip 名映射。'
} else {
    Write-Output '校验失败，保留原夹，未删除。'
    exit 1
}
