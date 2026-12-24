# workspace.ps1 —— 工作区治理主入口（调度器）
# 一个稳定的总入口，按子命令调用可插拔组件；加新能力=加一个 components\*.ps1 并在此登记。
#
# 用法：
#   pwsh -NoProfile -File 脚本库\00_工作区治理\workspace.ps1 check
#   pwsh -NoProfile -File 脚本库\00_工作区治理\workspace.ps1 check -Scope archive -Task YYYY-MM-DD_任务名
#   pwsh -NoProfile -File 脚本库\00_工作区治理\workspace.ps1 slim [-Apply -Categories deps,build,cache]
#   pwsh -NoProfile -File 脚本库\00_工作区治理\workspace.ps1 index [-Verify|-Missing]
#   pwsh -NoProfile -File 脚本库\00_工作区治理\workspace.ps1 archive -Month 2026-10 [-Apply]
#   pwsh -NoProfile -File 脚本库\00_工作区治理\workspace.ps1 help
[CmdletBinding()]
param(
    [Parameter(Position = 0)][string]$Command = 'help',
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest = @()
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$OutputEncoding = [Text.Encoding]::UTF8

$components = @{
    'check'   = 'check.ps1'
    'slim'    = 'slim.ps1'
    'index'   = 'index.ps1'
    'archive' = 'archive.ps1'
}

if ($Command -in @('help', '-h', '--help', '/?')) {
    Write-Output '工作区治理主入口（组件化）'
    Write-Output ''
    Write-Output '  check    规范只读自检（默认全量；-Scope archive -Task 名 只核本次归档）'
    Write-Output '  slim     膨胀体检（依赖/构建/缓存/临时profile/日志，>阈值任务夹与大文件）'
    Write-Output '  index    任务索引覆盖校验与按月统计'
    Write-Output '  archive  老任务按月打包迁出（默认 dry-run，-Apply 执行）'
    Write-Output ''
    Write-Output '组件源码：脚本库\00_工作区治理\components\；配置：config\workspace.config.json'
    exit 0
}

if (-not $components.ContainsKey($Command)) {
    Write-Output ("未知命令：{0}" -f $Command)
    Write-Output ("可用：{0}" -f (($components.Keys | Sort-Object) -join ', '))
    exit 2
}

# 参数解析与转发统一走共享库（数组 splat 会当位置参数，不能直接转发命名参数）
Import-Module (Join-Path $PSScriptRoot 'lib\Workspace.psm1') -Force

$script = Join-Path $PSScriptRoot ('components\' + $components[$Command])
if (-not (Test-Path -LiteralPath $script)) { Write-Output ("组件缺失：{0}" -f $script); exit 2 }

$params = ConvertTo-ParamHashtable $Rest
& $script @params
exit $LASTEXITCODE
