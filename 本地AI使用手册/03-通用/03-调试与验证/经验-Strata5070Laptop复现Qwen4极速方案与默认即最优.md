---
title: "Strata 本机 5070 Laptop 8G 复现 Qwen4-35B-A3B 极速方案：单发 50–57、热态 85–123，默认参数即最优；两模型收进单控制台统一入口"
date: 2026-12-15
last_update: 2026-12-16
domain: common
category: 调试与验证
status: verified
stack: [Strata 0.1.79, Qwen4-35B-A3B UD-IQ4_XS, DFlash2, WSL2 Ubuntu 24.04, RTX 5070 Laptop, Windows 11]
tags: [本地大模型, Strata, q4_lite, MoE, 专家缓存, DFlash2, WSL2, PCIe, 性能调优, 统一入口, 本地AI控制台]
---

# Strata 本机 5070 Laptop 8G 复现 Qwen4-35B-A3B 极速方案

## 一句话结论

同型号 GitHub 方案（32K 声称 136 tok/s）在本机可跑通：**单发 50–57 tok/s、同一会话热态爬升到 85–123 tok/s、长文召回 5/5 全中**；但 136 达不到，根因是**本机 PCIe 4.0 x8（14.2 GB/s）只有参考机 5.0 x8（26.4 GB/s）的一半，且 Windows 桌面占 1.3 GiB 显存把专家缓存槽从 1523 压到 907–941**，不是参数没调够。**48 组单项改动全部负优化，默认参数就是最优**。

## 关键事实

- 引擎必须用官方 `Niko1221/Strata` 源码按 `q4_lite` 几何 + `sm_120` 自编；预编译包不含 q4_lite。
- 权重用 unsloth `UD-IQ4_XS`（IQ4_XS，不是 Q4_K_M），配 RadixArk DFlash2 草稿 + 专家热度表。
- 实测各场景（默认配置、单发口径）：chat 50–52、code 53、7.5K 文档 44（prefill 1244）、26K 文档 57、Agent 工具轮 22.5/追问 31。
- 同会话热态（多轮混合主题）逐题爬升：45→59→79→92→115（drift-base32），最好一批 74→95→99→129→123（m4-base-a）。**日常连续对话体感是热态 85–123，不是单发 50**。
- 128K 档：chat 47.8、code 47.1、7.5K 文档 53.4、106K 文档 56.2（prefill 1464，5 针全中）。

## 必守口径

1. **单发口径和热态口径不能混**。单发含冷启动专家换入，同一配置 chat 可 25–52 波动；报“多少 tok/s”必须说清是首轮还是同会话热轮。
2. **`--expert-cache` 必须 `auto`**。强设 1400/1600/1800 会挤爆 8G 显存触发 WDDM 换页，速度掉到 6–26；ec1600 看着 chat 48.7/code 72.9 好，doc7k prefill 崩到 223，是显存零和。
3. **`--adapt-every 0`（关自适应换入）是陷阱**。单发 7.5K 文档冲到 90.2 最高，但混合多主题负载掉到 44–48 垫底；多主题负载必须验 adapt-every。
4. **Ryzen 不需要 Intel 式核绑定**。参考手册的 P/E 核分离对 9955HX 无效，`STRATA_POOL_CORES`/`--pool-workers` 各种改法实测 5–34 tok/s，全部负优化。
5. **`pcie-frac` 一律负优化**，0/0.1/0.2 还有起不来的（server exited early）。
6. **别把 Strata 当"单发即快"的日常档**：同题对比它单发 44–68 不如 KVMem 的 70–78，三位数只在同会话热透后出现（见下节）。

## 部署踩坑

- **CUDA 源**：清华/阿里/USTC 的 CUDA 仓库均 404，用**腾讯云**镜像。
- **WSL 内 apt/pip 的 HTTPS 极慢**：在 Windows 侧 `apt --print-uris` 拿直链并行 curl 下载再 `dpkg -i`；Python wheel 用腾讯云 PyPI 下 manylinux 包后离线装。
- **稀疏 VHDX 首次加载慢**：专家池加载 0.28–0.32 GiB/s（参考机 3.27），冷启动比参考慢一个数量级，与 PCIe/稀疏盘有关，不是故障。
- **配置文件路径不能过 Windows `Path`**：`Path("/opt/x")` 在 Windows 会变成 `\opt\x`，写进 Strata 配置后 WSL 里起不来；必须纯字符串拼接。同理 Windows 侧调 `wsl bash -c "cat > /opt/..."` 时 MSYS 可能把 `/opt` 转成 Windows 路径，落盘前要回读校验。

## 启停入口（2026-12-16 收敛为单控制台 + 统一入口）

- 桌面**只有一个图标** `本地AI控制台.lnk`（`04_产物\本地AI控制台.pyw`，本机 18240 小服务 + Chrome app 窗口，全中文）：左侧栏四页 **首页/聊天/监控/日志**，同时管 KVMem 与 Strata。早期的「Strata开关/聊天页/监控面板」三快捷方式已合并删除。
- **首页是「模式 × 上下文」两个下拉**，7 模式全量：日常速度（KVMem speed）/ Agent 长文（KVMem agent）/ 视觉识图（KVMem speed+mmproj-F16）/ 省内存办公（KVMem speed+Host KV 4GiB）/ 极速连续聊（Strata 思考关）/ 深度思考（Strata 思考开）/ Agent 工具轮（Strata 默认 128K）。上下文 32K–512K，按模式自动限定范围（KVMem 到 256K，Strata 到 512K）。
- **统一入口**：外部软件（magpie 等）只接 `http://127.0.0.1:18240/v1` + 模型 `qwen4-local`（不再暴露内部 ID）；`GET /v1/models` 恒返回它，`POST /v1/chat/completions` 代理到当前在跑的后端；没启动时触发「按首页最近模板自动拉起」返回 503，1–2 分钟后重试自愈。
- 服务 `--no-api-key` 只监听 127.0.0.1。命令行仍是 `wsl -d Strata5070 -- /opt/strata5070/lab/strata_ctl.sh start 32k|...|stop|status`。
- KVMem 的桌面图标用户已移到 DeskBox 格子，别往桌面重放。

## 控制台改造踩坑（2026-12-16，3 个真实 bug）

1. **同引擎换参数报「managed service already running」**：KVMem 的 `start` 在旧实例未停时会拒绝。换任何 KVMem 变体（speed→agent/vision/quiet）前必须先 `stop_model()` 再起；控制台 `kv_start` 已内置"先停旧实例"。跨引擎（KVMem↔Strata）则靠各自的互斥停。
2. **`flex:1` 的 select 把旁边按钮撑成通栏**：`.selbox{flex:1}` 同时套到了按钮容器，按钮被拉满整行。按钮容器单独加 `flex:0 0 auto` 修掉。凡「下拉+按钮」同一行，按钮容器不要继承 `flex:1`。
3. **长路径/长文本在窄容器溢出**：模型权重全路径塞进卡片右侧会顶出边界。后端把 detail 精简为量化标识（UD-Q4_K_M / UD-IQ4_XS），前端 `.ci{max-width:46%;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}` 兜底。

## 模型与 WSL 迁盘（2026-12-16）

D 盘告急时迁 E 盘：KVMem 权重 `D:\Models`(35.8G)→`E:\Models`、Strata 原始下载件 `D:\Strata5070`(31.2G)→`E:\Strata5070`、WSL 虚拟磁盘用官方 `wsl --manage Strata5070 --move E:\WSL\Strata5070`（比导出导入安全），swap 改 `E:\WSL\swap.vhdx`。D 盘释放 127G。**迁后必须同步改**：KVMem `q4-speed.json`/`q4-quality.json` 的 `Model` 路径、`.wslconfig` 的 `swapFile`、任何脚本里写死的 D 盘模型路径；迁完实测 Strata 与 KVMem 推理均正常。

## 与 KVMem 分工（已实测同题对比）

同一组提示词、同一台机、各 3 轮取热轮 decode tok/s：

| 场景 | Strata 32K | KVMem speed | 胜者 |
|---|---:|---:|---|
| 短对话 chat | 44.5 | **78.5** | KVMem |
| 代码 code（400 token） | 68.1 | **77.5** | KVMem |
| 长回答 long600 | 57.4 | **70.4** | KVMem |

**单发/短对话口径 KVMem 明显更快（约 1.2–1.8 倍）**；Strata 只在同会话连续混合负载、专家缓存与 KV 热透后才反超到 110–129（KVMem 稳态 70–78）。

- 写小说/日常写代码/零散多轮 → KVMem（单发即快、启动快、不用 WSL）。
- 同一会话长跑/连续混合主题/超长文档 128K+ → Strata（热透后 110–129、长档 prefill 更快、上限 512K）。
- 两个不要同时开，双大模型抢内存/显存会互相拖慢。

## 证据

任务目录 `01_任务归档/2026-12-15_Strata5070极速方案复现/`：`02_证据日志/raw-results/` 80 个变体 JSON、`02_证据日志/compare-kvmem.out` 同题对比原始数据、`03_工具脚本/` 测试框架与套件、`04_产物/final-cfg/` 五档配置。
