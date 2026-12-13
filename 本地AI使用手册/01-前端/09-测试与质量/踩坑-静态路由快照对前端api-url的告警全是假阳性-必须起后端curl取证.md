---
title: "静态路由快照对前端 api url 的 313 条告警全是假阳性：快照本身不全，必须起后端 curl 取证"
date: 2026-12-13
domain: frontend
category: "测试与质量"
status: verified
severity: medium
stack: [vue3, vite, axios, spring-boot]
tags: [假阳性, 静态扫描, 路由快照, 接口联调, 对抗式审查, curl取证]
---

# 问题：静态扫描说「313 条前端 api url 不在后端路由快照」，实际一条都没断

## 一句话结论

拿后端路由快照去比对前端 `api/*.js` 里的 `url:`，扫出 313 条"断链"，**全部是快照不全造成的假阳性**。真正该信的是「起后端 + 登录取 token + curl 每个可疑 url 看 HTTP 200」，而不是静态字符串比对。

## 现象

对一个 Spring Boot + Vue3 项目做全量静态审查：后端路由快照 `_routes_verb.json` 收了 453 条（形如 `"GET /mes/apply/*"`），前端三套 `src/api/**/*.js` 里的 `url:` 字段逐条比对，报 **313 条"url 不在后端路由快照"**，看起来像大面积接口断链、三套前端全废。

## 根因：快照本身缺三类端点

1. **详情/操作路径快照只收通配**：后端 `@GetMapping("/{id}")` 在快照里被归一化成 `/mes/apply/*`，而前端 api 写的是 `/mes/apply/`（尾部斜杠占位，运行时才拼 id），字符串不相等 → 误判缺失。
2. **快照漏收整类控制器**：`tool/gen/*` 来自 `carbon-generator` 模块的 `GenController`，扫路由脚本没纳入这个模块；`/logout` 是 `SecurityConfig.java` 里 `httpSecurity.logout().logoutUrl("/logout")` 配的，不是 Controller 注解，扫描器根本扫不到。
3. **方法级 Mapping 漏收**：`/monitor/job/list`、`/monitor/job/run`、`/monitor/cache/getKeys` 等只存在于 `@XxxMapping` 方法上，快照脚本只抓了部分。

## 取证（别信快照，起后端实测）

```bash
TOKEN=$(curl -s -X POST http://localhost:9190/login \
  -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"admin123"}' \
  | python -c "import sys,json;print(json.load(sys.stdin)['token'])")

curl -s -o /dev/null -w "%{http_code}\n" \
  "http://localhost:9190/tool/gen/list?pageNum=1&pageSize=10" -H "Authorization: Bearer $TOKEN"   # 200
curl -s -o /dev/null -w "%{http_code}\n" \
  "http://localhost:9190/system/user/userList" -H "Authorization: Bearer $TOKEN"                 # 200
curl -s -o /dev/null -w "%{http_code}\n" -X POST \
  "http://localhost:9190/logout" -H "Authorization: Bearer $TOKEN"                                # 200
```

三个"快照里没有"的端点全部真实可达。前端 api 的 url 没有断链。

## 正确口径（可复用）

- **静态扫描只用来产生"可疑清单"，不用来下"断链"结论**。命中"不在快照"不等于断链。
- 对每个可疑 url：① 归一化（去掉尾部斜杠占位、把 `/*` 当通配）；② 起后端 + token，直接 curl 看 HTTP 200；③ 注意本项目**未登录时 HTTP 也是 200，401 只在响应体 `code` 里**，所以还要看响应体 `code==200`。
- 快照要标"生成日期 + 覆盖哪些模块"，过期快照（如本项目 2026-12-01 生成、漏了 generator 模块和 SecurityConfig）看到"缺失"先怀疑快照。

## 适用范围

- 适用：任何"用路由快照 / OpenAPI 快照 / 接口清单"去静态校验前端 api url 的审查。
- 不适用：快照是运行时从真实后端 dump 且覆盖全模块的情况——那种可以直接信，但仍建议抽几条 curl 复核。

## 关联

- 同源经验：[[01-前端/09-测试与质量/踩坑-自写CDP探针的七种假阳性-真浏览器取证|自写 CDP 探针的七种假阳性]]——判据本身要先被证明会失败。
- 项目踩坑：`工程师教学方案\01-总览\04-踩坑清单.md` 坑 39。
