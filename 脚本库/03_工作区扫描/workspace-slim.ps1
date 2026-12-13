# workspace-slim.ps1 —— 兼容入口（薄封装）
# 实际逻辑已迁到框架：脚本库\00_工作区治理\components\slim.ps1（单一真源）。
# 保留本文件是为了不打断既有引用（workspace.md 第 7 节 / 根 README）。
# 推荐直接用主入口：pwsh -NoProfile -File 脚本库\00_工作区治理\workspace.ps1 slim
[CmdletBinding()]
param(
    [string]$Csv = '',
    [switch]$Apply,
    [string[]]$Categories = @(),
    [int]$BigTaskMB = 0,
    [int]$BigFileMB = 0
)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\00_工作区治理\lib\Workspace.psm1') -Force
$target = Join-Path $PSScriptRoot '..\00_工作区治理\components\slim.ps1'
if (-not (Test-Path -LiteralPath $target)) { Write-Output ("框架组件缺失：{0}" -f $target); exit 2 }
$p = @{}
if ($PSBoundParameters.ContainsKey('Csv')) { $p.Csv = $Csv }
if ($Apply) { $p.Apply = $true }
if ($Categories.Count -gt 0) { $p.Categories = $Categories }
if ($PSBoundParameters.ContainsKey('BigTaskMB')) { $p.BigTaskMB = $BigTaskMB }
if ($PSBoundParameters.ContainsKey('BigFileMB')) { $p.BigFileMB = $BigFileMB }
& $target @p
exit $LASTEXITCODE
