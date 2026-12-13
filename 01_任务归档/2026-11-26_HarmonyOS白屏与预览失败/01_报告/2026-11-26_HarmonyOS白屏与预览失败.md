# HarmonyOS 页面未注册致白屏与预览崩溃

- **日期**：2026-11-26
- **标签**：#HarmonyOS #DevEco #ArkTS #预览器崩溃 #401 #hvigorw
- **一句话总结**：模拟器里应用白屏、预览器报「预览失败」，根因是 EntryAbility 加载的页面没在 main_pages.json 注册（loadContent 返回 401）和页面 build() 为空导致预览器引擎崩溃；补注册 + 补 UI 后构建通过。

## 核心方案与经验

- 页面必须注册：`entry/src/main/resources/base/profile/main_pages.json` 的 `src` 数组里没有的页面，`windowStage.loadContent('pages/xxx')` 一律失败并回调 `{"code":401}`，窗口只剩白底，编译期不报错。
- `build()` 为空不是「合法空白页」：预览器渲染时组件树没有节点（`No valid component node in tree data`），直接 `JsEngine Crash ErrorCode: 0xc0000005`，预览状态转为 `ENGINE_CRASH`。
- Run 面板的 `Waiting for emulator ready to install timeout` / `Launch ... failed, starting handle failure progress` 是模拟器未完全就绪的时序问题，install + start 重试即恢复，不是代码故障。
- 判断「实际加载了哪个页面」以运行日志为准：`WindowSessionImpl: SetUIContentInner: failed to init or restore uicontent with file pages/xxx. errorCode: 13`。读源码可能被骗——IDE 未保存缓冲区或并行编辑会让磁盘文件与装机产物不一致。
- 预览器崩溃日志位置：`C:\Users\Admin\AppData\Local\Huawei\DevEcoStudio26.0\log\idea.log`，抓 `Current preview page of` 与 `JsEngine Crash` 两段即可定位。
- `build-profile.json5` 的 `signingConfigs: []` 会打出 `entry-default-unsigned.hap` 并提示 `Will skip sign 'hos_hap'`；模拟器上未签名包仍可 `bm install` 成功（`bm dump` 里 `appSignType: none`），真机不行。

## 踩坑记录

- **问题**：模拟器里启动应用全白，`testTag` 只打 `Failed to load the content. Cause: {"code":401}`。
- **原因**：EntryAbility 里 `loadContent('pages/wofule')`，但 `main_pages.json` 只注册了 `pages/Index`。
- **解法**：main_pages.json 的 `src` 增加 `"pages/wofule"`。

- **问题**：预览器白屏并弹「预览失败，请在预览器日志窗口中查看详细信息」。
- **原因**：`wofule.ets` 的 `build() {}` 内没有任何组件，组件树为空。
- **解法**：build() 至少给一个根容器（Column + Text 绑 `this.message`）。

- **问题**：命令行构建报 `spawn cmd.exe ENOENT`，补齐后报 `spawn java ENOENT`，PackageHap 失败 `Error Code: 00308018`。
- **原因**：手动拼 PATH 时漏了 `C:\Windows\System32`（es2abc 需要 cmd）与 DevEco 自带 JBR（打包需要 java）。
- **解法**：PATH 里同时加 `D:\DevEco Studio\jbr\bin` 和 `C:\Windows\System32`。

- **问题**：`hdc shell bm install` 报 `[Fail]ExecuteCommand need connect-key? please confirm a device`，再执行变成 `[E001005] Device not found or connected`。
- **原因**：模拟器已退出，`hdc list targets` 返回空。
- **解法**：先起模拟器，确认 `hdc list targets` 有 `127.0.0.1:5555`，再用 `hdc -t 127.0.0.1:5555` 指定设备。

- **问题**：`Index.ets` 里写 `Image($r(item.img))`，而 `item.img` 是 http 图片地址。
- **原因**：`$r()` 只接受 `app.media` / `app.string` 这类打包资源 ID，不接受网络 URL。
- **解法**：网络图直接 `Image(item.img)`。（未验证：本次未落地改代码，也未跑过该页面）

## 可复用内容

### 页面注册与最小可预览页面

```json
// entry/src/main/resources/base/profile/main_pages.json
{
  "src": [
    "pages/Index",
    "pages/wofule"
  ]
}
```

```ts
  build() {
    Column() {
      Text(this.message)
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }
```

### 命令行构建（hvigorw + JBR + node 全齐）

```powershell
$env:PATH = "D:\DevEco Studio\jbr\bin;D:\DevEco Studio\tools\node;D:\DevEco Studio\tools\hvigor\bin;C:\Windows\System32;C:\Windows;$env:PATH"
Set-Location 'E:\FullStack-code\Harmony\heimayeyue'
& 'D:\DevEco Studio\tools\hvigor\bin\hvigorw.bat' clean --no-daemon
& 'D:\DevEco Studio\tools\hvigor\bin\hvigorw.bat' --mode module -p product=default -p module=entry@default assembleHap --no-daemon
```

### 装机 → 启动 → 抓日志 / 截图

```powershell
$hdc = 'D:\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
& $hdc list targets
& $hdc file send 'E:\FullStack-code\Harmony\heimayeyue\entry\build\default\outputs\default\entry-default-unsigned.hap' /data/local/tmp/entry.hap
& $hdc shell bm install -p /data/local/tmp/entry.hap
& $hdc shell hilog -r
& $hdc shell aa force-stop com.example.heimayeyue
& $hdc shell aa start -a EntryAbility -b com.example.heimayeyue
Start-Sleep -Seconds 4
& $hdc shell "hilog -x | grep 'testTag'"
$procId = (& $hdc shell pidof com.example.heimayeyue).Trim()
& $hdc shell "hilog -x | grep ' $procId ' | grep -E ' E | W ' | tail -n 40"
& $hdc shell "snapshot_display -f /data/local/tmp/cur.jpeg"
& $hdc file recv /data/local/tmp/cur.jpeg "$env:TEMP\cur.jpeg"
& $hdc shell bm dump -n com.example.heimayeyue
```

### 不装机就核对 HAP 内路由表

```powershell
Copy-Item 'E:\FullStack-code\Harmony\heimayeyue\entry\build\default\outputs\default\entry-default-unsigned.hap' "$env:TEMP\e.zip"
Expand-Archive "$env:TEMP\e.zip" "$env:TEMP\x" -Force
Get-Content "$env:TEMP\x\resources\base\profile\main_pages.json"
# 期望：{"src":["pages/Index","pages/wofule"]}
```

## 验证与遗留

- [通过] `hvigorw assembleHap` BUILD SUCCESSFUL（2026-11-26 11:10），解包核对 HAP 内 `main_pages.json` = `{"src":["pages/Index","pages/wofule"]}`。
- [通过] 修复前在模拟器实机复现 401 白屏（hilog 抓到 `SetUIContentInner ... pages/wofule. errorCode: 13` 与 `Cause: {"code":401}`）。
- [未执行] 修复后的设备端画面回验：排查中模拟器退出、`hdc list targets` 为空，无法推包复跑；待模拟器启动后 Run 即可。
- 环境：工程 `E:\FullStack-code\Harmony\heimayeyue`，包名 `com.example.heimayeyue`，compatibleSdkVersion `6.1.1(24)`，targetSdkVersion `26.0.0`，DevEco Studio 26.0，hdc 在 `D:\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe`。
