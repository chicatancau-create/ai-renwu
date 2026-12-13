# 网络请求与接口联调

适合记录 Fetch、Axios、跨域、认证头、序列化、错误响应、重试和前后端契约问题。

## 记录

- [[01-前端/06-网络请求与接口联调/HarmonyOS-网络图片不显示-缺INTERNET权限静默失败|HarmonyOS 网络图片不显示——缺 ohos.permission.INTERNET 权限静默失败]]（verified, 2026-10-13）

- [[01-前端/06-网络请求与接口联调/HarmonyOS-写死局域网IP作为接口地址-换网络后静默全挂|HarmonyOS 接口地址写死局域网 IP——换网络后请求静默全挂]]（verified, 2026-11-27）

- [[01-前端/06-网络请求与接口联调/经验-Vue3生产接口前缀必须与开发分流|Vue3 生产环境接口前缀必须与开发环境分流]]（verified，2026-12-12）— 开发 `/dev-api`、生产 `/prod-api`；request.js、导出、附件下载、代码生成页都要按 `import.meta.env.PROD` 分流，否则生产接口全 404
