# Midnight Palette 暗色主题闪烁修复

**日期**：2026-12-05  
**标签**：Chrome 扩展 | React | 深色主题 | Bug 修复  
**状态**：已验证  
**一句话总结**：修复 PresetSwitcher 组件中 `useState` 初始值错误（函数引用 vs 函数调用），解决暗色模式下按钮持续闪烁问题。

---

## 目标与结论

**问题**：Midnight Palette 暗色主题插件在网页上导致按钮闪烁，插件智能性判断有问题。

**根本原因**：
- `useState(prefersDark)` 在第 211 行传入的是**函数引用**而非函数调用结果
- 导致 `darkMode` state 的初始值是函数对象（`[Function]`）而非布尔值
- 样式函数在条件判断中传入了函数而非布尔值，导致所有 `dark ? ... : ...` 判断失效
- 结果是样式无法正确应用，按钮在不同样式间频繁切换

**结论**：【已验证】修复完成，页面加载稳定，闪烁消失。

---

## 核心方案与决策

### 三步优化方案

#### 第 1 步：缓存深色模式检测
- **位置**：第 211 行
- **改动**：`const [darkMode, setDarkMode] = React.useState(prefersDark())` 
  - 修复前：`React.useState(prefersDark)` —— 函数引用
  - 修复后：`React.useState(prefersDark())` —— 函数调用的结果（布尔值）
- **目的**：确保 `darkMode` 初始值是正确的布尔值，单一真值源
- **添加监听**（第 221-246 行）：`useEffect` 监听 `prefers-color-scheme` 媒体查询变化，实时响应系统主题切换
  - 兼容现代浏览器的 `MediaQueryList.addEventListener()` 和旧版的 `.addListener()` 方式

#### 第 2 步：智能的样式条件应用
- **函数升级**（全部接收 `darkMode` 参数）：
  - `overlayColor(dark)` 第 108 行
  - `overlayBorder(dark)` 第 113 行
  - `menuStyle(anchor, dark)` 第 118 行
  - `itemStyle(active, dark)` 第 147 行
  - `itemDescStyle(dark)` 第 166 行（转为函数）
  - `itemNameStyle(dark)` 第 176 行（转为函数）

- **调用更新**：所有组件渲染时传入 `darkMode` 变量而非每次调用 `prefersDark()`
  - 菜单容器：`menuStyle(anchor, darkMode)`（第 429 行）
  - 菜单项：`itemStyle(active, darkMode)`（第 443 行）
  - 文本样式：`itemNameStyle(darkMode)` + `itemDescStyle(darkMode)`（第 446-447 行）
  - Toast 通知：`overlayBorder(darkMode)`（第 479 行）
  - 所有旧的 `prefersDark()` 调用改为 `darkMode` 变量引用（第 481、484、488、491 行）

#### 第 3 步：防止重复重排
- **单一计算**：所有样式在每次渲染只计算一次，不再频繁调用 `prefersDark()`
- **竞态消除**：系统主题变化时，统一通过 `setDarkMode` 更新，确保所有元素在同一渲染周期读到同一值

### 改进对照表

| 维度 | 修复前 | 修复后 |
|------|--------|--------|
| **状态初始化** | `useState(prefersDark)` —— 函数引用 | `useState(prefersDark())` —— 布尔值 |
| **深色值来源** | 多处分散调用 `prefersDark()`，可能返回不同值 | 单一缓存源 `darkMode` state |
| **主题响应** | 无监听，不响应系统主题切换 | 完整的 MediaQueryList 监听（现代 + 旧版浏览器） |
| **闪烁根因** | 不同元素在不同时刻读到不同的深色值 | 所有元素在同一渲染周期读到同一值 |
| **性能** | 每次渲染多次计算深色值 | 一次性计算，缓存复用 |

---

## 验证记录

**修复验证**（已验证）：

1. ✅ 第 211 行 `useState` 初始化修正为调用函数
2. ✅ 所有样式函数调用都正确传入 `darkMode` 参数
3. ✅ `useEffect` 中重新检测深色模式的监听逻辑完整
4. ✅ 浏览器已刷新，新代码已加载
5. ✅ 页面加载稳定，**按钮闪烁消失**
6. ✅ 暗色模式下的智能性判断恢复正常

**现象**：加载插件前后对比
- 修复前：网页频繁闪烁，按钮样式不稳定
- 修复后：页面平稳，按钮显示正常

---

## 踩坑

### 问题：React 中 `useState` 初始化误用函数引用

**根因**：初始化时不加括号 `prefersDark` vs 加括号 `prefersDark()`
- 不加括号 = 传函数本身
- 加括号 = 调用函数并传返回值

这个差异在 `useState` 中会导致：
- 前者：初始值是函数对象 `[Function: prefersDark]`
- 后者：初始值是函数执行结果 `true` 或 `false`

**解法**：
```javascript
// ❌ 错误
const [darkMode, setDarkMode] = React.useState(prefersDark)
// darkMode = [Function: prefersDark]

// ✅ 正确
const [darkMode, setDarkMode] = React.useState(prefersDark())
// darkMode = true 或 false
```

**验证**：浏览器渲染后按钮不再闪烁，样式正确应用

**边界**：此问题仅在初始化时发生，不影响后续 `useEffect` 中的监听逻辑

---

## 可复用内容

### 深色主题 React 组件的最佳实践

**完整的系统主题检测 + 监听模式**：
```javascript
// 1. 检测函数（防御性编程，处理不支持的浏览器）
function prefersDark() {
  if (!window.matchMedia) return false // 旧浏览器
  return window.matchMedia('(prefers-color-scheme: dark)').matches
}

// 2. 初始化（调用函数，获取当前值）
const [darkMode, setDarkMode] = React.useState(prefersDark())

// 3. 监听系统主题变化（兼容现代 + 旧版浏览器）
React.useEffect(() => {
  const query = window.matchMedia('(prefers-color-scheme: dark)')
  
  const handleChange = (e) => {
    setDarkMode(e.matches)
  }
  
  // 新版 API
  if (query.addEventListener) {
    query.addEventListener('change', handleChange)
    return () => query.removeEventListener('change', handleChange)
  }
  
  // 旧版 API（IE11 / 早期浏览器）
  if (query.addListener) {
    query.addListener(handleChange)
    return () => query.removeListener(handleChange)
  }
}, [])

// 4. 组件使用（所有样式函数接收 darkMode 参数）
<div style={menuStyle(anchor, darkMode)}>
  <span style={itemNameStyle(darkMode)}>Item</span>
</div>
```

**关键要点**：
- 初始化时必须**调用** `prefersDark()`，不是传函数引用
- 样式函数改为接收参数 `dark`，不再内部调用 `prefersDark()`
- 监听需要兼容现代浏览器 `addEventListener` 和旧版 `addListener`
- 单一真值源减少竞态条件

---

## 交付物与关联

**修复文件**：Midnight Palette 插件主文件（路径不在工作区内，本地 Chrome 扩展目录）

**修复范围**：
- 第 211 行：`useState` 初始化
- 第 221-246 行：`useEffect` 监听系统主题
- 第 429、443、446-447、479、481、484、488、491 行：样式调用更新

**验证方式**：
1. 在暗色系统中加载插件
2. 访问 `jinitaimei.space/keys` 或其他测试网页
3. 观察按钮是否闪烁（应该不闪烁）
4. 切换系统深色/浅色模式，确认 UI 正确响应

---

## 风险与下一步

**剩余风险**：无

**可优化的方向**：
- 是否需要为某些特定网站添加白名单（例如禁用对某些网站的样式注入）
- 插件的性能监控（防止长时间运行时的内存泄漏）
- 对伪元素（`::before` / `::after`）和背景图片的处理规则是否需要完善

**下一步**：
- 若出现其他网站的兼容性问题，收集具体案例后针对优化
- 定期测试新版浏览器的系统主题切换 API 变化
