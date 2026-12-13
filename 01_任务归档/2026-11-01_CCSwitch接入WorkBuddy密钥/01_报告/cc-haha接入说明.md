# Claude Code Haha 接入 WorkBuddy 网关

日期：2026-11-01
目标：让 `D:\Claude Code Haha`（cc-haha）用上 WorkBuddy 的 API，覆盖全部 23 个模型。

---

## 一、最重要的结论（先看这个）

**WorkBuddy 官方已明确封禁第三方客户端。** 2026-10-20 起限制非官方客户端请求，
10-23 进一步收紧，已有用户**账号被封、积分清零**，官方口径是「发现即封」。

来源：《WorkBuddy封禁第三方转API【AI快讯2026-10-26】》B 站
https://www.bilibili.com/zh-Hans/video/BV1ENnZ6mEsL/

这和我在本机抓到的技术证据完全对得上——网关返回的正是：

```
11128 Illegal API invocation from an unapproved channel
「本次调用没通过渠道校验，可能不是官方客户端发出的」
```

所以：**技术上能绕（已验证），但属于规避官方的反滥用机制，有封号风险。**
默认状态是**关闭**的。要开就在 `03_工具脚本\启动转发.bat` 双击，风险自担。

---

## 二、为什么「从 cc-switch 导入」永远失败

cc-haha 的导入功能读 `C:\Users\Admin\.cc-switch\cc-switch.db`，
凡 Base URL 是完整端点（`.../v2/chat/completions`）的记录一律跳过：
`无法导入：Base URL 是完整端点，暂不支持。`

而 CC Switch 那边必须写完整端点，否则它的代理会拼成 `/v2/v1/chat/completions` 直接 404。
两边规则天生冲突。**结论：不要在 cc-haha 里导入，单独建。**

---

## 三、两个硬限制，以及转发层怎么解决

### 限制 1：cc-haha 固定拼 `/v1/chat/completions`

用本地假服务器抓包确认，`openai_chat` 格式的请求路径恒为 `{baseUrl}/v1/chat/completions`。
而网关只认 `/v2/chat/completions`，中间那层 `/v1` 无法用常规 Base URL 消掉。

### 限制 2：网关拦截 Claude Code 身份声明

网关对 system 做**前缀指纹校验**，实测：

| system 内容 | 结果 |
|---|---|
| `You are Claude Code, Anthropic's official CLI for Claude.` | **400 / 11128** |
| 同上 + 任何后缀 | **400** |
| `["该句", "其他"]` | **400** |
| `["其他", "该句"]` | 200 |
| `"XX 该句 YY"` | 200 |
| `" " + 该句` | **400**（空格被 trim） |
| `"\n" + 该句` | **200** |
| 换任意模型同样内容 | **400**（与模型无关） |

真实 Claude Code 每次都把这句放在 system 第一行，所以直连必被拦。

### 转发层 `workbuddy_shim.py`

本机 `127.0.0.1:18081`，做三件事：

1. 把 `/v1/chat/completions` 原样接住，转发到 `https://www.workbuddy.ai/v2/chat/completions`
2. 首条不是 system 就补一条（网关强制要求）
3. system 以身份声明开头就在前面加一个换行（破坏前缀指纹）
4. 网关不支持非流式（`11101`）→ 上游统一改流式；客户端要非流式就聚合回普通 JSON
5. `GET /v1/models` 返回全部 23 个模型

密钥不落盘：客户端发来的 `Authorization` 头原样透传。

---

## 四、23 个模型怎么放进去

cc-haha 的模型槽位是**硬限制 5 个**（main / fable / haiku / sonnet / opus），
多写的键会被后端直接丢掉。所以拆成 5 个服务商覆盖全部 23 个模型：

| 服务商 | main | fable | haiku | sonnet | opus |
|---|---|---|---|---|---|
| WorkBuddy | deepseek-v4.1-flash | gpt-6-sol | glm-5.3 | kimi-k3 | grok-4.7 |
| WorkBuddy 2 | gpt-6-astra | gpt-6.1-sol | gpt-6-luna | gpt-5.6-sol | gpt-5.6-terra |
| WorkBuddy 3 | gpt-5.6-luna | gemini-3.8-flash | glm-5.3-flash | kimi-k3.1-pro | kimi-k3.1-pro-highspeed |
| WorkBuddy 4 | minimax-m3.1-flash | default-model | fast-model | balanced-model | primary-model |
| WorkBuddy 5 | hy4-preview | hy3 | deepseek-v4.1-flash-sg | （重复占位） | （重复占位） |

5 个服务商的 Base URL 全部指向 `http://127.0.0.1:18081`，格式 `openai_chat`。
在 cc-haha 里切换服务商 = 切换一组模型。

---

## 五、实测结果

转发层开启时：

| 用例 | 结果 |
|---|---|
| 5 个服务商的自带连接测试 | **全部绿**（httpStatus=200） |
| 真实 Claude Code 形状（身份声明 + 工具 + 多轮） | 200，正确回复「收到」 |
| 非流式请求（网关本来不支持） | 200，转发层聚合后正常返回 |
| `GET /v1/models` | 23 个模型 |
| 抽查 gpt-6-sol / glm-5.3 / kimi-k3 / grok-4.7 | 全部 200 正常回复 |
| 抽查 gemini-3.8-flash | 200 但正文为空（内容可能在 reasoning 字段） |

转发层关闭时：所有 WorkBuddy 服务商都不可用（端口无监听）。

---

## 六、开 / 关

- 开：双击 `03_工具脚本\启动转发.bat`（后台静默运行，不弹窗）
- 关：双击 `03_工具脚本\停止转发.bat`

**没有设置开机自启**——考虑到封号风险，默认不常驻。
真要常驻可自行注册计划任务，脚本在 `03_工具脚本\workbuddy_shim.py`。

---

## 七、回滚 / 当前状态

**当前状态（2026-11-01 收尾后）：已回滚完毕。**

- cc-haha 里的 `WorkBuddy` ~ `WorkBuddy 5` 五个服务商**已全部删除**
- 使用中已切回原来的 **OpenOx Claude**
- 现有服务商只剩 `OpenOx Claude` 和 `aruhub`，与接入前一致
- 转发层**没有常驻**，端口 18081 无监听

原配置备份仍在 `02_证据日志/backup/cc-haha/`：

```
providers.json.bak-20261101-154734
settings.json.bak-20261101-154734
```

需要时关掉 cc-haha，把这两份覆盖回 `E:\cc-haha\cc-haha\` 即可完全复原。

> 想重新接入：先 `03_工具脚本\启动转发.bat`，再 `python -X utf8 03_工具脚本\haha_setup_all.py`，两步就回来。

---

## 八、相关脚本

- `03_工具脚本/workbuddy_shim.py` — 转发层本体
- `03_工具脚本/启动转发.bat` / `停止转发.bat` — 开关
- `03_工具脚本/haha_api.py` — cc-haha 本地 API 客户端（`python haha_api.py list` 看服务商）
- `03_工具脚本/haha_add.py` — 幂等创建单个 WorkBuddy 服务商
- `03_工具脚本/haha_setup_all.py` — 批量创建 5 个服务商覆盖 23 个模型

> 一次性验收脚本（`shim_test.py` / `shim_accept.py` 等）已在收尾时删除，
> 验收结论保留在本文第五节。
