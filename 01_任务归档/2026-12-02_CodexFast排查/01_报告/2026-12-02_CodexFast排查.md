# CodexFast排查
- **日期**：2026-12-02
- **标签**：#Codex #CCSwitch #Fast #登录排查
- **一句话总结**：确认 Codex 能发出 Fast 请求，记录中转仍回标准档、桌面按钮隐藏及登录报错的排查结果。

## 核心方案与经验

- 在 CC Switch 4.0.46 中，为「鸡你太美中转站」的 `gpt-6.2-astra` 和 `gpt-6.2-sol` 分别设 `fast: true`，并在供应商 TOML 和 Codex 用户配置 `~/.codex/config.toml` 中设默认档位。`~/.codex/cc-switch-model-catalog.json` 中两行的速度定义取自本机 Codex 内置模型目录。
- `codex debug models` 确认两模型均载入 `fast` 和 `priority`。用 `codex exec --ephemeral` 连接临时回环监听，实测 Sol 请求体含 `service_tier: priority`。
- 两个模型经现有中转完成请求时，`response.completed.response.service_tier` 均为 `default`。绕过 Headroom，直接经 CC Switch 的 `15721` 测试 Sol，完成档位仍为 `default`。中转内部降档原因未验证。
- 回滚时可关闭供应商两行 Fast 开关，删除两份 TOML 中新增的根级 `service_tier`，并让 CC Switch 重新生成目录，或把这两个模型目录条目的 `additional_speed_tiers` 和 `service_tiers` 恢复为空数组。

## 踩坑记录

- **问题**：重启 Codex 后，输入框仍没有 Fast 闪电。
- **原因**：本机桌面版 `26.1120.6357.0` 的 `account/read` 返回 `apiKey`，该版桌面端在这种登录方式下隐藏速度入口。模型目录已载入 Fast。
- **解法**：受支持的路径是先完成官方 ChatGPT 登录，再用 CC Switch 已开启的「非接管切换时保留官方登录」选项保留登录态。登录后是否出现闪电未验证。

- **问题**：CC Switch 选中了 `OpenAI Official`，第二次可以进入 Codex，但官方登录状态仍未建立。
- **原因**：现场核对时 Codex 本地接管仍开启，实测模型请求由「鸡你太美中转站」处理，Codex 登录状态仍为 API Key。
- **解法**：测试官方直连时先临时关闭 Codex 本地接管，再用 `codex login status` 核对账号状态。桌面登录弹窗再次报错时可尝试 `codex login --device-auth`。设备码登录须由本人完成，并需账号或工作区允许。登录方案未验证。

- **问题**：首次出现 `Connection for host ID local not found`，第二次可进入。
- **原因**：报错发生在桌面主进程查找 `local` 连接时。后续日志确认本地 app-server 握手成功、桌面启动成功。首次故障未复现，启动竞态是未验证的推测。
- **解法**：遇到同一报错时，核对后续是否有本地握手成功和桌面启动成功日志。永久修复未验证。

## 可复用内容

Codex 默认档位的 TOML 配置

```toml
service_tier = "fast"
```

模型目录检查和登录命令

```powershell
codex debug models
codex login status
codex login --device-auth
```
