# components\check.ps1 —— 组件：工作区规范只读自检
# 对应 .agents/rules/workspace.md；输出 [PASS]/[WARN]/[FAIL]，有 FAIL 退出码 1。只读。
# 由主入口 workspace.ps1 check 调用，也可单独运行。
# 用法：
#   workspace.ps1 check                         全量规范自检（整理或明确要求时用）
#   workspace.ps1 check -Scope archive -Task 名  只核本次归档任务，不递归扫历史任务
[CmdletBinding()]
param(
    [ValidateSet('all', 'archive')][string]$Scope = 'all',
    [string]$Task = ''
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$OutputEncoding = [Text.Encoding]::UTF8
Import-Module (Join-Path $PSScriptRoot '..\lib\Workspace.psm1') -Force

$root = Get-WorkspaceRoot
$cfg = Get-WorkspaceConfig
$strictFrom = $cfg.strictFrom
$script:fail = 0; $script:warn = 0
function Out-Result([string]$level, [string]$msg) {
    if ($level -eq 'FAIL') { $script:fail++ } elseif ($level -eq 'WARN') { $script:warn++ }
    Write-Output ("[{0}] {1}" -f $level, $msg)
}

if ($Scope -eq 'archive') {
    $archive = Get-WorkspacePath 'archive'
    if (-not $Task) { Write-Output '[FAIL] 缺少 -Task 任务夹名'; exit 2 }
    if ($Task -notmatch '^\d{4}-\d{2}-\d{2}_[^\s_][^\s\\/:*?"<>|]*$') {
        Out-Result 'FAIL' ("任务夹名不合规：{0}" -f $Task)
    }
    $taskDir = Join-Path $archive $Task
    if (-not (Test-Path -LiteralPath $taskDir -PathType Container)) {
        Out-Result 'FAIL' ("任务夹不存在：{0}" -f $Task)
        Write-Output ''
        Write-Output ("合计：FAIL {0} / WARN {1}" -f $script:fail, $script:warn)
        exit 1
    }

    $layers = @('01_报告', '02_证据日志', '03_工具脚本', '04_产物', '05_原件备份', 'README.md', '已移出说明.md')
    $odd = @(Get-ChildItem -LiteralPath $taskDir -Force | Where-Object { $layers -notcontains $_.Name } | ForEach-Object { $_.Name })
    if ($odd.Count -eq 0) { Out-Result 'PASS' '任务夹直接子项符合标准分层' }
    else { Out-Result 'FAIL' ("任务夹有非标准项：{0}" -f ($odd -join ', ')) }

    $reportDir = Join-Path $taskDir '01_报告'
    $reports = @()
    if (Test-Path -LiteralPath $reportDir -PathType Container) {
        $reports = @(Get-ChildItem -LiteralPath $reportDir -Filter '*.md' -File -ErrorAction SilentlyContinue)
    }
    $report = $null
    $preferred = Join-Path $reportDir ($Task + '.md')
    if (Test-Path -LiteralPath $preferred -PathType Leaf) { $report = Get-Item -LiteralPath $preferred }
    elseif ($reports.Count -eq 1) { $report = $reports[0] }
    elseif ($reports.Count -gt 1) { Out-Result 'FAIL' ("01_报告 有 {0} 个 md，无法唯一确认主报告" -f $reports.Count) }
    if (-not $report) { Out-Result 'FAIL' '缺少主报告（01_报告 下无可用 md）' }
    else {
        if ($report.Length -gt 0) { Out-Result 'PASS' ("主报告非空：{0}（{1:N0} 字节）" -f $report.Name, $report.Length) }
        else { Out-Result 'FAIL' ("主报告为空：{0}" -f $report.Name) }
        $text = Read-Utf8 $report.FullName
        if ($text -match '有用性[：:]\s*(有用|仅供参考|无用)') { Out-Result 'PASS' '主报告含「有用性」' }
        else { Out-Result 'FAIL' '主报告缺少「有用性：有用 / 仅供参考 / 无用」' }
    }

    $month = $Task.Substring(0, 7)
    $idxFile = Join-Path (Get-WorkspacePath 'indexDir') ($month + '.md')
    if (-not (Test-Path -LiteralPath $idxFile -PathType Leaf)) { Out-Result 'FAIL' ("缺少当月索引：{0}.md" -f $month) }
    else {
        $rows = @()
        foreach ($line in ((Read-Utf8 $idxFile) -split "`n")) {
            if ($line -notmatch '^\s*\|') { continue }
            $cells = @($line.Trim().Trim('|').Split('|') | ForEach-Object { $_.Trim() })
            if ($cells.Count -ge 1 -and $cells[0] -eq $Task) { $rows += ,$cells }
        }
        if ($rows.Count -eq 1) {
            Out-Result 'PASS' '当月索引恰好登记 1 行'
            $entry = if ($rows[0].Count -ge 3) { $rows[0][2] } else { '' }
            $target = $entry
            if ($target -match '\]\(([^)]+)\)') { $target = $Matches[1] }
            $target = ($target -replace '/', '\').Trim()
            if (-not $target) { Out-Result 'FAIL' '索引行缺少入口路径' }
            elseif ([IO.Path]::IsPathRooted($target) -or $target -match '(^|\\)\.\.(\\|$)') { Out-Result 'FAIL' ("索引入口路径越界：{0}" -f $entry) }
            else {
                $entryFull = Join-Path $taskDir $target
                if ((Test-Path -LiteralPath $entryFull -PathType Leaf) -and ((Get-Item -LiteralPath $entryFull).Length -gt 0)) { Out-Result 'PASS' '索引入口路径可达且非空' }
                else { Out-Result 'FAIL' ("索引入口路径不可达或为空：{0}" -f $entry) }
            }
        }
        elseif ($rows.Count -eq 0) { Out-Result 'FAIL' '当月索引未登记该任务' }
        else { Out-Result 'FAIL' ("当月索引重复登记 {0} 行" -f $rows.Count) }
    }

    $tasks = @(Get-ChildItem -LiteralPath $archive -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^\d{4}-\d{2}-\d{2}_' })
    $idxMain = Read-Utf8 (Join-Path $archive 'README.md')
    if ($idxMain -match '(?:共|现存)\s*\*\*(\d+)\*\*\s*个任务夹') {
        if ([int]$Matches[1] -eq $tasks.Count) { Out-Result 'PASS' ("README 任务夹计数 {0} 与实测一致" -f $tasks.Count) }
        else { Out-Result 'FAIL' ("README 任务夹计数 {0} 与实测 {1} 不一致" -f $Matches[1], $tasks.Count) }
    }
    else { Out-Result 'FAIL' 'README 未找到任务夹计数' }

    Write-Output ''
    Write-Output ("合计：FAIL {0} / WARN {1}" -f $script:fail, $script:warn)
    if ($script:fail -gt 0) { exit 1 } else { exit 0 }
}

# ---------- 1. 根目录只允许白名单条目 ----------
$allowedRoot = @('02_项目代码', '03_备份', '04_磁盘与系统', '05_取证扫描', '脚本库', '本地AI使用手册', '工程师教学方案',
    'README.md', 'AGENTS.md', '.gitignore', '.gitattributes', '.editorconfig', '.ignore', '.graphifyignore', '.agents', '.git',
    '.memsearch', '.workbuddy', '.workbuddy-ai', '.agent-teams', 'graphify-out')
$extra = @(Get-ChildItem -LiteralPath $root -Force | Where-Object { $allowedRoot -notcontains $_.Name -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) })
if ($extra.Count -eq 0) { Out-Result 'PASS' '根目录无散放条目' }
else { foreach ($e in $extra) { Out-Result 'FAIL' ("根目录出现规范外条目：{0}（若是其他会话的临时探针，勿动，汇报即可）" -f $e.Name) } }

# ---------- 2. 任务夹命名、分层、索引 ----------
$tasks = Get-TaskFolders
$badName = @($tasks | Where-Object { $_.Name -notmatch '^\d{4}-\d{2}-\d{2}_[^\s_][^\s]*$' })
if ($badName.Count -eq 0) { Out-Result 'PASS' ("{0} 个任务夹命名均为 YYYY-MM-DD_任务名" -f $tasks.Count) }
else { foreach ($t in $badName) { Out-Result 'FAIL' ("任务夹命名不合规：{0}" -f $t.Name) } }

$layers = @('01_报告', '02_证据日志', '03_工具脚本', '04_产物', '05_原件备份', 'README.md', '已移出说明.md')
# 已登记的历史非标准子目录（README「历史非标准子目录登记」表格第一列）视为有意保留，不再报警；
# 未登记的历史任务夹仍报 WARN，提示补登记或归位。
$regText = Read-Utf8 (Join-Path (Get-WorkspacePath 'archive') 'README.md')
$registered = @{}
$inReg = $false
foreach ($ln in ($regText -split "`n")) {
    if ($ln -match '^##\s*历史非标准子目录登记') { $inReg = $true; continue }
    if ($inReg -and $ln -match '^##\s') { break }
    if ($inReg -and $ln -match '^\|\s*(2026-\d{2}-\d{2}_[^|]+?)\s*[⚠\s]*\|') { $registered[$Matches[1].Trim()] = $true }
}
$legacy = 0
$legacyUnregistered = @()
foreach ($t in $tasks) {
    $odd = @(Get-ChildItem -LiteralPath $t.FullName -Force | Where-Object { $layers -notcontains $_.Name } | ForEach-Object { $_.Name })
    if ($odd.Count -eq 0) { continue }
    if ($t.Name.Substring(0, 10) -ge $strictFrom) { Out-Result 'FAIL' ("{0} 有非标准项：{1}" -f $t.Name, ($odd -join ', ')) }
    elseif ($registered.ContainsKey($t.Name)) { $legacy++ }
    else { $legacyUnregistered += $t.Name }
}
if ($legacy -gt 0) { Out-Result 'PASS' ("{0} 个历史任务夹含非标准子目录/散件，均已在 README「历史非标准子目录登记」声明，保持原样" -f $legacy) }
foreach ($u in $legacyUnregistered) { Out-Result 'WARN' ("历史任务夹有未登记的非标准项：{0}（请补登记到 README 或归位）" -f $u) }

$archive = Get-WorkspacePath 'archive'
$idxDir = Get-WorkspacePath 'indexDir'
$idxAll = Get-IndexText
$looseTop = @(Get-ChildItem -LiteralPath $archive -File | Where-Object { $_.Name -notin @('README.md', '.graphifyignore') })
foreach ($l in $looseTop) { Out-Result 'WARN' ("G:\数据库\AI归档 顶层有散文件：{0}（可能是其他会话的临时件，勿动，汇报即可）" -f $l.Name) }
$missing = @($tasks | Where-Object { -not $idxAll.Contains($_.Name) })
if ($missing.Count -eq 0) { Out-Result 'PASS' 'G:\数据库\AI归档 索引（主 README + _索引\*.md）已覆盖全部任务夹' }
else { foreach ($m in $missing) { Out-Result 'FAIL' ("任务夹未进索引：{0}" -f $m.Name) } }

$bigTasks = @()
$bigProtected = @()
foreach ($t in $tasks) {
    # 只统计「非受保护」部分：任务夹内被 config protected 命中的子目录（如 CapCut 草稿活体）体积不计入
    $sz = 0
    foreach ($child in @(Get-ChildItem -LiteralPath $t.FullName -Force -ErrorAction SilentlyContinue)) {
        if (Test-ProtectedPath $child.FullName) { continue }
        if ($child.PSIsContainer) {
            $sz += (Get-ChildItem -LiteralPath $child.FullName -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        } else {
            $sz += $child.Length
        }
    }
    if ($sz -gt ($cfg.thresholds.bigTaskMB * 1MB)) {
        if (Test-ProtectedPath $t.FullName) { $bigProtected += ("{0}({1}MB)" -f $t.Name, [math]::Round($sz / 1MB)) }
        else { $bigTasks += ("{0}({1}MB)" -f $t.Name, [math]::Round($sz / 1MB)) }
    }
}
if ($bigProtected.Count -gt 0) { Out-Result 'PASS' ("{0} 个 >{1}MB 的任务夹是受保护活体依赖（config protected），不移" -f $bigProtected.Count, $cfg.thresholds.bigTaskMB) }
if ($bigTasks.Count -gt 0) { Out-Result 'WARN' ("单任务夹 >{0}MB（扣除受保护子目录后），建议按 workspace.md 第7节把大素材移 H:\_归档\：{1}" -f $cfg.thresholds.bigTaskMB, ($bigTasks -join '; ')) }
if (-not (Test-Path -LiteralPath $idxDir)) { Out-Result 'WARN' '缺少 G:\数据库\AI归档\_索引\ 按月索引目录（2026-12-13 起应有）' }

$idxMain = Read-Utf8 (Join-Path $archive 'README.md')
if ($idxMain -match '(?:共|现存) \*\*(\d+)\*\* 个任务夹') {
    if ([int]$Matches[1] -eq $tasks.Count) { Out-Result 'PASS' ("索引声明的任务夹数 {0} 与实测一致" -f $tasks.Count) }
    else { Out-Result 'WARN' ("索引声明 {0} 个任务夹，实测 {1} 个，请更新头部计数" -f $Matches[1], $tasks.Count) }
}

# ---------- 3. 分类目录 README 覆盖 ----------
foreach ($pair in @(@('02_项目代码', 'FAIL'), @('03_备份', 'WARN'))) {
    $dir = Join-Path $root $pair[0]
    $text = Read-Utf8 (Join-Path $dir 'README.md')
    $items = @(Get-ChildItem -LiteralPath $dir -Force | Where-Object { $_.Name -ne 'README.md' })
    $lost = @($items | Where-Object { -not $text.Contains($_.Name) })
    if ($lost.Count -eq 0) { Out-Result 'PASS' ("{0}\README.md 已列出全部 {1} 项" -f $pair[0], $items.Count) }
    else { foreach ($l in $lost) { Out-Result $pair[1] ("{0}\README.md 未列出：{1}" -f $pair[0], $l.Name) } }
}

# ---------- 4. 本次改动的脚本：不写死根路径、.ps1 带 BOM ----------
$rootPattern = [regex]::Escape($root)
$changed = @(git -C $root -c core.quotepath=false status --porcelain -uall -- '脚本库' '02_项目代码' 2>$null |
    ForEach-Object { ($_.Substring(3) -replace '^.* -> ', '').Trim('"') } |
    Where-Object { $_ -match '\.(ps1|psm1|py|bat|cmd|js|mjs|sh)$' })
$changedBad = 0
foreach ($rel in $changed) {
    $full = Join-Path $root $rel
    if (-not (Test-Path -LiteralPath $full)) { continue }
    $bytes = [IO.File]::ReadAllBytes($full)
    if ([Text.Encoding]::UTF8.GetString($bytes) -match $rootPattern) { Out-Result 'FAIL' ("新增/改动脚本写死了工作区根路径：{0}" -f $rel); $changedBad++ }
    $hasNonAscii = @($bytes | Where-Object { $_ -gt 0x7F } | Select-Object -First 1).Count -gt 0
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    if ($rel -match '\.ps1$|\.psm1$' -and $hasNonAscii -and -not $hasBom) {
        Out-Result 'FAIL' ("新增/改动的 .ps1 含中文却缺 UTF-8 BOM（PS 5.1 会乱码）：{0}" -f $rel); $changedBad++
    }
}
if ($changedBad -eq 0) { Out-Result 'PASS' ("本次改动的 {0} 个脚本：无写死根路径、.ps1 编码合规" -f $changed.Count) }
$legacyHard = @(git -C $root -c core.quotepath=false grep -l -i -F $root -- '*.ps1' '*.py' '*.bat' '*.cmd' '*.js' '*.mjs' 2>$null)
# config historicalDataScripts 声明的是「历史数据脚本」：写死根路径是数据/匹配键，必须保留，不算缺陷
$histData = @{}
foreach ($hd in @($cfg.historicalDataScripts)) { if ($hd.path) { $histData[($hd.path -replace '/', '\')] = $true } }
$legacyHardReal = @($legacyHard | Where-Object { -not $histData.ContainsKey(($_ -replace '/', '\')) })
$legacyHardOk = @($legacyHard | Where-Object { $histData.ContainsKey(($_ -replace '/', '\')) })
if ($legacyHardOk.Count -gt 0) { Out-Result 'PASS' ("{0} 个历史数据脚本写死根路径（config historicalDataScripts 声明为匹配键/数据，保留）" -f $legacyHardOk.Count) }
if ($legacyHardReal.Count -gt 0) { Out-Result 'WARN' ("已入库的历史脚本仍有 {0} 个写死根路径（存量，改到时顺手修）：{1}" -f $legacyHardReal.Count, ($legacyHardReal -join '; ')) }

# ---------- 5. 活体依赖仍然完好 ----------
$watch = Join-Path $archive '2026-10-10_桌面核心脚本\03_工具脚本\watch.py'
$schedTask = Get-ScheduledTask -TaskName 'WindowCenter' -ErrorAction SilentlyContinue
if ($schedTask -and (Test-Path -LiteralPath $watch) -and (($schedTask.Actions | ForEach-Object { $_.Arguments }) -join ' ').Contains('watch.py')) {
    Out-Result 'PASS' ("计划任务 WindowCenter 存在（{0}），watch.py 在原位" -f $schedTask.State)
} else { Out-Result 'FAIL' '计划任务 WindowCenter 或 watch.py 异常' }

$junction = Get-Item -LiteralPath (Join-Path $root '03_备份\archived-cleanup-20261115\node_modules') -Force -ErrorAction SilentlyContinue
if ($junction -and $junction.LinkType -eq 'Junction') { Out-Result 'PASS' ("备份 Junction 完好 -> {0}" -f ($junction.Target -join ';')) }
else { Out-Result 'FAIL' '03_备份\archived-cleanup-20261115\node_modules 不再是 Junction' }

if (Test-Path -LiteralPath (Join-Path $root '02_项目代码\dsh-preset-switcher\package.json')) { Out-Result 'PASS' 'dsh-preset-switcher 在原位' }
else { Out-Result 'FAIL' 'dsh-preset-switcher\package.json 不见了' }

Write-Output ''
Write-Output ("合计：FAIL {0} / WARN {1}" -f $script:fail, $script:warn)
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
