# check-graph.ps1 —— 记忆归类图谱体检（只读）
# 用法：pwsh -NoProfile -File 脚本库\14_记忆归类\check-graph.ps1
# 输出：根图 / 归档子图 / 记忆子图 / 全量合并图 是否存在、节点数、边数、社区数、文件大小、是否过期。
[CmdletBinding()]
param(
    [string]$PythonExe = '',
    [string]$ArchiveDir = 'G:\数据库\AI归档'
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$OutputEncoding = [Text.Encoding]::UTF8

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$outDir = Join-Path $repoRoot 'graphify-out'
$archOut = Join-Path $outDir 'archive-out'
$graphJson = Join-Path $outDir 'graph.json'
$mergedJson = Join-Path $outDir 'merged-graph.json'
$archGraph = Join-Path $outDir 'archive-out\graphify-out\graph.json'
$memGraph = Join-Path $outDir 'memory\graphify-out\graph.json'
$reportMd = Join-Path $outDir 'GRAPH_REPORT.md'
$html = Join-Path $outDir 'graph.html'

if (-not (Test-Path -LiteralPath $graphJson)) { Write-Output '图谱不存在：请先跑 update-graph.ps1 -Scope all'; exit 1 }

# Python：优先参数，其次 graphify 自带环境，再次 DSH 正主
$candidates = @(
    $PythonExe,
    'D:\uv\tools\graphifyy\Scripts\python.exe',
    'C:\Users\Admin\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe'
) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }
$py = $candidates | Select-Object -First 1
if (-not $py) { Write-Output '找不到可用 Python 解释器'; exit 2 }

$code = @'
import json, os, sys
for label, g in [("根图", sys.argv[1]), ("全量合并图", sys.argv[2]), ("归档子图", sys.argv[3]), ("记忆子图", sys.argv[4])]:
    if not os.path.isfile(g):
        print("%s: （不存在）%s" % (label, g)); continue
    d = json.load(open(g, encoding="utf-8"))
    nodes = d.get("nodes", [])
    edges = d.get("edges") or d.get("links") or []
    s = set()
    for n in nodes:
        c = n.get("community")
        if c is not None:
            s.add(str(c))
    print("%s: %d 节点 | %d 边 | %d 社区 | %.1f MB" % (label, len(nodes), len(edges), len(s), os.path.getsize(g) / 1048576))
'@
& $py -X utf8 -c $code $graphJson $mergedJson $archGraph $memGraph

foreach ($f in @($reportMd, $html)) {
    if (Test-Path -LiteralPath $f) { Write-Output ("存在: {0} ({1:N0} 字节)" -f (Split-Path $f -Leaf), (Get-Item -LiteralPath $f).Length) }
    else { Write-Output ("缺失: {0}" -f (Split-Path $f -Leaf)) }
}

# 过期判断：只查 manifest 已收录文件 + 归档 01_报告 + 根域顶层/手册 md，
# 不再递归扫描整个归档目录（脚本/产物/快照不在归档图谱范围）。
$ref = $graphJson
if (Test-Path -LiteralPath $mergedJson) { $ref = $mergedJson }
$graphTime = (Get-Item -LiteralPath $ref).LastWriteTime
$candidates = @()
$manifestRoots = @(
    @{ Manifest = (Join-Path $outDir 'manifest.json'); Root = $repoRoot },
    @{ Manifest = (Join-Path $archOut 'graphify-out\manifest.json'); Root = $ArchiveDir }
)
foreach ($mr in $manifestRoots) {
    if (-not (Test-Path -LiteralPath $mr.Manifest -PathType Leaf)) { continue }
    try {
        $data = Get-Content -LiteralPath $mr.Manifest -Raw -Encoding UTF8 | ConvertFrom-Json -AsHashtable
        foreach ($rel in $data.Keys) {
            $p = Join-Path $mr.Root ($rel -replace '/', '\')
            if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { continue }
            $fi = Get-Item -LiteralPath $p
            if ($fi.LastWriteTime -gt $graphTime) { $candidates += $fi }
        }
    }
    catch { Write-Output ("读取 manifest 失败：{0}" -f $_.Exception.Message) }
}
if (Test-Path -LiteralPath $ArchiveDir -PathType Container) {
    foreach ($d in @(Get-ChildItem -LiteralPath $ArchiveDir -Directory -ErrorAction SilentlyContinue)) {
        $rd = Join-Path $d.FullName '01_报告'
        if (Test-Path -LiteralPath $rd -PathType Container) {
            $candidates += @(Get-ChildItem -LiteralPath $rd -Filter '*.md' -File -ErrorAction SilentlyContinue |
                Where-Object { $_.LastWriteTime -gt $graphTime })
        }
    }
}
$rootScan = @(Get-ChildItem -LiteralPath $repoRoot -Filter '*.md' -File -ErrorAction SilentlyContinue)
$handbook = Join-Path $repoRoot '本地AI使用手册'
if (Test-Path -LiteralPath $handbook -PathType Container) {
    $rootScan += @(Get-ChildItem -LiteralPath $handbook -Recurse -Filter '*.md' -File -ErrorAction SilentlyContinue)
}
$candidates += @($rootScan | Where-Object { $_.LastWriteTime -gt $graphTime })
$newer = @($candidates | Sort-Object FullName -Unique | Sort-Object LastWriteTime -Descending | Select-Object -First 3)
if ($newer) {
    Write-Output ("提示：有已收录文件比全量图新（例如 {0}），建议跑 update-graph.ps1 -Scope docs（归档单任务用 -Scope archive -Task）" -f $newer[0].Name)
}
else { Write-Output '图谱新鲜：已收录文件与归档主报告无更新' }
exit 0
