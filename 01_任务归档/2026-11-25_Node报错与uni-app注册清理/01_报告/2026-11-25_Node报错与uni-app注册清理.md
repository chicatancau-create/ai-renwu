# Node 后端三类启动/联调报错速查（含 uni-app 课程项目改动）

- **日期**：2026-11-25
- **标签**：#Node.js #Express #nodemon #Postman #uni-app #课程作业
- **一句话总结**：`nodemon` 报 Usage、Express 报 `argument handler must be a function`、Postman 访问注册接口报 `404 Cannot GET`，三类报错的真因分别是**站错目录**、**路由挂了 controller 里不存在的方法**、**请求方法用 GET 打了 POST 路由**，与代码逻辑无关。

## 核心方案与经验

### 1. `nodemon` 只打印 Usage = 找不到脚本
- `Usage: nodemon [nodemon options] [script.js] [args]` 不是安装失败，是**当前目录下没有可运行的脚本**。
- 必须 cd 到有 `app.js` 的项目目录再执行；`nodemon app` 与 `nodemon app.js` 等价（会自动补 `.js` 后缀），实测都能起。
- 本机 nodemon 已全局安装（3.1.14，入口 `D:\node-global\nodemon.cmd`，在 PATH 上），无需再装。

### 2. Express `TypeError: argument handler must be a function`
- 触发点：`router.post('/login', userController.userLogin)`，而 controller 的 `module.exports` 里**没有 `userLogin`** → 取到 `undefined`。
- 关键特征：报错发生在 `require('router/...')` 阶段，**早于 `app.listen()`**，所以连启动日志 `server is running at port 3000.` 都不会打印，服务完全起不来。
- 解法二选一：controller 里补一个同名方法；或注释掉那条路由。
- 同理，路由里写 `router.post('/x', handler())`（多写了一对括号，把方法调用了）也会得到 undefined → 同样报错。

### 3. Postman `404 Cannot GET /user/register`
- `router.post(...)` 只接受 POST；用 GET 打过去无匹配处理程序，express 返回 HTML `<pre>Cannot GET /user/register</pre>`。
- 排查信号：响应体是 HTML 错误页而不是 JSON，说明请求根本没进到自己的处理函数。
- 解法：Postman 方法下拉框改成 POST。

### 4. 联调时的连带坑
- body 里 `Content-Type: application/json` 但 JSON 不合法（如用 PowerShell 单引号拼串被转义破坏）→ `body-parser` 抛 `SyntaxError: Expected property name or '}' in JSON at position 1`，返回 400。用文件方式传 body 可避免。
- 注册接口返回「邮箱已被使用」不一定是代码错，先查库里该邮箱是否已存在。
- `bcrypt.hash(password, 10)` 算出的 `newPassword` 若没传进入库语句，加密等于白做（入库仍是明文）；要么改用新值、登录配 `bcrypt.compare`，要么删除该段。

## 踩坑记录

- **问题**：`npm -i -g nodemon` 报 `Unknown command: "nodemon"`。
- **原因**：`i` 是 install 简写，不能带横杠；写成 `-i` 后 npm 当成别的开关解析。
- **解法**：`npm i -g nodemon`。但本机早已装好，此步可直接跳过。

- **问题**：`npx nodemon app` 在当前终端只输出 Usage。
- **原因**：当时所在目录是 `E:\fullstack-code\Web\node`（父目录），里面没有任何 js 文件。
- **解法**：`cd E:\fullstack-code\Web\node\node07` 后再执行。

- **问题**：服务启动即崩，报 `TypeError: argument handler must be a function`（`node_modules\router\lib\route.js:228`，栈里指向 `router\userRouter.js:9`）。
- **原因**：`userRouter.js` 挂了 `/login` 路由，但 `controller/userController.js` 未导出 `userLogin`。
- **解法**：补空方法 `async userLogin(req, res) {}` 即可启动；真正逻辑由本人按作业要求自行补。

- **问题**：Postman GET `http://localhost:3000/user/register` 返回 404 `Cannot GET /user/register`。
- **原因**：路由注册的是 `router.post('/register', ...)`，请求用了 GET。
- **解法**：方法改 POST；换一个库中没有的邮箱可看到「用户注册成功」。

- **问题**：`model/userMode.js` 中 `select * from t_user where user=?`。
- **原因**：`t_user` 表无 `user` 字段，实际字段为 `id/name/password/email/telephone/department/major/role`（经 `describe t_user` 实测）。
- **解法**：改为 `where email=?`。此问题只在调用该方法时暴露，不影响服务启动。

## 可复用内容

### 本机 nodemon 与启动命令（实测）
```powershell
cd E:\fullstack-code\Web\node\node07
nodemon app.js        # 或 nodemon app
# 也已在 package.json 增加: "start": "node app.js" / "dev": "nodemon app.js"
```

### 让服务能启动的最小改动（controller 补方法）
```js
module.exports = {
  async userRegister(req, res) { /* ... */ },
  async userList(req, res) { /* ... */ },
  async userLogin(req, res) { },   // 与 userRouter.js 的 /login 路由对齐
};
```

### 冒烟测试（起服务→探测→杀进程，不留后台）
```powershell
node app.js
curl.exe -s "http://localhost:3000/"            # -> OK
curl.exe -s "http://localhost:3000/goods/list"  # -> 4 条商品
curl.exe -s "http://localhost:3000/news/list"   # -> 2 条新闻
curl.exe -s "http://localhost:3000/user/list"   # -> t_user 全表
# POST 注册（body 用文件传入，避免引号转义）
curl.exe -s -X POST "http://localhost:3000/user/register" ^
  -H "Content-Type: application/json" --data-binary "@body.json"
# 检查残留：Get-NetTCPConnection -State Listen -LocalPort 3000
```

### 数据库连接参数（脱敏）
```
host: localhost  port: 3306  user: root  password: <已脱敏>  database: shopdb
```
`t_user` 列：id(int,PK) / name / password / email / telephone / department / major / role（均为 varchar(50)，telephone varchar(11)）
`t_news` 列：id / title / content / date
`t_goods` 列：id / title / content / imagePath / price

### uni-app 课程项目：把老师示例并入新项目首页
`E:\fullstack-code\跨平台应用开发\food-app\pages\home\home.vue` 在「菜品类别」`uni-section` 之后追加「新闻」`uni-section`（tab + 过滤列表，老师原码）：
```html
<uni-section title="新闻" sub-title="" type="square">
  <view class="tabContainer">
    <view class="tab-item" v-for="item in categorylist" @click="tabClick(item.categoryname)"
          :class="{isActive:typenmae == item.categoryname}">
      {{item.categoryname}}
    </view>
  </view>
  <view>
    <view class="news" v-for="item in newslist.filter((it)=>it.type == this.typenmae)">
      {{item.title}}
    </view>
  </view>
</uni-section>
```
```js
data() {
  return {
    "typenmae": '教育',
    "newslist": [{ "id": 1, "type": "教育", "title": "教育部发布新的课程标准" }, /* ... */],
    "categorylist": [{ "id": 1, "categoryname": "教育" }, /* ... */]
  }
},
methods: {
  tabClick(categoryname) { this.typenmae = categoryname }
}
```
```css
.tabContainer { width: 100%; height: 40px; display: flex; flex-direction: row; }
.tab-item { flex: 1; }
.isActive { background-color: red; color: white; }
```

### 配套注意
- `typenmae` 是老师原码的拼写（少一个 i），data、模板、filter 三处保持一致才能跑，**不要单边改正**。
- 删除 `wofule/pages/demo` 目录后，必须同步删除 `wofule/pages.json` 里对应注册项，否则编译报页面不存在。本次已清理 7 条 `pages/demo/*`，wofule 恢复为 8 页且全部有对应 `.vue`。
- 校验脚本思路：`pages.json` 是 JSONC（含 `//` 注释），`json.load` 会抛 `JSONDecodeError`，需先剥注释再解析。
