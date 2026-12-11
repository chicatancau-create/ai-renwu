---
name: 第三方 API key 处理规则（Jules 保险库已于 2026-11-25 删除）
description: 处理用户持有的第三方 API key;判断本机是否还有密钥保险库;清理凭据明文残留
metadata:
  type: project
  category: event_information
  source: auto
  keywords: Jules, DPAPI, 脱敏, 凭据管理
---

**⚠️ 2026-11-25 收尾：Jules 这条通道已彻底废弃。** 用户要求清除全部相关产物，已实测删除：
`C:\Users\Admin\.gkeys\`（`securevault.py` / `jules.py` / `scan-exposure.py` / `scrub-exposure.py` /
`make-identity.py` / `batch1.py` / `vault\*.bin`，只留下不属于我的 `mysql.txt`）、
`E:\AI-KEY-ID\`（身份卡与 manifest）、`D:\Qt`（1.9 GB）、`D:\cw-native` 联接、
归档夹 `G:\AIrenwu\01_任务归档\2026-10-09_Jules应用端体检\`。
DPAPI 密文删除后 4 把 key 在本机已不可解出。删前已跑 `scrub-exposure.py --apply`：除当前会话记录外无明文命中。
下面第 1–5 条仍是持有第三方 key 时的通用做法；但**保险库脚本本身已不存在，别再去找或指望 `list/verify/get`**。

1. **只存在仓库之外**：绝不写进任何 git 工作树、`.env`、脚本常量、README、注释、commit message。
2. **脚本从文件取 key，不要把 key 当命令行参数传** —— 命令行会进 shell 历史、进程列表和 CI 日志。
3. **任何输出/日志/报错只打印后 6 位**；区分多把 key 也用后缀，不用前缀。
4. **不往任何网页表单、第三方诊断服务、粘贴站提交 key**。
5. **对话记录会落明文**（`~\.qoder\projects\**\*.jsonl`、`~\.qoder\logs\**`、
   PSReadLine 的 `ConsoleHost_history.txt`）；处置是按密钥形状正则就地脱敏，会话结束后再清最后一份。
6. **DPAPI 的代价**：密文与当前 Windows 账户绑定，重装系统/换用户/拷 `.bin` 到别的机器都解不出来。
7. **别把「让用户粘贴密钥」设计成要他自己敲命令的流程**；给隐藏输入时必须写清「先回车跑命令、等出现提示语再粘」，
   事后主动查 PSReadLine 历史（只报命中行数与路径，绝不打印内容），并建议吊销重发。
8. **git 的 PAT 走 Windows 凭据管理器**（`git credential approve` → GCM），不落 `.gkeys` 明文文件。
9. **用户发来的截图里可能带明文密码/验证码**：不复述、不记录、不写进任何文件；一句话提醒改密开 2FA，然后继续干活。

**Why:** `iam.serviceAccountKeyExposureResponse` 自 2024-06-16 起不设置也默认 `DISABLE_KEY`，
检测到公开泄露即自动停用；Jules/AI Studio 的 key 页面也写着 abuse auto-detection 会自动禁用泄露密钥。
Google 同时声明不保证能检测到泄露，所以不能指望"没被抓到就没事"。
