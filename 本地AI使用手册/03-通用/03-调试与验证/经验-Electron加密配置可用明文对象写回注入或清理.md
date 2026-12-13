---
title: "Electron 应用把配置加密成字符串时，可用明文对象写回实现注入或清理"
date: 2026-12-12
domain: common
category: 03-通用/03-调试与验证
status: verified
severity: low
stack: ["Electron", "app.asar", "AES-256-GCM", "safeStorage/DPAPI", "JSON"]
tags: ["Electron", "配置", "加密", "app.asar", "逆向", "数据迁移", "明文写回"]
---

# 经验：绕过 Electron 配置加密——写回明文对象让它自己再加密

## 一句话结论

很多 Electron 应用会把某段配置（如 OCS 的 `render`）用 `aes-256-gcm` + 主密钥加密成字符串存进 `config.json`，主密钥再由 `safeStorage`（Windows 即 DPAPI，绑定当前用户）保护。**这类应用读取时通常有「字符串→解密，对象→直接用」两个分支**；只要定位到这个分支，就能把明文对象直接写进配置，程序启动后会读取它并自行重新加密保存。**不必破解密钥、不必写解密脚本。**

## 触发条件与影响

- 项目或功能：OCS Desktop 3.13.0 升级后旧版明文配置读不进、界面变空壳；需恢复账号/浏览器节点并清理多余自动化脚本。
- 环境与版本：Win11；Electron 应用，配置在 `%APPDATA%\<应用>\config.json`，密钥在同目录 `ocs.key`（前缀 `v1:ssa:`，DPAPI 包裹）。
- 触发条件：应用把配置加密，且你想在不点 UI 的前提下改/清理配置（UI 焦点被其他全屏窗口抢占时尤其实用）。
- 影响范围：只改配置，不动程序本体。

## 复现步骤

1. 前置条件：能从 `app.asar` 读到配置读取逻辑（见 [[规则-Electron的app.asar可直接按头解析取文件无需asarCLI]]）。
2. 操作：把 `config.json` 里加密的 `render` 字符串替换成明文对象。
3. 预期结果：程序启动读取明文对象，正常运行并（保存时）重新加密。
4. 实际结果：浏览器节点、账号、脚本设置全部恢复。

## 证据

从 `app.asar` 提取到的读取逻辑（伪代码，原样语义）：

```js
if (typeof e.render === "string") {
  const r = JSON.parse(await decryptRenderString(e.render)); // 解密分支
  ...
  e.render = merge(r, defaults);
} else {
  // render 已是对象 → 直接用
}
```

保存时（伪代码）：

```js
if (shouldEncrypt && isCryptoReady()) {
  if (typeof storeData.render === "string") {
    // 已是加密串则保留
  } else {
    storeData.render = encryptRenderString(JSON.stringify(storeData.render)); // 自动加密
  }
}
```

`encryptRenderString` = `aes-256-gcm`，密钥来自 `getMasterKey()`；主密钥文件 `ocs.key` 由 `safeStorage.decryptStringAsync`（DPAPI）解包。实测：直接把备份里的旧明文 `render` 写回 `config.json`，重启后程序正常读取并重新加密。

## 根因分析

- 已确认：读取端对「字符串/对象」两态都支持；对象态是「未加密/已解密」的内部表示。
- 排除过的假设：不需要单独写 Electron 脚本去调 `safeStorage` 解密（本次尝试用 exe 跑自定义 app 目录失败，exe 忽略自定义入口）；不需要 DPAPI 手工解 `ocs.key`（`ProtectedData.Unprotect` 对 `v10` 前缀直接报「数据无效」，说明格式与裸 DPAPI 有差异）。**明文写回绕开了这一切。**

## 最小修复

1. 备份 `config.json`。
2. 用 Python/任意工具把 `config.json` 的加密字段替换成目标明文对象（JSON 对象，非字符串）。
3. 关闭应用 → 写回 → 启动。
4. 应用保存时会自动重新加密，属正常。

## 验证记录

- [x] 旧明文 `render` 写回后，浏览器节点「1」、超星/智慧树自动登录、手机号、脚本设置全部恢复（2026-12-12）
- [x] 应用再次保存后 `render` 变回加密字符串（程序自行加密）
- [x] 用同样方式清理未配账号的自动化脚本后，启动日志不再新增该类错误（部分验证）

## 可复用规则

1. **先读 app.asar 的配置读写代码**，确认是否存在「字符串/对象」双分支；有就可以明文写回，这是最省事的注入/清理手段。
2. **别急着破密钥**：DPAPI/safeStorage 的封装格式（`v10` 前缀等）与裸 `ProtectedData` 不完全一致，硬解常报「数据无效」；明文写回不碰密钥，成功率更高。
3. **写回前必读备份、写回后必回读**；程序会自行重新加密，事后想再改需重复「写回明文」。
4. **改配置前先停应用**，避免运行中被覆盖。
5. 适用前提：能读到该应用源码并确认双分支；不能确认就别盲写，先只读验证。

## 适用范围与不适用范围

- 适用：读取端支持「已解密对象」直用的 Electron/Node 应用；配置与密钥在本机且属于当前用户。
- 不适用：读取端强制只接受加密字符串（无双分支）；配置字段含完整性签名/HMAC 校验且签名覆盖明文；跨用户/跨机器的 DPAPI 场景。

## 剩余风险

- 程序升级后配置 schema 可能变，写回的旧对象可能缺字段；写入前最好对照新版默认值补全。
- 明文写回期间配置以明文落盘，注意别在此时把 `config.json` 外传（含账号等信息）。

## 关联

- 相关记录：[[规则-Electron的app.asar可直接按头解析取文件无需asarCLI]]
- 相关记录：[[踩坑-本地AI客户端回环代理环境变量污染子进程致HTTP400]]（同一任务的另一条修复）
- 相关分类：[[03-通用/03-调试与验证/README|调试与验证]]
- 相关任务：`01_任务归档\2026-12-12_OCS重装迁D盘与代理400修复\01_报告\2026-12-12_OCS重装迁D盘与代理400修复.md`
