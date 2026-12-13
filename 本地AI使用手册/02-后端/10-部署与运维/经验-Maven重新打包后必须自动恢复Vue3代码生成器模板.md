---
title: "Maven 重新打包后必须自动恢复 Vue3 代码生成器模板"
date: 2026-12-12
domain: backend
category: "部署与运维"
status: verified
severity: high
stack: [Maven, carbon-generator, Vue3, 代码生成器]
tags: [mvn clean package, Vue2 回退, 自动补丁]
---

# 问题：Maven 重新打包后必须自动恢复 Vue3 代码生成器模板

## 一句话结论

`mvn clean package` 会把内嵌 `carbon-generator` 恢复成 Vue2 模板。用 `打包后端.ps1`（先 `mvn clean package -DskipTests`，成功后自动调补丁脚本）把生成器自动换回 Vue3，不要每次手动补。

## 触发条件与影响

- 项目：双碳后端 carbon.jar 内嵌 `carbon-generator-1.0.0.jar`。
- 影响：重新打包后，代码生成页生成的又是 Vue2，与 Vue3 工程不兼容。

## 复现步骤

1. 给 jar 打过 Vue3 模板补丁后，执行 `mvn clean package`。
2. 检查 `vm/vue/index.vue.vm`，回到 Vue2（`@keyup.enter.native`、`dict.type.xxx`）。

## 根因分析

- Maven 重新构建时从内嵌依赖的原版 `carbon-generator` 重新打包，覆盖了之前的模板补丁。

## 最小修复

- 用 `打包后端.ps1` 包装构建：先 `mvn clean package -DskipTests`，成功后自动执行 `auto_patch_after_package.py` 把 `vm/vue/index.vue.vm` 替换为 Vue3 模板。
- 不推荐 exec-maven-plugin：本机离线无该插件，会构建失败。
- **2026-12-13 补充**：脚本已扩展为同时恢复 `vm/xml/mapper.xml.vm`（修 `isInsert/isEdit` 过滤），并把修复后的生成器同步到 Maven 仓库 `~/.m2/.../carbon-generator-1.0.0.jar`，因为 IDE 启动时读的是 Maven 仓库那份。详见 [[踩坑-代码生成器勾选丢失是模板缺edit与required判断且IDE与jar双份生成器]]。

## 验证记录

- [x] 实际运行 `打包后端.ps1`，`BUILD SUCCESS` 后自动打补丁。
- [x] `/tool/gen/preview/1` 返回 `<script setup>` + ElMessage + listPlan/getPlan，确认输出 Vue3。

## 可复用规则

- 任何给 jar 内嵌模板打过补丁的项目：重新打包后必须验证模板是否被覆盖；用构建后自动补丁脚本兜底。
- 验证方式：解包内嵌生成器，检查 `vm/vue/index.vue.vm` 是否 `<script setup>`。

## 适用范围与不适用范围

- 适用：carbon-generator 等内嵌代码生成器的 Spring Boot fat jar。
- 不适用：没有自定义生成器模板的项目。

## 剩余风险

- 若绕过 `打包后端.ps1` 直接用裸 `mvn clean package`，仍需手动补一次。

## 关联

- 相关任务：`01_任务归档/2026-12-12_双碳教学工程结构与生产交付收口`
- 相关脚本：`06-练习工程/00-四套工程/<版本>/打包后端.ps1`、`_work/vm_v3_project/auto_patch_after_package.py`
