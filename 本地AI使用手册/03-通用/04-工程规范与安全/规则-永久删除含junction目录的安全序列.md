---
name: 规则-永久删除含junction目录的安全序列
description: 删除含 junction 的项目目录前的标准 5 步（停占用→拆 junction→删主目录→释放空间→核验），防爆穿与文件锁
type: 规则
---

# 规则：永久删除含 junction 目录的安全序列

**适用场景**：要永久删除一个含 junction（如 `.local/app` → 项目内目录）的项目目录，且目录里有数据库/SQLite 实例等文件锁。

## 标准 5 步

```powershell
# 1. 找占用：用 netstat 查服务端口、Get-Process 查持有进程
netstat -ano | Select-String ':<port>'
Get-Process node -ErrorAction SilentlyContinue | Select-Object Id, Path

# 2. 停占用进程
Stop-Process -Id <pid> -Force -Confirm:$false
Start-Sleep -Milliseconds 800  # 等文件锁释放

# 3. 拆 junction（不删目标！cmd rmdir 只删链接）
cmd /c "rmdir `"<path-to-junction>`""
# 验证：Get-Item <junction> 应报不存在，但 <target> 仍在

# 4. 删主目录
Remove-Item -LiteralPath <target> -Recurse -Force -Confirm:$false

# 5. 核验
"目标存在: $(Test-Path <target>)"
"释放空间: $([math]::Round(((Get-PSDrive <盘>).Free - $before)/1GB, 2)) GB"
```

## 关键纪律

- **`Remove-Item -Recurse` 默认跟随 junction**：不先拆会穿透删到目标位置（可能是其他项目/SDK）
- **cmd `rmdir` 只删 junction 链接，不删目标**——这是和 `Remove-Item -Recurse` 的本质区别
- **删除前必须 netstat + 文件锁扫描**：被占用会报 `being used by another process`
- **删完必须核验**：退出码 0 ≠ 真的删干净了（可能有只读文件残留）

## 边界

- 如果是**普通目录**（无 junction 无文件锁），直接 `Remove-Item -Recurse -Force` 即可，不必走这套
- 如果是**活体依赖**（工作区根 README「活体依赖与危险点」表里的对象），**不能删**——先请示用户

## 实测案例

2026-12-11 CodeWeave 项目封存：`.local/` 下有 4 个 junction（app/prep/qt/mobile）+ 4173 服务（PID 19292）持有 `.instance.sqlite` 文件锁。按上面 5 步操作后，永久删除 14.35 GB，释放 14.76 GB（含其他进程波动），目标目录不存在。
