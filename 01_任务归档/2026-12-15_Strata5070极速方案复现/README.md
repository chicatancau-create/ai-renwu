# Strata 5070 Laptop 8GB Qwen4-35B-A3B 极速方案复现与全参数调优

- 日期：2026-12-15（最后更新 2026-12-16）
- 目标：复现 GitHub 同型号方案 `StarryFirefly-Armillary/Qwen4-35B-A3B-5070Laptop`（Strata PR #8981，声称 32K 136 tok/s），在本机做全参数扫描，产出可用的档位配置与启停入口。
- 结论：**部署与扫描完成。单发 50–57 tok/s、同会话热态 85–123 tok/s、长文召回 5/5 全中**；参考机 136 tok/s 因本机 PCIe 4.0 x8 与桌面占显存不可达；**默认参数即最优**，48 组单项改动全部负优化。同题对比：单发口径 KVMem 更快（70–78 vs 44–68），Strata 只在同会话热透后反超（110–129）。2026-12-16 把模型与 WSL 迁到 E 盘、控制台重构为统一入口 + 7 模式。
- 主报告：`01_报告/2026-12-15_Strata5070极速方案复现.md`
- 运行时：WSL 发行版 `Strata5070`（虚拟磁盘 `E:\WSL\Strata5070\ext4.vhdx`，2026-12-15 从 D 盘迁到 E 盘），引擎 `/opt/strata5070/Strata-src/build-q4lite/strata`（0.1.79），端口 18086。
- 启停入口（桌面）：**`本地AI控制台.lnk`**（`04_产物\本地AI控制台.pyw`，全中文，左侧栏四页 **首页/聊天/监控/日志**，**同时管 KVMem 和 Strata**）。首页是**模式×上下文两个下拉**（7 模式 × 5 上下文），启动成功自动跳聊天；两模型互斥；**统一入口 `http://127.0.0.1:18240/v1` + 模型 `qwen4-local`** 供外部软件接入。位于 `C:\Users\Admin\Desktop`。
- 命令行入口：`wsl -d Strata5070 -- /opt/strata5070/lab/strata_ctl.sh start 32k|64k|128k|262k|512k | stop | status`
- 当前状态：**服务已停止**，不随开机自启；用时手动启动。
- 认证：只监听 127.0.0.1，**不设 API key**（与 KVMem 一致）。

## 目录

- `01_报告/`：部署、硬件差异、48 组扫描结论、分场景实测、档位配置、与 KVMem 同题对比、控制台最终形态与审查（6.2/6.3）。
- `02_证据日志/`：SHA256 校验、`raw-results/`（80 个变体 JSON 原始结果 + 8 个运行日志）、`compare-kvmem.out`、`console-{home,chat,monitor,log}.png` 四页截图。
- `03_工具脚本/`：WSL 构建/下载/模型转换脚本、测试框架 `lab.py`、套件定义、`run_full.py`、`drift_runner.py`、`compare_kvmem.py`、`gen-final-configs.py`、`gen_icon.py`（透明图标生成）、`cdp_shot.js`（CDP 截图）。
- `04_产物/`：`final-cfg/final-{32k,64k,128k,262k,512k}.json` 五档配置、`本地AI控制台.pyw`（统一入口 + 7 模式）、`本地AI控制台.ico`（透明图标）、`使用说明.md`。
- `05_原件备份/`：参考方案原件（AGENTS.md 手册、profiles、scripts）。

## 注意

- 与现有 KVMem（18200）不要同时启动，双大模型会抢内存/显存；控制台已做互斥。
- 首次加载约 1–2 分钟；`strata_ctl.sh` 已内置 health 轮询。
- `本地AI控制台.pyw` 监听 127.0.0.1:18240（统一入口 + 本地小服务），不要和 KVMem 的 18230 混淆。
- 模型与 WSL 已迁 E 盘：KVMem 权重 `E:\Models`、Strata 原始件 `E:\Strata5070`、WSL `E:\WSL\Strata5070`。
