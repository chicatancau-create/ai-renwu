---
title: "PowerShell 两个隐蔽坑：变量大小写不敏感重名 + 命名参数转发要用 hashtable splat"
date: 2026-12-13
domain: common
category: "调试与验证"
status: verified
severity: medium
stack: [PowerShell]
tags: [PowerShell, switch参数, 变量重名, splat, 参数转发]
---

# 踩坑：PowerShell 两个隐蔽坑——变量大小写不敏感重名、命名参数转发用错 splat

## 一句话结论

① PowerShell 变量名**大小写不敏感**，`[switch]$Missing` 和局部 `$missing` 是同一个变量，把数组赋给它就报 `Cannot convert "System.Object[]" ... to SwitchParameter`；② 转发命名参数用**数组 splat**（`@args` / `@arr`）会被当成位置参数，`-Month` 被当值传进去；必须解析成 **hashtable** 再 splat。

## 触发条件与影响

- 项目或功能：`脚本库/00_工作区治理/`（index.ps1、workspace.ps1 调度器）
- 环境与版本：PowerShell 7
- 触发条件：脚本里有 `[switch]$Xxx` 参数，又在函数体用同名小写局部变量；或调度器要把 `-Name value` 原样转发给子脚本
- 影响范围：脚本直接报错或参数错位，功能不可用

## 复现步骤

坑 1：
1. 定义 `param([switch]$Missing)`，函数体写 `$missing = @(...)`。
2. 运行脚本。
3. 预期：正常。
4. 实际：`Cannot convert the "System.Object[]" value ... to type "System.Management.Automation.SwitchParameter"`。

坑 2：
1. 调度器 `param([Parameter(ValueFromRemainingArguments)]$Rest)`，执行 `& $child @Rest`。
2. 调用 `workspace.ps1 archive -Month 2026-10`。
3. 预期：子脚本收到 `Month=2026-10`。
4. 实际：子脚本把 `-Month` 当成第一个位置参数的值（`$Month` 收到字符串 `-Month`）。

## 证据

- 坑 1 报错：`Cannot convert the "System.Object[]" value of type "System.Object[]" to type "System.Management.Automation.SwitchParameter"`，定位到 `$missing = @(...)` 那一行。
- 坑 2：`-Month 需为 YYYY-MM，收到：-Month`。
- 修复后：`workspace.ps1 index`、`archive -Month 2026-10` 均正常。

## 根因分析

- 已确认的根因：PowerShell 变量名大小写不敏感（`$Missing`≡`$missing`），switch 类型变量被赋数组即报转换失败；数组 splat 语义是「按位置逐个传参」，不解析 `-Name` 为参数名。
- 排除过的假设：不是编码问题，不是子脚本参数声明问题。
- 问题归属：本次编写引入。

## 最小修复

坑 1：局部变量改名，避开 switch 参数名（如 `$missing` → `$notIndexed`）。

坑 2：把剩余令牌解析成 hashtable 再 splat：
```powershell
function ConvertTo-ParamHashtable([string[]]$Tokens) {
    $h = @{}; $i = 0
    while ($i -lt $Tokens.Count) {
        $t = $Tokens[$i]
        if ($t -match '^-([A-Za-z]\w*)$') {
            $name = $Matches[1]
            if ($i + 1 -lt $Tokens.Count -and $Tokens[$i+1] -notmatch '^-') {
                $val = $Tokens[$i+1]
                if ($val -match ',') { $h[$name] = @($val -split ',') } else { $h[$name] = $val }
                $i += 2
            } else { $h[$name] = $true; $i++ }
        } else { $i++ }
    }
    return $h
}
$params = ConvertTo-ParamHashtable $Rest
& $child @params
```

## 验证记录

- [x] 改名后 `index` 组件正常输出
- [x] hashtable splat 后 `archive -Month 2026-10 -Apply` 正确绑定
- [x] `check-workspace.ps1` FAIL 0

## 可复用规则

1. PowerShell 里 `[switch]$Foo` 与任何大小写变体 `$foo` 是同一变量，函数体不要再用同名小写变量。
2. 转发命名参数一律用 **hashtable splat**（`@hash`），不要用数组 splat（`@arr` / `@args`）转发 `-Name value`。
3. 解析剩余参数时，值以 `-` 开头的要当新参数名而不是值；逗号分隔多值按需 split。
4. 判断 switch 绑定异常，先查同名局部变量。

边界：本规则针对 PowerShell 函数/脚本参数；调用原生 exe 时参数是原始字符串，不受此限。

## 适用范围与不适用范围

- 适用：PowerShell 脚本参数设计、调度器转发、含 `[switch]` 的组件。
- 不适用：其他语言；纯位置参数且无命名参数的简单脚本。

## 剩余风险

hashtable 解析器不处理引号内空格、负数、数组显式写法等复杂 CLI；复杂场景直接让子命令自己解析 `$args`。

## 关联

- 相关记录：[[规则-工作区治理用主程序加可插拔组件]]
- 相关代码、命令或文档：`G:\AIrenwu\脚本库\00_工作区治理\lib\Workspace.psm1`、`components\index.ps1`、`workspace.ps1`
