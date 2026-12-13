---
title: "python-docx 生成中文 Word 交付文档：中文字体/表头重复/属性清空与 Word COM 页数校验"
date: 2026-12-12
domain: common
category: 03-通用/03-调试与验证
status: verified
severity: low
stack: [python-docx, Word COM, PowerShell, System.Drawing]
tags: [docx生成, 中文字体, eastAsia, 表头重复, 文档属性, Word页数]
---

# 问题：用 python-docx 批量生成中文 Word 交付文档，中文字体不生效 / 表头跨页不重复 / 文档属性暴露本机身份

> 场景：生成「需求规格说明书 / 软件测试报告 / 软件功能修正说明」三份 docx 交付物，需中文字体正确、表格跨页重复表头、文档属性不含本机用户名，且要拿到真实页数而非估算。

## 一句话结论

python-docx 默认只设 `run.font.name` 对中文无效（要走 `rPr.rFonts` 的 `eastAsia`）；表格跨页重复表头要写 `w:tblHeader`；`core_properties.author` 默认是 `python-docx`，交付前必须清空；页数/字数只能用 Word COM `ComputeStatistics` 实测，不能估。

## 触发条件与影响

- 项目或功能：双碳 GZ031 模块一/模块三交付文档生成
- 环境与版本：Python 3.15 + python-docx 1.2.0 + Microsoft Word（C2R）COM
- 触发条件：脚本化生成多页、多表、带代码块的中文 Word 文档并作为比赛/作业交付物
- 影响范围：字体回退、排版观感、文档元数据泄露、页数判断失准

## 复现步骤

1. 前置条件：`pip install python-docx` 成功，`import docx` 正常
2. 操作：`run.font.name = "宋体"` 后写入中文，用 Word 打开
3. 预期结果：中文显示宋体
4. 实际结果：中文仍是默认字体（西文字体生效、中文字体不变），因为 `font.name` 只写 `w:rFonts/@w:ascii`，中文走 `@w:eastAsia`

## 证据

```python
# 只设 font.name 时生成的 rPr 只有 ascii/hAnsi，缺 eastAsia
run.font.name = "宋体"
# 补这一行后 eastAsia 才被写入，中文才真正用宋体
run._element.rPr.rFonts.set(qn('w:eastAsia'), "宋体")
```

## 根因分析

- 已确认的根因：OOXML 的 `w:rFonts` 有 `ascii` / `hAnsi` / `eastAsia` 多个槽位，python-docx 的 `font.name` 只覆盖前两个；中文属 eastAsia 槽位，不设就不生效
- 排除过的假设：不是字体缺失（本机有宋体），不是 Word 版本问题
- 问题归属：工具默认行为，非环境故障

## 最小修复

三个函数覆盖最常见的三类需求：

```python
from docx.oxml.ns import qn
from docx.oxml import OxmlElement

def set_font(run, name="宋体", size=10.5, bold=False):
    run.font.name = name
    run.font.size = Pt(size)
    run.font.bold = bold
    run._element.rPr.rFonts.set(qn('w:eastAsia'), name)   # 关键：中文槽位

def set_repeat_header(row):                                # 表头跨页重复
    trPr = row._tr.get_or_add_trPr()
    el = OxmlElement('w:tblHeader'); el.set(qn('w:val'), "true"); trPr.append(el)

def set_cell_bg(cell, hexcolor):                           # 表头灰底
    tcPr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement('w:shd'); shd.set(qn('w:val'),'clear'); shd.set(qn('w:fill'), hexcolor)
    tcPr.append(shd)
```

文档属性清空（交付前必做，否则作者是 `python-docx`）：

```python
d = Document(path); cp = d.core_properties
for attr in ("author","last_modified_by","comments","title","subject","keywords","category"):
    setattr(cp, attr, "")
d.save(path)
```

## 验证记录

- [x] python-docx 重开自检：需求规格说明书 220 段/10 表/40 图，测试报告 63 段/17 表，修正说明 116 段/2 表
- [x] Word COM `ComputeStatistics`：43 页/5036 字、9 页/4323 字、12 页/2958 字（非估算）
- [x] 属性清空后从 zip 内重读 docx，`author == ''`
- [x] 禁用省略词扫描（略/同上/参考前面章节/TODO/XXX/待补）：三份均 CLEAN

## 可复用规则

1. 中文 docx 必须同时设 `font.name` 与 `rPr.rFonts` 的 `eastAsia`，缺一中文回退。
2. 多页表格的表头行必设 `w:tblHeader`，否则翻页后表头消失。
3. 交付 docx 前清空 `core_properties` 全部身份字段（作者默认是库名 `python-docx`）。
4. 页数/字数只信 Word COM `ComputeStatistics(2/0)`，不要用字数估算页数（WPS 与 Word 页数还会不一致）。
5. 表格单元格底纹用单元格级 `w:shd`，不要依赖表样式（嵌套表里表样式不生效）。

## 适用范围与不适用范围

- 适用：脚本批量生成中文 Word 报告/说明书/测试文档并交付
- 不适用：需要像素级分页控制的正式出版物（Word 流式排版不可控，改 LaTeX/Pandoc）；纯 txt/md 导出无需这套

## 剩余风险

- 缺宋体/Consolas 的机器打开会字体回退（本机中文 Word 未复现）
- Word 打开输出文件会更新 mtime（字节不变），按 mtime 判重的系统需注意
- 图片渲染质量依赖插入源 PNG 的分辨率，Word 不会增强

## 关联

- 相关记录：`03-通用/03-调试与验证/踩坑-docx排版判据只能用Word实转PDF逐页目视-python-docx.md`（同族：排版真伪只能靠 Word 实转 PDF 目视；本文补的是「生成期」的字体/表头/属性三个静默点）
- 相关记录：`03-通用/03-调试与验证/踩坑-openpyxl写的xlsx在Excel里行高被裁字.md`
- 相关代码、命令或文档：生成脚本 `G:\工程师教学方案\_work\deliverable_build\make_srs.py`、`make_reports.py`
