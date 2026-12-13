---
title: "双碳 GZ031 竞赛端口口径与 Nginx 三站部署速查"
date: 2026-12-12
domain: backend
category: "部署与运维"
status: verified
severity: medium
stack: [SpringBoot, MySQL-8, Redis, Nginx, Vue-CLI4]
tags: [gz031, nginx, port, deployment, carbon]
---

# 经验：双碳 GZ031 竞赛端口口径与 Nginx 三站部署速查

## 一句话结论

GZ031 竞赛六条任务**不规定后端端口**，只要求打成 `carbon.jar`、三个前端分别占 8088/8081/8080 由 Nginx 部署、提交 `应用系统开发.zip`；后端端口（本项目 9090）藏在 Nginx `/prod-api` 反代后面。部署后必须验到「业务接口有真实数据」，只验登录 200 不够。

## 触发条件与影响

- 项目或功能：双碳管理系统 GZ031 赛项部署
- 环境与版本：JDK1.8 / Node16.20.2 / MySQL8.0 / Nginx1.30.8 / Redis
- 触发条件：按竞赛任务要求做模块二全链路交付
- 影响范围：交付形态分（三站 80xx + jar + 三 dist + zip）

## 端口口径

| 服务 | 端口 | 来源 |
|---|---|---|
| 后端 carbon.jar | 9090 | 项目文档自定（竞赛不规定），藏 Nginx 后 |
| 管理端 dist1（Nginx） | 8088 | 竞赛要求 |
| 用户端 dist2（Nginx） | 8081 | 竞赛要求 |
| 可视化 dist3（Nginx） | 8080 | 竞赛要求 |

- **改后端端口**：只改 `carbon-admin/src/main/resources/application.yml` 的 `server.port`；但已打的 jar 里固化旧端口，要么 `mvn clean package` 重打，要么启动 `java -jar carbon.jar --server.port=9091` 覆盖；**Nginx 三处 `proxy_pass http://127.0.0.1:9090/;` 要同步改**，否则 `/prod-api` 502。
- **前端 dev `ECONNREFUSED`**：先查 `vite.config.js` 代理 target 端口 vs 后端实际监听端口；最快发现「注释/README 写 A、代码写 B」的口径分裂。

## 复现步骤 / 部署链路

```
① 导库  → ② mvn clean package -DskipTests 出 carbon.jar  → ③ Node16 build dist1/dist2/dist3
→ ④ 铺/配 Nginx（备份原 conf）→ ⑤ 起 jar + nginx  → ⑥ 四层验证 → 打 应用系统开发.zip
```

## 证据

- 三站 `http://127.0.0.1:{8088,8081,8080}/` 全部 HTTP 200
- `POST /prod-api/login`（admin/admin123）返回 `{"code":200,"token":"<已脱敏>"}`
- `GET /prod-api/mes/factory/list` 返回 `total:22` 真实数据；`GET /prod-api/getInfo` 返回 `permissions:["*:*:*"]`
- `应用系统开发.zip` 87.3 MB，顶层 carbon.jar/carbon.sql/dist1/dist2/dist3，条目 490
- 赛规 `root/123456` 连不上：`ERROR 1045 Access denied`；仅本机可用账号 `<已脱敏>`

## 根因分析

- 「端口老是错」根因：同一练习工程前后端各写各的端口、注释/README 与代码口径分裂，无自动同步。
- 问题归属：环境或依赖 + 文档口径

## 最小修复

统一到「后端 9090 + 前端 80xx」，所有 9091 残留改 9090；竞赛部署按六步链路执行（详见关联手册与部署手册）。

## 验证记录

- [x] 构建：carbon.jar 85MB，三 dist 均含 index.html
- [x] 启动：`Started CarbonApplication`，9090 HTTP 200
- [x] 端到端：经 Nginx 走完整登录 + 业务接口有数据
- [ ] 数据库 root/123456：未验证（连不上）

## 可复用规则

1. 竞赛六条只查「jar + 三个 80xx 站 + zip」，后端端口自由。
2. 部署验证必须到「业务接口有真实数据」层，不能只验登录 200（登录 200 但业务空表也算失败）。
3. 交付包顶层必须是 `carbon.sql / carbon.jar / dist1 / dist2 / dist3` 五件，三个 dist 不能都叫 dist。
4. 改后端端口 = yml（或 `--server.port`）+ Nginx `proxy_pass` 同步。
5. 部署时可先停 IDEA 里的练习后端，改用交付 jar 起，保证「被验证的是交付物本身」；验证完按用户要求停掉进程。

## 适用范围与不适用范围

- 适用：GZ031 双碳赛项；同类「后端 + 多前端 + Nginx 反代」的部署
- 不适用：容器化/云部署；前端若换成 history hash 模式另需调 `try_files`

## 剩余风险

- 赛规 root/123456 未在本机验证；比赛机若强制该账号需重设或改 `application-druid.yml`。
- 进程部署完已停，重新演示需重起后端和 nginx。

## 关联

- 相关记录：[[踩坑-PATH设Node16无效须绝对值直跑vue-cli-service且老项目加legacy-peer-deps]]
- 相关分类：02-后端/10-部署与运维
- 相关代码、命令或文档：`G:\工程师教学方案\01-总览\03-比赛部署手册-Nginx三站.md`、`01-总览\nginx-carbon.conf`、任务归档 `01_任务归档\2026-12-12_双碳Nginx三站部署与交付打包`
