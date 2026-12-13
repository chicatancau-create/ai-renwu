# 2026-12-13_工作区规范修复

## 任务内容
配合工作区自检（check-workspace.ps1）收尾，分两轮修复历史遗留的脚本规范问题。

### 第一轮（20 个脚本）
1. **索引计数**：`01_任务归档\README.md` 头部任务夹数 193 → 202（并补登本夹）。
2. **硬编码根路径**：36 个写死 `G:\AIrenwu` 的历史脚本，按三类处理：
   - **A 类（注释/示例，11 处）**：`# Run: -File G:\AIrenwu\...` 改为 `<工作区根>\...` 中性表述。
   - **B 类（逻辑硬编码，14 处）**：`$root = 'G:\AIrenwu'` 等改为 `(Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path` 推导。
   - **C 类（有意硬编码，暂不动）**：历史快照引用。

### 第二轮（再改 11 个可复用工具，消除「历史遗留」）
按用户「不要历史遗留、当场解决」的要求，把 C 类里实为**可复用工具**的脚本也改为相对路径：
- gemini-pack 工具×5（`_cw_build_report/_lead_git_check/_lead_verify/_lib_audit/_lib_report.py`）
- `gemini-pack-classify.ps1` / `gemini-pack-passcontext.ps1`
- `scan_handbook_secrets.py` / `probe_provenance.py` / `verify_restore.py` / `regen_docs.py` / `audit_skills_quality.py`
- Python 统一用 `Path(__file__).resolve().parents[2]` 推导工作区根。

### 最终保留的 4 个（纯历史快照/实验，不应改）
- `02_项目代码/vslang-probe/varA.bat` / `varB.bat`：GBK 编码已乱码的一次性编译实验探针。
- `脚本库/04_规则审计/audit_all.py`：引用 `03_备份`/`_backup` 历史目录。
- `脚本库/10_清理与空间回收/restore_selected.ps1`：引用已归档历史任务夹。

## 目录
- `05_原件备份\硬编码脚本_20261213_103057\`：20 个第一轮改动前的原始脚本。

## 验证
- 全部改动脚本语法校验 0 错误、UTF-8 BOM 正常。
- 复跑 check-workspace.ps1：**FAIL 0 / WARN 2**；写死根路径脚本从 36 降至 **4**（均为有意保留的历史快照）。
- 剩 2 个 WARN 均为有意保留项：4 个历史快照脚本 + 15 个已登记「保持原样」的历史任务夹，非待办。
