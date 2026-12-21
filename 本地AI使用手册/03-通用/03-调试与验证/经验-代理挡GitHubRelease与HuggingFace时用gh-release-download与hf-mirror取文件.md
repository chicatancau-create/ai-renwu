---
title: "经验：GitHub Release 下载被代理挡时用 gh release download；HuggingFace 权重用 hf-mirror 手动落缓存"
date: 2026-12-21
domain: common
category: 03-通用/03-调试与验证
status: verified
severity: medium
stack: [Windows, GitHub CLI, HuggingFace, Python]
tags: [代理, GitHub Release, gh release download, hf-mirror, HuggingFace, SHA256, zstd]
---

# 经验：代理环境下从 GitHub Release 与 HuggingFace 取大文件

## 一句话结论

本机浏览器/Invoke-WebRequest 走代理时，GitHub Release 资产（objects.githubusercontent.com）与 huggingface.co 常 502 或超时；但 `gh release download` 与 `hf-mirror.com` 可用。取完必须核 SHA256 或确认文件被目标程序成功加载。

## 触发条件与影响

- 场景：安装/调研开源项目需要下载 release 二进制或模型权重（本次 jcode v1.11.7 exe、GNM v4 head 权重、LLVM-C.dll）。
- 现象：`Invoke-WebRequest` 对 release 资产报 proxy tunnel 502；curl 直连 huggingface.co 超时；GNM 默认 HTTP 源硬编码 huggingface.co（不读 HF_ENDPOINT）报 `urlopen error Tunnel connection failed: 502`。

## 操作步骤

1. GitHub Release：
   - `gh release download <tag> -R <owner>/<repo> -p <asset> -p SHA256SUMS -D <目录> --clobber`
   - `Get-FileHash <asset> -Algorithm SHA256` 与 SHA256SUMS 中对应行比对一致后再使用。
   - 安装器若只支持从 GitHub 拉取，可传本地文件参数（jcode 安装脚本 `-ArtifactExePath <本地exe> -Version <tag>`）。
2. HuggingFace 权重：
   - `curl.exe -sS -L -o <目标路径> "https://hf-mirror.com/<repo>/resolve/main/<文件相对路径>"`（如 google/gnm-v4 的 v4_0/gnm_head.npz）。
   - GNM 缓存目录结构：`GNM_CACHE_DIR\<版本目录>\<模型文件>`（本次 `v4_0\gnm_head.npz`，51.3MB）；放好后 from_remote 直接命中缓存不再联网。
3. .tar.zst 解压：
   - Windows 自带 bsdtar 解 LLVM 便携包时报 `Zstd decompression failed: Frame requires too much memory for decoding`；
   - 用 Python zstandard：`ZstdDecompressor(max_window_size=2**31)` + `stream_reader` + `tarfile.open(fileobj=reader, mode="r|")` 流式读取，只取目标文件（LLVM-C.dll 70.7MB）。

## 证据

- jcode：下载 exe 的 SHA256 与 SHA256SUMS 一致；安装后 `jcode --version` 返回 v1.11.7。
- GNM：hf-mirror 下载 gnm_head.npz 51.3MB；加载成功，模板 17821 顶点 / 35324 面，导出 OBJ 1.27MB。
- LLVM：Python 提取 LLVM-C.dll 70.7MB 后 `mitsuba.set_variant('llvm_ad_rgb')` 通过。

## 根因分析

- 已确认：代理对部分域名/资产 CDN 返回 502；GNM 的 HTTP 源不读 HF_ENDPOINT。
- 排除：不是文件不存在（gh API 与镜像均能取到）。

## 可复用规则

1. 下载失败先分域：gh api 通 → 用 gh release download；huggingface.co 不通 → 改 hf-mirror.com。
2. 任何手动下载的二进制先核 SHA256；模型文件以目标程序能加载为准。
3. .tar.zst 在 Windows 解压报窗口内存不足 → 用 Python zstandard 放宽 max_window_size。

## 适用范围与不适用范围

- 适用：本机代理环境下的 GitHub Release / HuggingFace 下载与 .tar.zst 解压。
- 不适用：直连可用的网络环境；有官方镜像/内置下载器的项目优先用官方途径。

## 剩余风险

- 镜像站内容未经官方签名校验，只适合公开模型权重；敏感或需签名的文件走官方渠道。

## 关联

- 相关记录：[[经验-gitpush失败先判代理端口死活再选代理或直连]]
- 相关分类：03-通用/03-调试与验证
- 相关文档：01_任务归档\2026-12-21_GitHub精选评估与磁盘健康复查\01_报告\2026-12-21_GitHub精选评估与磁盘健康复查.md
