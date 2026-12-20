# CSS 与视觉

适合记录布局、层叠、选择器、响应式、主题、字体、动画和视觉回归问题。

## 记录

- [[01-前端/02-CSS与视觉/ArkTS-颜色参数不能用CSS写法-RRGGBB|ArkTS 颜色参数不能用 CSS 写法 #RRGGBB]]（verified, 2026-10-13）
- [[01-前端/02-CSS与视觉/踩坑-Tk画布图元不抗锯齿且烘图底材须取真实底色-Tk|Tk 画布图元不抗锯齿，且烘图底材写死颜色会在渐变面板上露出方块]]（verified, 2026-10-14）— Tk 的 rectangle/oval/line 零抗锯齿；RGBA 精灵烘底必须取该处真实底色，否则整张矩形变不透明色
- [[01-前端/02-CSS与视觉/规则-深色面板次级文字对比度按WCAG实算-深色主题|深色面板的次级文字必须按 WCAG 实算对比度，不能从参考截图取色]]（verified, 2026-10-13）— 截图取色会把抗锯齿混色当设计色；最暗两档实测 3.27:1 / 2.25:1，均低于 AA 4.5:1

- [[01-前端/02-CSS与视觉/踩坑-flex与grid的min-width-auto沿轨道链撑宽兄弟卡片-周矩阵窄屏|flex/grid 的 min-width:auto 会沿轨道链把兄弟卡片一起撑宽；轨道被压窄时是遮挡不是溢出]]（verified，2026-11-15）— 390px 下 `over=438` 的元凶 `.week-card` 只是受害者，真凶是深层 288px 格子沿 `auto` 轨道放大；A/B 证明「切断轨道放大」与「让内容可收缩」缺一不可。另一副面孔是 `minmax(200px,260px)` 压不住 278px 内容，`overflow:visible` 把「最长 6 天」画到邻列底下而 `over` 仍为 0 —— 判据必须同时量溢出与兄弟列重叠像素
- [[01-前端/02-CSS与视觉/经验-PIL自绘图标须统一ink框居中否则contain盒子里视觉不对称-Pillow|PIL 自绘图标当 iconfont 替身：`contain` 缩放的是整张画布，图形不统一 ink 框就会大小不一、左右不齐；斜向粗线的单位向量要除以 hypot 不是 √2]]（verified，2026-11-15，severity medium）— 判据用 `split()[3]` 的 alpha ink bbox（`getbbox()` 会被抗锯齿残留骗成整张画布）；统一图形框 16..112 后渲染中心差从 7 个画布单位收到 ≤0.5 设备像素；4 倍超采样再 LANCZOS 缩到 128 才有抗锯齿；**小程序端未验**
- [[01-前端/02-CSS与视觉/经验-Vue3复刻若依Vue2外观须补ElementPlus与ElementUI的6条全局样式|Vue3 复刻若依 Vue2 外观，要补 Element Plus 与 Element UI 的 6 条全局样式]]（verified，2026-12-16）— 卡片 body `overflow:visible`、表格 body-wrapper `overflow-x:auto`、表头浅灰底 40px、单元格 `padding:10px 0`、`.cell` `0 10px`、body 字体族；不改这 6 条会多横向滚动条、数字被压两行、行高偏矮、数字偏宽。另两条非样式差异：首页排行表不传分页（默认 10 条）、激活标签色由 store theme 内联覆盖为 `#409eff` 非 CSS 的 `#42b983`
