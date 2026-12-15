# 踩坑-gitclone直连GitHub被重置走本机代理加openssl跳校验

> 类型:踩坑
> 日期:2026-12-15
> 来源任务:`01_任务归档/2026-12-15_Codex用量监视器安装/`
> 适用:本机 git clone GitHub 仓库直连失败时

## 现象

`git clone https://github.com/<owner>/<repo>.git` 直连失败:

- 默认 schannel 后端:`RPC failed; curl 56 schannel: server closed abruptly (missing close_notify)` / `expected flush after ref listing`
- 换 openssl 后端:`OpenSSL SSL_read: error:0A000126:SSL routines::unexpected eof while reading, errno 10004`
- 即使 env 里有 `http_proxy`/`HTTPS_PROXY`,不加显式 `-c http.proxy` 仍可能失败。

## 根因

本机到 GitHub 的直连被重置(网络环境对 github.com 的 SNI/连接干扰);env 代理变量 git 不一定吃到,需显式指定。

## 解法

```powershell
git -c http.sslBackend=openssl -c http.proxy=http://127.0.0.1:<代理端口> -c http.sslVerify=false clone --depth 1 <url>
```

三件套:**走本机代理**(`http.proxy` 显式指向本机代理端口)+ **openssl 后端**(`http.sslBackend=openssl`)+ **跳证书校验**(`http.sslVerify=false`)。`--depth 1` 减小传输量、降低被中断概率。

## 边界

- `<代理端口>` 是当次本机代理实际监听端口(可用 `env | grep -i proxy` 或探测常用端口确认),**每次会话可能漂移**,不要写死。
- `http.sslVerify=false` 仅在可信源(如 github.com 官方仓库)临时绕过网络干扰时使用,不要对不可信来源用。
- 与既有条目 `经验-gitpush失败先判代理端口死活再选代理或直连`、`踩坑-git按URL写死代理端口端口漂移后env覆盖不了` 互补:那条讲 push 与端口漂移,这条讲 clone 直连被重置的后端+校验组合解法。
