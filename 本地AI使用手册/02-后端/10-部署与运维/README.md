# 部署与运维

适合记录环境配置、容器、进程、发布、健康检查、备份、回滚和运行手册问题。

## 记录

- [[经验-双碳GZ031竞赛端口口径与Nginx三站部署速查]]（verified，2026-12-12）— GZ031 竞赛六条任务**不规定后端端口**，只查「carbon.jar + 三个 80xx 站（8088/8081/8080）+ 应用系统开发.zip」；后端 9090 藏 Nginx `/prod-api` 后。改后端端口＝`application.yml` 的 `server.port`（或 `--server.port` 覆盖）+ Nginx 三处 `proxy_pass` 同步。部署验证必须到「业务接口有真实数据」层（如 `mes/factory/list` 的 total），只验登录 200 不够；三个 dist 不能同名。含赛规 root/123456 本机连不上的未验证项。

- [[经验-Maven重新打包后必须自动恢复Vue3代码生成器模板]]（verified，2026-12-12）— `mvn clean package` 会把内嵌生成器恢复成 Vue2，用 `打包后端.ps1` 构建后自动打回 Vue3，不用每次手动补

- [[踩坑-代码生成器勾选丢失是模板缺edit与required判断且IDE与jar双份生成器]]（verified，2026-12-13）— 勾了「编辑/必填」但生成代码没有：UI、提交、入库全正常，根因是内嵌 Velocity 模板只判 `insert/list/query`、漏 `edit` 且把 `required` 错绑 `insert`；改 `index.vue.vm` + `mapper.xml.vm` 两个模板，并注意 IDE 读 Maven 仓库、`java -jar` 读内嵌 jar 的双份陷阱，三处同改

- [[踩坑-脚本调PUT-tool-gen保存生成器配置报表描述不能为空-请求体须是扁平GenTable而非嵌套|脚本调 PUT /tool/gen 保存生成器配置报「表描述不能为空」：请求体须是扁平 GenTable 而非嵌套]]（verified，2026-12-15）— 用脚本保存生成器配置时，把 `GET /tool/gen/{id}` 返回的 `{info, rows, tables}` 原样提交会报「表描述不能为空」（值其实都有）；接口接收的是单个扁平表对象，基本信息放顶层、字段列表放 `columns`。页面提交不受影响，只有自己写脚本调用时才会遇到。

- [[踩坑-nginx改配置reload不生效是多实例混用同一conf|nginx 改了配置 reload 不生效，是多实例混用同一 conf]]（verified，2026-12-16）— `-s reload` 只发给 `logs/nginx.pid` 记录的 master；Windows 下反复起停会有两组 master/worker 混用同一 conf，真正监听端口的是另一个实例。处理：先按 PID 终止全部旧 nginx，再单一实例 `./nginx.exe -c conf/xxx.conf` 重启；改配置前先 `Get-NetTCPConnection -LocalPort <端口>` 核对监听 PID 是否等于 pid 文件。

