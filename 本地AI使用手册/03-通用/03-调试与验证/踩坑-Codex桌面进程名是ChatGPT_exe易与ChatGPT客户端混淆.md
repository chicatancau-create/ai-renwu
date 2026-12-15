# 踩坑-Codex桌面进程名是ChatGPT_exe易与ChatGPT客户端混淆

> 类型:踩坑
> 日期:2026-12-15
> 来源任务:`01_任务归档/2026-12-15_Codex用量监视器安装/`
> 适用:本机 Codex 桌面版(Store 包 `OpenAI.Codex`)的进程识别、优雅退出、第三方插件注入

## 现象

用户刷到「Codex Usage Monitor」想「装到 ChatGPT 上」;排查进程时发现本机跑的是 `ChatGPT.exe`,容易误以为装了 OpenAI 的 ChatGPT 客户端。

## 根因

- **Codex 桌面版的进程名就是 `ChatGPT.exe`**(OpenAI 把 Codex 桌面端做成 ChatGPT 系应用)。脚本里 `Get-Process ChatGPT` 指的是 Codex,不是 ChatGPT 网页版/客户端。
- 本机**没有装独立的 ChatGPT 桌面客户端**(查 `Get-AppxPackage *ChatGPT*` 无果)。
- 「Codex Usage Monitor」这类工具是 **Codex 桌面客户端专用**:读本地 Codex 会话日志、给 Codex 界面加统计面板,与 ChatGPT 客户端/网页版**不兼容**。

## 解法 / 判据

1. 看到 `ChatGPT.exe` 进程,先确认它是不是 Codex:查 `Get-AppxPackage -Name 'OpenAI.Codex'`,有则是 Codex 桌面版。
2. 别被进程名误导以为装了 ChatGPT 客户端——二者是不同应用。
3. 给 Codex 装的界面插件,不能装到 ChatGPT 客户端/网页版上。

## 连带坑:Electron 优雅关闭无效

- 对 Codex 这类 Electron 应用逐进程 `CloseMainWindow()`,5 秒后进程仍全在(本次 10 个全留)。
- 根因:托盘/后台驻留使主窗口关闭消息被忽略。
- 解法:**用户手动从托盘退出**最干净;或确认后 `Stop-Process` 强杀(会丢未发送草稿,须先经用户同意)。

## 边界

- 进程名对应关系是本次实测本机 Store 版 Codex 的结论;若 OpenAI 日后改进程名或推出独立 ChatGPT 桌面版,需重新核实。
- 强杀进程属破坏性操作,须先列清单请用户确认。
