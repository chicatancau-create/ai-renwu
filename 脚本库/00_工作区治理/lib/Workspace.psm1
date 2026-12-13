# Workspace.psm1 —— 工作区治理共享库（框架底座）
# 提供：根路径推导、配置加载、体积统计、任务夹枚举、活体清单判定、索引文本合并。
# 所有组件（components\*.ps1）都从这里取公共能力，避免各写一份。
# 路径全部由 $PSScriptRoot 推导，不写死工作区根。

$script:Root = $null
$script:Config = $null

function Get-WorkspaceRoot {
    if (-not $script:Root) {
        # lib 位于 脚本库\00_工作区治理\lib\，向上三级即仓库根
        $script:Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
    }
    return $script:Root
}

function Get-WorkspaceConfig {
    if (-not $script:Config) {
        $p = Join-Path $PSScriptRoot '..\config\workspace.config.json'
        if (-not (Test-Path -LiteralPath $p)) { throw "缺少配置文件：$p" }
        $script:Config = Get-Content -LiteralPath $p -Raw -Encoding UTF8 | ConvertFrom-Json
    }
    return $script:Config
}

function Get-WorkspacePath([string]$Key) {
    $cfg = Get-WorkspaceConfig
    $rel = $cfg.paths.$Key
    if (-not $rel) { throw "配置 paths 缺少键：$Key" }
    return (Join-Path (Get-WorkspaceRoot) $rel)
}

function Get-ExternalPath([string]$Key) {
    return (Get-WorkspaceConfig).external.$Key
}

function Get-DirSizeMB([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return 0 }
    $s = (Get-ChildItem -LiteralPath $Path -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    if (-not $s) { return 0 }
    return [math]::Round($s / 1MB, 2)
}

function Get-TaskFolders {
    $archive = Get-WorkspacePath 'archive'
    return @(Get-ChildItem -LiteralPath $archive -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^\d{4}-\d{2}-\d{2}_' })
}

function Get-ProtectedList {
    return @((Get-WorkspaceConfig).protected)
}

function Test-ProtectedPath([string]$Path) {
    $root = Get-WorkspaceRoot
    $rel = $Path -replace [regex]::Escape($root + '\'), ''
    foreach ($pr in (Get-WorkspaceConfig).protected) {
        if ($rel -eq $pr.path -or $rel.StartsWith($pr.path + '\')) { return $true }
    }
    return $false
}

function Read-Utf8([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return '' }
    return [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8)
}

function Get-IndexText {
    # 主 README + _索引\*.md 合并，用于判断任务夹是否已进索引
    $archive = Get-WorkspacePath 'archive'
    $text = Read-Utf8 (Join-Path $archive 'README.md')
    $idxDir = Get-WorkspacePath 'indexDir'
    if (Test-Path -LiteralPath $idxDir) {
        foreach ($mf in Get-ChildItem -LiteralPath $idxDir -Filter '*.md' -File -ErrorAction SilentlyContinue) {
            $text += "`n" + (Read-Utf8 $mf.FullName)
        }
    }
    return $text
}

function ConvertTo-ParamHashtable([string[]]$Tokens) {
    # 把 -Name value / -Switch 令牌解析成 hashtable，供 @splat 安全转发命名参数
    # （数组 splat 会被当成位置参数，不能直接转发 -Name）
    $h = @{}
    $i = 0
    while ($i -lt $Tokens.Count) {
        $t = $Tokens[$i]
        if ($t -match '^-([A-Za-z]\w*)$') {
            $name = $Matches[1]
            if ($i + 1 -lt $Tokens.Count -and $Tokens[$i + 1] -notmatch '^-') {
                $val = $Tokens[$i + 1]
                if ($val -match ',') { $h[$name] = @($val -split ',') } else { $h[$name] = $val }
                $i += 2
            } else { $h[$name] = $true; $i++ }
        } else { $i++ }
    }
    return $h
}

Export-ModuleMember -Function Get-WorkspaceRoot, Get-WorkspaceConfig, Get-WorkspacePath, Get-ExternalPath,
    Get-DirSizeMB, Get-TaskFolders, Get-ProtectedList, Test-ProtectedPath, Read-Utf8, Get-IndexText, ConvertTo-ParamHashtable
