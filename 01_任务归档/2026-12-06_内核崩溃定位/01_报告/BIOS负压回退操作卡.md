# BIOS 负压回退操作卡（唯一需要你本人到场的一步）

适用机器：机械革命蛟龙16 Pro 潮玩版（BIOS N.1.15MRO22，AMI）
目的：把 CPU 曲线负压（Curve Optimizer）从"过度"往回收，消除数据完整性类崩溃的根因
耗时：约 5 分钟，需要一次重启

## 为什么必须进 BIOS

Windows 侧能改的已经改完（处理器最小状态 100%、核心不停放、禁止空闲、EPP=0、提升模式激进）。负压在 BIOS 的 SMU 里，操作系统没有官方接口去调它，任何"在 Windows 里改 CO"的第三方工具都要装内核级驱动，在一台正在崩的机器上装这种工具风险高于收益，所以不做。

## 进 BIOS

1. 重启，开机出现 logo 时连按 `F2`（若进不去按 `Del`，部分批次是 `F7`）
2. 进 `Advanced`（高级） → `AMD Overclocking`（AMD 超频），可能弹一次免责提示，选 `Accept`（接受）
3. 依次进入：`Precision Boost Overdrive` → `Curve Optimizer`

## 要改什么

| 当前情况 | 改成 | 说明 |
|---|---|---|
| `Curve Optimizer` = `Per Core`，各核 -20 ~ -40 | `All Core`，`-10` | 先统一到温和值，稳定优先 |
| 已经是 `All Core` 负值 | 改成 `-10`；仍崩就改 `0` | 0 等于关闭负压，回到出厂电压曲线 |
| 找不到 Curve Optimizer | 只做下面第二项 | 部分 BIOS 版本藏在 `AMD CBS` → `CPU Common Options` |

顺手再看一项（可选，但推荐）：

- `AMD CBS` → `SMU Common Options` → `Global C-state Control` 设为 `Disabled`
  - 已经在 Windows 侧禁用空闲，这里再关一层更彻底；代价是待机更费电、更热

改完按 `F10` 保存退出。

## 怎么判断改对了

- 改完连续用 2–3 天，重点观察"轻载时段"（挂机、看网页、夜里不关机）——之前 12-05 22:14 那次就是轻载崩的
- 想快速验证：跑一次 `Cinebench R23` 单核循环 10 分钟，或干脆打两小时游戏再挂机一小时
- 再崩的话，`C:\Windows\Minidump` 会留下新的 dmp，`%SystemRoot%\MEMORY.DMP` 不再生成（已改为小内存转储），把新 dmp 交给我即可二次定位

## 回退

进同一路径把 `Curve Optimizer` 改回原来的值（或直接 `Auto`），`Global C-state Control` 改回 `Auto`，F10 保存。BIOS 改动不写盘、不影响系统，随时可回。

## 不建议做的事

- 不要再往下压负压"试试能不能更凉"——这台机器的崩溃就是在压深之后出现的
- 不要同时改内存频率/时序——内存已经在 6000 跑（SPD 5600），且 8 GB 全页写入回读无一处不一致，说明内存本身没问题，改动只会增加变量
- 不要用第三方"一键超频/降压"工具代劳，它改的也是同一组 SMU 参数，但出问题时你无法确认它到底写了什么