---
title: "交付 zip 必须平铺打包（不套两层目录）并做四步自检"
date: 2026-12-12
domain: common
category: 03-通用/04-工程规范与安全
status: verified
severity: medium
stack: [python-zipfile, PowerShell Compress-Archive, python-docx]
tags: [交付打包, zip平铺, 完整性校验, 赛题交付, 四步自检]
---

# 规则：交付 zip 必须平铺打包（顶层不套目录）并做四步自检

> 场景：把比赛/作业交付物打成 zip（`系统需求分析.zip`、`系统部署测试.zip`、`应用系统开发.zip`），赛题明确「解压后不能是套了两层文件夹」，交错了该模块直接 0 分。

## 一句话结论

用 `Compress-Archive -Path "$dir\*"` 打交付包有把父目录一起卷进去的风险；改**逐文件 `relpath` 写入**保证顶层平铺，打完必须解压/读 `namelist()` 验证顶层无目录前缀，并跑四步自检。

## 触发条件与影响

- 项目或功能：双碳 GZ031 模块一/模块三交付 zip 打包
- 环境与版本：Python 3.15 zipfile / PowerShell 7 `Compress-Archive`
- 触发条件：把暂存目录下的多个文件/子目录打成单个交付 zip
- 影响范围：交付包结构错误 → 评分模块 0 分

## 复现步骤

1. 前置条件：暂存目录 `stage\系统需求分析\` 下有 `需求规格说明书.docx`、`产品原型.rp`
2. 操作：`Compress-Archive -Path "stage\系统需求分析\*" -DestinationPath "out\系统需求分析.zip"`
3. 预期结果：解压得到两个文件，无外层目录
4. 实际结果：不同 PS 版本对通配符展开行为不一致，存在把 `系统需求分析\` 目录本身打进包里的风险（解压变成 `系统需求分析\系统需求分析\...`）

## 证据

```python
# 平铺打包：逐文件写 relpath，顶层严格无目录前缀
def zipdir(src, dst):
    import os, zipfile
    with zipfile.ZipFile(dst, "w", zipfile.ZIP_DEFLATED) as z:
        for root, _, files in os.walk(src):
            for f in files:
                full = os.path.join(root, f)
                z.write(full, os.path.relpath(full, src))   # 关键：relpath 去掉外层目录
```

验证输出：
```
系统需求分析.zip -> ['产品原型.rp', '需求规格说明书.docx']
系统部署测试.zip -> ['双碳管理系统_API接口测试.jmx', '软件功能修正说明.docx', '软件测试报告.docx']
```

## 根因分析

- 已确认的根因：`Compress-Archive -Path "dir\*"` 的展开在部分版本会把目录项也纳入，导致顶层多一层；`zipfile.write(full, relpath)` 显式控制归档内路径，最稳
- 排除过的假设：不是压缩算法问题，不是文件名编码问题
- 问题归属：工具行为差异

## 最小修复

用上面的 `zipdir` 取代 `Compress-Archive`；若必须用 PS，打完立刻 `Expand-Archive` 到临时目录核对顶层。

## 验证记录

- [x] `zipfile.namelist()` 顶层无目录前缀（两个 zip 均通过）
- [x] `zipfile.testzip()` 返回 None（完整性）
- [x] 从 zip 内直接读 docx，`core_properties.author == ''`（属性已清）
- [x] 解压到临时目录，`Get-ChildItem -Recurse` 确认只有文件、无嵌套目录

## 可复用规则

交付 zip 打完必做四步自检：
1. `namelist()` 顶层无目录前缀（不套两层）。
2. `testzip()` 返回 None（无损坏）。
3. 从 zip 内读文档属性，确认敏感字段（作者等）已清。
4. 解压一次，`Get-ChildItem -Recurse` 确认无嵌套目录、文件数正确。

边界：仅适用「暂存目录 → 单层交付包」场景；需要保留内部子目录结构（如 `dist1/static/...`）时，`relpath` 会自然保留子目录，顶层仍只有 `dist1` 一层，符合要求。

## 适用范围与不适用范围

- 适用：赛题/作业交付 zip、文档包、多文件打包
- 不适用：需要特定压缩格式（7z/rar）或加密压缩的场景；超大包分卷

## 剩余风险

- zip 内文件名编码：Windows 默认用本地代码页，跨平台解压可能中文乱码；交付到 Windows 评分机通常无碍
- 大文件（如 85MB jar）用 `ZIP_DEFLATED` 压缩耗时，可对已压缩的 jar 用 `ZIP_STORED` 提速

## 关联

- 相关记录：`03-通用/03-调试与验证/经验-python-docx生成中文Word交付文档-字体表头与属性清空.md`（同批交付物的文档生成部分）
- 相关记录：`02-后端/10-部署与运维/经验-双碳GZ031竞赛端口口径与Nginx三站部署速查.md`（同赛项 `应用系统开发.zip` 打包）
- 相关代码、命令或文档：`G:\工程师教学方案\_work\deliverable_build\finalize.py`
