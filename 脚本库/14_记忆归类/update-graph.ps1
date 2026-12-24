# update-graph.ps1 —— 记忆归类图谱（graphify）增量更新
# 用法：
#   pwsh -NoProfile -File 脚本库\14_记忆归类\update-graph.ps1 -Scope code|docs|all|memory|archive [-Full]
#   归档收尾：-Scope archive -Task YYYY-MM-DD_任务名（只增量处理该任务主报告，无变化跳过）
# 说明：
#   - code    只做代码层（本地 AST，0 token）
#   - docs    文档语义抽取（走本机 magpie 网关，Anthropic 兼容；增量只处理变更文件）
#   - all     先 code 后 docs
#   - archive 只增量更新指定归档任务的主报告并重新 merge；无变化直接跳过，不扫根域文档
#            归档默认用快速模型、--no-cluster（不重聚类），可用 -ArchiveModel 覆盖
#   - memory  把工作区外的 memory 目录单独建图
#   每次运行最后都把 root 图 + 归档子图 + memory 子图合并成 graphify-out\merged-graph.json（全量图）。
#   ⚠ 归档实体在 G:\数据库\AI归档（工作区内的 01_任务归档 只是 Junction，graphify 不跟随 Junction，
#     所以归档必须单独扫描成 archive 子图再 merge）。
# 工作区外路径（均可用参数覆盖）：graphify 可执行文件 D:\uv\bin\graphify.exe；
#   memory 目录默认取环境变量 CLAUDE_COWORK_MEMORY_PATH_OVERRIDE，否则 E:\cc-haha\projects\g--airenwu\memory；
#   归档目录默认 G:\数据库\AI归档。
[CmdletBinding()]
param(
    [ValidateSet('code', 'docs', 'all', 'memory', 'archive')][string]$Scope = 'all',
    [switch]$Full,
    [string]$GraphifyExe = 'D:\uv\bin\graphify.exe',
    [string]$MemoryDir = '',
    [string]$ArchiveDir = 'G:\数据库\AI归档',
    [string]$Task = '',
    [string]$Model = 'group/domestic-mix',
    [string]$ArchiveModel = 'auto/deepseek-v4.1-flash',
    [int]$MaxConcurrency = 16,
    [int]$ArchiveApiTimeoutSec = 120,
    [int]$TokenBudget = 0
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$OutputEncoding = [Text.Encoding]::UTF8

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$outDir = Join-Path $repoRoot 'graphify-out'
$graphJson = Join-Path $outDir 'graph.json'
$archOut = Join-Path $outDir 'archive-out'
$archGraph = Join-Path $archOut 'graphify-out\graph.json'
$memOut = Join-Path $outDir 'memory'
$memGraph = Join-Path $memOut 'graphify-out\graph.json'
$merged = Join-Path $outDir 'merged-graph.json'

if (-not (Test-Path -LiteralPath $GraphifyExe)) {
    $cmd = Get-Command graphify -ErrorAction SilentlyContinue
    if (-not $cmd) { Write-Output ("找不到 graphify：{0}" -f $GraphifyExe); exit 2 }
    $GraphifyExe = $cmd.Source
}
if (-not $MemoryDir) {
    if ($env:CLAUDE_COWORK_MEMORY_PATH_OVERRIDE) { $MemoryDir = $env:CLAUDE_COWORK_MEMORY_PATH_OVERRIDE }
    else { $MemoryDir = 'E:\cc-haha\projects\g--airenwu\memory' }
}

# 文档语义抽取走本机 magpie 网关：ANTHROPIC_API_KEY 用网关 token，关 prompt cache 与查询日志
if ($env:ANTHROPIC_AUTH_TOKEN) { $env:ANTHROPIC_API_KEY = $env:ANTHROPIC_AUTH_TOKEN }
$env:GRAPHIFY_CLAUDE_PROMPT_CACHE = '0'
$env:GRAPHIFY_QUERY_LOG_DISABLE = '1'

function Invoke-Graphify([string[]]$GraphifyArgs, [string]$WorkDir) {
    Push-Location -LiteralPath $WorkDir
    try {
        & $GraphifyExe @GraphifyArgs
        if ($LASTEXITCODE -ne 0) { throw ("graphify 退出码 {0}" -f $LASTEXITCODE) }
    }
    finally { Pop-Location }
}

function Update-MergedGraph {
    $inputs = @($graphJson)
    if (Test-Path -LiteralPath $archGraph) { $inputs += $archGraph }
    if (Test-Path -LiteralPath $memGraph) { $inputs += $memGraph }
    if ($inputs.Count -ge 2) {
        Invoke-Graphify (@('merge-graphs') + $inputs + @('--out', $merged)) $repoRoot
    }
    else { Write-Output '仅 root 图，无子图可合并' }
}

function Update-MergedReport {
    if (-not (Test-Path -LiteralPath $merged)) { return }
    $reportScript = Join-Path $PSScriptRoot 'refresh-graph-report.py'
    if (-not (Test-Path -LiteralPath $reportScript -PathType Leaf)) { Write-Output '缺少 refresh-graph-report.py，跳过报告刷新'; return }
    $py = @('D:\uv\tools\graphifyy\Scripts\python.exe',
        'C:\Users\Admin\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe') |
        Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (-not $py) { Write-Output '找不到 Python，跳过报告刷新'; return }
    $costs = @()
    foreach ($c in @((Join-Path $outDir 'cost.json'), (Join-Path $archOut 'graphify-out\cost.json'))) {
        if (Test-Path -LiteralPath $c -PathType Leaf) { $costs += $c }
    }
    $reportArgs = @('-X', 'utf8', $reportScript, $merged, $repoRoot,
        (Join-Path $outDir 'GRAPH_REPORT.md'), (Join-Path $outDir '.graphify_labels.json')) + $costs
    try {
        & $py @reportArgs
        if ($LASTEXITCODE -ne 0) { throw ("报告脚本退出码 {0}" -f $LASTEXITCODE) }
        Invoke-Graphify @('export', 'html', '--graph', $merged, '--labels', (Join-Path $outDir '.graphify_labels.json'), '--node-limit', '8000') $repoRoot
    }
    catch { Write-Output ("报告刷新失败（不阻塞图谱更新）：{0}" -f $_.Exception.Message) }
}

if ($Scope -eq 'archive') {
    if (-not $Task) { Write-Output '归档增量需要 -Task YYYY-MM-DD_任务名；未指定则不执行（避免全量扫描）。'; exit 2 }
    if ($Task -notmatch '^\d{4}-\d{2}-\d{2}_[^\s_][^\s\\/:*?"<>|]*$') { Write-Output ("任务夹名不合规：{0}" -f $Task); exit 2 }
    $taskDir = Join-Path $ArchiveDir $Task
    $reportDir = Join-Path $taskDir '01_报告'
    if (-not (Test-Path -LiteralPath $reportDir -PathType Container)) { Write-Output ("找不到任务报告目录：{0}" -f $reportDir); exit 2 }
    $report = $null
    $preferred = Join-Path $reportDir ($Task + '.md')
    if (Test-Path -LiteralPath $preferred -PathType Leaf) { $report = Get-Item -LiteralPath $preferred }
    else {
        $reports = @(Get-ChildItem -LiteralPath $reportDir -Filter '*.md' -File -ErrorAction SilentlyContinue)
        if ($reports.Count -eq 1) { $report = $reports[0] }
    }
    if (-not $report) { Write-Output ("无法唯一确认主报告：{0}" -f $reportDir); exit 2 }
    if (-not (Test-Path -LiteralPath $archGraph) -or -not (Test-Path -LiteralPath $merged)) {
        Write-Output '归档图谱或全量图不存在，跳过图谱增量（不自动全量重建）。'
        exit 0
    }

    $archManifest = Join-Path $archOut 'graphify-out\manifest.json'
    $ignoreFile = Join-Path $ArchiveDir '.graphifyignore'
    $scopeChanged = (Test-Path -LiteralPath $ignoreFile -PathType Leaf) -and
        ((Get-Item -LiteralPath $ignoreFile).LastWriteTimeUtc -gt (Get-Item -LiteralPath $archGraph).LastWriteTimeUtc)
    if (-not $scopeChanged -and (Test-Path -LiteralPath $archManifest -PathType Leaf)) {
        try {
            $manifest = Get-Content -LiteralPath $archManifest -Raw -Encoding UTF8 | ConvertFrom-Json -AsHashtable
            $rel = $report.FullName.Substring((Resolve-Path -LiteralPath $ArchiveDir).Path.Length + 1).Replace('\', '/')
            $entry = $manifest[$rel]
            if ($entry -and $entry.semantic_hash) {
                # semantic_hash 是内容 MD5；比 mtime 更可靠，能识别“内容变了但 mtime 没变”。
                $diskHash = (Get-FileHash -LiteralPath $report.FullName -Algorithm MD5).Hash.ToLowerInvariant()
                if ([string]$entry.semantic_hash -eq $diskHash) {
                    Write-Output ("归档报告未变化，跳过图谱增量（0 token）：{0}" -f $rel)
                    exit 0
                }
            }
        }
        catch { Write-Output ("读取归档 manifest 失败，继续按增量尝试：{0}" -f $_.Exception.Message) }
    }
    if ($scopeChanged) { Write-Output '归档图谱范围配置有变化，按增量重新扫描并清理范围外节点。' }

    try {
        # 只扫归档根，graphify 自己按 manifest 仅抽取新增/变更报告；不跑根域文档抽取。
        # --no-cluster：归档收尾只增量写图，不重新聚类整张图（聚类留给整理/明确更新）。
        $archArgs = @('extract', $ArchiveDir, '--no-gitignore', '--backend', 'claude', '--model', $ArchiveModel, '--max-concurrency', $MaxConcurrency, '--api-timeout', $ArchiveApiTimeoutSec, '--allow-partial', '--no-cluster', '--out', $archOut)
        Invoke-Graphify $archArgs $repoRoot
        Update-MergedGraph
        Update-MergedReport
        Write-Output ("归档图谱增量完成：{0}（全量：{1}）" -f $archGraph, $merged)
        exit 0
    }
    catch {
        Write-Output ("归档图谱增量失败（不阻塞归档）：{0}" -f $_.Exception.Message)
        exit 1
    }
}

$needFull = $Full -or (-not (Test-Path -LiteralPath $graphJson))

if ($Scope -in @('code', 'all')) {
    if ($needFull) {
        Invoke-Graphify @('extract', '.', '--code-only', '--no-gitignore') $repoRoot
    }
    else {
        Invoke-Graphify @('update', '.') $repoRoot
    }
}

if ($Scope -in @('docs', 'all')) {
    $docArgs = @('extract', '.', '--no-gitignore', '--backend', 'claude', '--model', $Model, '--max-concurrency', $MaxConcurrency, '--allow-partial')
    if ($TokenBudget -gt 0) { $docArgs += @('--token-budget', $TokenBudget) }
    Invoke-Graphify $docArgs $repoRoot

    # 归档子图：G:\数据库\AI归档（graphify 不跟随 Junction，必须单独扫描）
    if (Test-Path -LiteralPath $ArchiveDir) {
        $archArgs = @('extract', $ArchiveDir, '--no-gitignore', '--backend', 'claude', '--model', $ArchiveModel, '--max-concurrency', $MaxConcurrency, '--api-timeout', $ArchiveApiTimeoutSec, '--allow-partial', '--out', $archOut)
        if ($TokenBudget -gt 0) { $archArgs += @('--token-budget', $TokenBudget) }
        Invoke-Graphify $archArgs $repoRoot
    }
    else { Write-Output ("归档目录不存在：{0}（跳过 archive 子图）" -f $ArchiveDir) }
}

if ($Scope -eq 'memory') {
    if (-not (Test-Path -LiteralPath $MemoryDir)) { Write-Output ("memory 目录不存在：{0}" -f $MemoryDir); exit 2 }
    $memArgs = @('extract', $MemoryDir, '--out', $memOut, '--no-gitignore', '--backend', 'claude', '--model', $Model, '--max-concurrency', $MaxConcurrency)
    Invoke-Graphify $memArgs $repoRoot
}

Update-MergedGraph
Update-MergedReport

Write-Output ("图谱更新完成：{0}（全量：{1}）" -f $graphJson, $merged)
exit 0
