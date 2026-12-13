# check-workspace.ps1 —— 兼容入口（薄封装）
# 实际逻辑已迁到框架：脚本库\00_工作区治理\components\check.ps1（单一真源）。
# 保留本文件是为了不打断既有引用（workspace.md 收尾清单 / 根 README / 各类钩子）。
# 推荐直接用主入口：pwsh -NoProfile -File 脚本库\00_工作区治理\workspace.ps1 check
$ErrorActionPreference = 'Stop'
$target = Join-Path $PSScriptRoot '..\00_工作区治理\components\check.ps1'
if (-not (Test-Path -LiteralPath $target)) { Write-Output ("框架组件缺失：{0}" -f $target); exit 2 }
& $target
exit $LASTEXITCODE
