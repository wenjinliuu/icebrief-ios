# IceBrief Design System · V9 光学冰晶积木 × 海报同色雾彩终端规范（Luminous Crystal Bento）

> 本规范延续 IceBrief 标志性的纯白浅色画布与海报级多彩同色渐变体系，以 **V9「光学冰晶积木 · Luminous Crystal Bento」** 确立 Z 世代高辨识度的原生 iOS 26 光学玻璃与强互动体验标准。

---

## 1. 视觉世界观：Luminous Crystal Bento（纯白底面 × 一色一积木 × 光学折射水晶）

- **「一色只管一块积木」的色彩边界纪律（`IceBentoTileModifier`）**：
  - 全站保持明亮纯白（`#FFFFFF`）大呼吸感画布，零深色重压感；
  - 延续海报级 `IceHue` 多彩同色渐变体系（冰蓝、珊瑚橙、柔薰衣紫、海沫青、矢车菊蓝、柔兰紫、翡翠绿、绯红），但不再将多种彩色胶囊混撒在传统长列表中，而是让每块核心 Bento 积木独占一种 `140°` 同色浅雾→纯白渐变（`hue.bentoGradient`）与顶部白色光学高光描边；
  - 主温度、股价与核心读数告别圆润 `.rounded`，采用锐利紧字距几何粗体（`IceTypography.heroNum` / `metricNum`）搭配 `SF Mono` 等宽微标（`IceTypography.microMono`），建立精密光学终端的字体张力。

### 七档高透光学折射水晶（Blender 5.2.4 Cycles + AgX）与可把玩冰核

- **博物馆级高透光学水晶 7 档物理演化（384 × 384，无声 H.264 20fps 无缝循环）**：
  - 全部 7 档延续 App Icon 的 3/4 倒角水晶语言与纯白 `#FFFFFF` 无接缝底面，随 `-50° ~ +50°` 呈现连贯的物理演化：`极寒·冰封`（菱形冰晶棱座 + 内部发光冰裂）→ `严寒·结冰`（顶部天鹅绒白霜帽）→ `微寒·凝霜`（镜面天空蓝水晶）→ `冰点·均衡`（海沫青光学平衡体）→ `初融·回暖`（琥珀金芯 + 晶莹挂珠）→ `偏暖·走强`（珊瑚光芯 + 宝石级半透熔池）→ `高热·沸腾`（红珊瑚熔心 + 冒泡熔池 + 吹制玻璃蒸汽飘带）；
  - 首页与冰度全景的主水晶舞台支持**手指轻拨弹性 3D 倾转 + 光学扫光 + CoreHaptics 触感**，且拖动下方加宽加高（`184pt`）冰度曲线时，上方冰核状态与雾彩背景**实时联温变化**；后台、离屏、低电量、减少动态效果及 `-icebrief-static-motion` 自动回落静帧。

### 丰富数据可视化图表与 Z 世代强互动

- **重点催化自动/手势轮动卡组（`CatalystCarouselDeck`）**：支持自动温和轮播（触碰即停，严守 `reduceMotion` 与静态测试模式）与手指横向划动的 3D 视差微倾（`iceHorizontalCardScrollTransition(tilt: true)`）。
- **自适应 Polymarket 光学概率图表（`PolymarketOpticalCard`）**：
  - 自动按数据结构选图：互斥多选项事件渲染 **光学半圆共识仪（`OpticalOddsArcGauge`）+ 100% 多段渐变概率光谱带**；非互斥阶梯阈值事件（如资本支出高于 `$73B/$77B/$81B`）自动渲染 **Swift Charts 概率衰减曲线与节点 24h 变化标**；二元事件渲染 **多空双极概率条**。
- **全站微图表升级（`MarketMicroCharts`）**：期权异动行配 **Call vs Put 多空光学天平条 + 放量能量柱**；外资评级行配 **旧→新目标价位移芯片**；冰裂背离卡配 **冷暖端对撞温差条**；跨资产横带配 **方向光学微曲线**；六面水晶雷达顶点按真实冷暖色发光着彩。
- **一键「今日冰签」光学分享卡（`IceCardShareSheet`）**：将今日 3D 光学水晶、温标、光谱轨、冰裂洞察与 AI 8 层热力色带合成为半透明亚克力质感卡片，支持 `ImageRenderer` 2× 高清保存相册与系统分享。
- **丝绒热力色阶（`HeatScale`）**：AI 产业链矩形热力图增加顶部光学高光边、选中态立体蓝光晕环与非选中退焦层次，全部档位对比度 ≥ 4.5:1。
- **日报三色身份体系**：盘前日报（珊瑚橙）、期权日报（柔薰衣紫）、研报日报（清透冰蓝），各配同色渐变图标与 V9 光学 Bento 杂志封面卡。

## 2. 导航、微交互与控件纪律

- **底部 4 Tab + 独立搜索圆钮**：保留今日、探索、冰析、自选四个常态展开导航栈 + 右侧系统独立搜索圆钮（iOS 26 `.search`，iOS 27 `.prominent`）；设置与提醒以 iOS 26 `GlassEffectContainer` 圆形液态玻璃按钮位于今日右上角（44 × 44 pt）。
- **轻盈控件与零延迟切换**：分段切换器（`IceLiquidSegmentedBar`）与吸顶下划线 Tab（`IceUnderlineTabBar`）全面响应 `accessibilityReduceMotion` 与 `-icebrief-static-motion`，动效干脆利落（`0.20s`）。

---

## 3. 专业券商级个股与跨资产 K 线终端（`ProFinancialChartView`）

1. **顶部直选标准周期**：顶部直接提供 **`日K / 周K / 月K / 年K`** + `K线 / 走势` 切换（取消底部难懂的 `1M / 3M / 6M / 1Y`）；端侧 `OHLCAggregator` 从单次拉取缓存的多年日线实时聚合，切周期零额外请求。
2. **双指缩放 + 横向平移 + 双击复原（`ChartViewport`）**：
   - 支持双指捏合（`MagnifyGesture`）实时放缩可见 K 线根数、动态自适应蜡烛宽度与 Y 轴价格域；
   - 支持横向手势平移与底部历史微轨拖动回溯历史（严格区分横纵意图，绝不抢占页面纵向滚动）；单击或长按拖动触发十字准星查价，双击一键复原；
   - `MA / EMA / BOLL` 点击选中叠加、再点关闭，辅以高明度鲜亮线条与右侧投行目标价聚类悬浮窗。
3. **副图自由多选叠展（`SubChartSelection`）**：
   - `VOL / MACD / RSI / KDJ` 改为独立多选开关：选 1 个展 1 个、选 2 个同步上下叠展 2 个、全关则收起聚焦主图，主副图共享实时可见 X 轴窗口与十字准星。


## 图标分层与三级权重体系（Keyline Icons + SF Symbols）
- **原生导航控件继续使用 SF Symbols**：底部 4+1 Liquid Glass TabBar、返回/分享/搜索、列表右侧 `chevron.right` 与 `arrow.up.right` 保留 SF Symbols，核心入口图标统一开启 `.symbolRenderingMode(.hierarchical)` 以与冰蓝雾彩层次保持一致。
- **精选 23 枚 Keyline Icons（`rounded + two-tone`，MIT，规范见 [THIRD_PARTY_LICENSES.md](./THIRD_PARTY_LICENSES.md)）**：全部采用 24×24 统一网格、显式 `#000000` 矢量路径与 `0.28` 半透明底板，以 `template` 矢量模式放入 `Assets.xcassets/KeylineIcons/`，通过 [IceIcon.swift](../IceBrief/DesignSystem/IceIcon.swift) 按 `IceHue` 动态着色。
- **三级视觉权重容器（`IceGlyphContainer`）**：
  1. `.bare`（无框内联）：跟标题/提示横幅混排（如每日重点催化、离线缓存提示、网络错误条）。
  2. `.square` / `.filledSquare`（圆角方框）：领衔栏目或核心渠道入口（三大日报渐变方徽、探索三视角徽标、设置四大板块头、BYOK 隐私区、Pro 核心权益行）。
  3. `.circle`（柔和圆框）：`IceEmptyStateView` 承载全站空状态与加载异常页，彻底取代默认灰色 `ContentUnavailableView`。
