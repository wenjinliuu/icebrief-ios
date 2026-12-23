# IceBrief Design System · 纯白留白直铺 × 清透冰蓝雾彩终端规范（V8）

> 本规范融合 Apple HIG（iOS 26）、`impeccable` 视觉纪律与 IceBrief 品牌光学冰晶美学，确立 **IceBrief（冰块简报）V8** 简单、高级、精致的原生 iOS 26 视觉与交互标准。

---

## 1. 视觉世界观：Frameless Pure White × Crystalline Mist（全站纯白直铺 × 冰蓝雾彩同色渐变）

- **全站 `#FFFFFF` 纯白无卡片墙画布**：
  - 彻底取消概览页的外层套盒卡片墙与嵌套框（零 `card-in-card`），今日、冰度全景、指标说明、探索、冰析、自选、设置、搜索与个股/跨资产详情全站直铺于 `#FFFFFF` 纯白画布；
  - 靠大方呼吸感、`0.65pt` 极细分割线（`IceHairline`，`#EBF0F7`）与 `6pt` 轻冰雾节带（`IceSectionBand`，`#F4F7FC`）组织节奏；横向滑动条一律全出血（edge-to-edge）避免卡片内裁切；
  - 仅在每屏 1～2 处真正需要视觉聚焦的节点使用 135° 同色浅雾面（`IceHue.mistGradient`）：例如「每日重点催化」、「今日完整报告」三色封面横滑、遥测展开抽屉、「IceBrief Pro」横幅与事件速览要点块；
  - 3D 冰块与 3D 冰象指标自然融于 `#FFFFFF` 纯白画布，无外框与圆环遮挡。
- **三阶雾彩同色体系（`IceHue`）**：
  - **品牌主色**：清透冰蓝（`#1696F0` 图形主色 / `#6EC5FA` 同色浅端 / `#0B74CC` 纯白底 ≥4.5:1 校准文字色），呼应 3D 冰块与 `.icon` 图标；
  - **丰富鲜亮的辅助色系**：珊瑚橙（盘前/暖温 `#FF6A36`）、柔薰衣紫（期权 `#A178F7`）、海沫青（冰点 `#0EC0B4`）、矢车菊蓝（研报/机构 `#6884F5`）、柔兰紫（冰析 `#CF5ADC`）、晴琥珀（`#FF9F1A`）、翡翠绿（美股涨 `#0FB586`）、绯红（美股跌/背离 `#EA384D`）；
  - **克制且丰富的同色渐变**：进度条、冰度轨、期权/财报柱图、渠道图标、涨跌幅胶囊、面积图填充均采用**同色深浅渐变（`toneGradient` / `verticalBarGradient`）**；图表指标线采用高明度 `.mark` 描边，文字墨色严格使用经单测锁死的 WCAG AA ≥ 4.5:1 `.ink` 色阶。

### 七档冰块、线性温标与播放规则

- **无遮挡 3D 冰块主舞台**：移除冰块背后的圆形温度条，7 档 3D 冰块直接呼吸于 `#FFFFFF` 纯白画布；下方配极简线性 `-50° · 0° 冰点 · +50°` 精密游标轨（`IceThermalTrackView`），指针按真实温度线性定位，90 日分位独立呈现。
- 今日与冰度全景共用同一个 `IceIndexSnapshot.band`。每档本地资源含无声 H.264 循环与首帧（304 × 304），后台、离屏、低电量、减少动态效果及 `-icebrief-static-motion` 静态测试自动回落首帧。

### 冰象指标与丝绒热力色阶

- **多周期冰度走势（`MarketTrend`）**：周期切换器采用淡雾底 + 浮白物理弹簧胶囊；主曲线以 `0° 冰点` 为界分冷暖双同色渐变，长宏观锚点独立成行避免胶囊双行折断；下方 4 格交互遥测点击平滑展开无嵌套同色雾光抽屉与 3D 冰象模型。
- **丝绒热力色阶（`HeatScale`）**：AI 产业链矩形热力图、双环图与 8 格资产矩阵统一采用冰蓝同色渐变（冷端）与杏桃珊瑚同色渐变（暖端），±5° 内为冷雾中性灰，全部档位对比度 ≥ 6.6:1。
- **日报三色身份体系**：盘前日报（珊瑚橙）、期权日报（柔薰衣紫）、研报日报（清透冰蓝），各配同色渐变图标与 135° 同色雾光封面卡。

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
