# IceBrief Design System · 光学冰晶与瑞士刊物规范（V4）

> 本规范融合 Apple HIG（iOS 26 Liquid Glass）、`impeccable` 反模板视觉准则、`Dimillian/swiftui-liquid-glass` 与 `AvdLee/swiftui-expert-skill` 工程实践，确立 **IceBrief（冰块简报）** 独有的浅色光学美学与冰晶动效语言。

---

## 1. 视觉世界观：Light-First Glacial Editorial（纯净浅色 · 光学冰晶刊物）

**品牌母题**：*Cool Clarity for Noisy Markets（给躁动的市场加一块冰）*。

- **第一眼气质**：不是套壳金融看板，而是**瑞士极简刊物 × 光学冰块标本**——极纯净的冰瓷白底（`#FFFFFF` / `#F7FAFE`）、高对比石墨墨色（`#0D1526`）、克制的冰棱细线与局部折射光面，让真正关键的数字、温度与事件拥有绝对聚焦力。
- **固定纯净浅色体验**：全应用采用 `.preferredColorScheme(.light)`，确保每一层光学冰晶折射、高光棱边与 iOS 26 Liquid Glass 透射亮度都在明亮冰川画布上达到最佳对比度（正文对比度 `≥ 4.5:1`，大字号 `≥ 3:1`）。

---

## 2. Apple iOS 26 双层材质铁律（严禁滥用玻璃）

严格区隔「内容层」与「悬浮控制层」：

| 层级 | 职责范围 | 材质与做法 | 明确禁止 |
| :--- | :--- | :--- | :--- |
| **内容层（Content Layer）** | 冰核 Hero、跨资产刻度、快讯流、盘前/期权/评级列表、产业链、研报正文 | 纯白刊物表面、极浅冷雾底（`#F6FAFE`）、0.75pt 冰棱细线（Hairline）与极轻光学阴影；**开放式分组排版** | 禁止在滚动内容卡上滥用 `.glassEffect()`；禁止整页堆叠等尺寸白底厚边框卡片；禁止“卡中套卡” |
| **悬浮控制层（Functional Layer）** | 底部 `TabView`、顶部快捷操作钮、筛选/视角切换胶囊轨、阅读器底部操作浮岛、图表交互浮标 | 真 iOS 26 **`GlassEffectContainer` + `.glassEffect(.regular.interactive())` + `glassEffectID`** 液态融冰形变；`TabView` 启用 `.tabBarMinimizeBehavior(.onScrollDown)` 与 `.scrollEdgeEffectStyle(.soft, for: .all)` | 禁止用自定义灰白圆角矩形假装液态玻璃；禁止多个相邻玻璃元素脱离 `GlassEffectContainer` 各自采样 |

---

## 3. 色彩与排版系统（IcePalette V4）

### 3.1 表面与文字阶梯
- **刊物纯白（Paper White）**：`#FFFFFF` — 主要阅读面与主内容承载层
- **冰川冷雾（Glacial Mist）**：`#F6FAFE` → `#EEF6FD` — 画布顶部光学冷雾与轻微分区背景
- **石膏微面（Frost Well）**：`#F1F6FC` — 轻量输入槽、次级内嵌指标（绝不叠厚框阴影）
- **墨色主文（Ink）**：`#0D1526` — 标题、主数值与高权重正文
- **冷灰次文（Ink Secondary）**：`#586A84` — 摘要与时间戳
- **雾灰标注（Ink Tertiary）**：`#8799B2` — 刻度与免责脚注
- **冰棱细线（Hairline）**：`#DDEAF6`（0.75pt）— 替代厚边框的瑞士刊物分割线

### 3.2 品牌色与 0°–35°C 冰温光谱
- **主交互色（单色驱动）**：冰晶蓝 `sky` `#0D8AE8`（仅用于可点击操作、激活态与核心冰棱，不滥用作装饰背景）
- **辅光学色**：冰川青 `aqua` `#0BB5AA`
- **温标映射**：
  - `0° – 9°C`（极寒·结冰）：`#0D8AE8`（冰晶蓝）
  - `9° – 16°C`（微融·清明）：`#0BB5AA`（冰川青）
  - `16° – 25°C`（偏热·升温）：`#C97312`（暖琥珀）
  - `25°C+`（躁动·沸腾）：`#D64249`（热珊瑚）
- **金融客观语义**：美股涨/Call 偏向 `sage` `#128F66`；跌/Put 偏向 `coral` `#D64249`；宏观/利率 `indigo` `#345CD1`；期权/产业链 `wisteria` `#6E52D4`。

### 3.3 排版纪律（Anti-Slop）
- **最小可读字号下限 11pt**：彻底淘汰 `9pt`/`9.5pt` 微碎标注；优先使用动态语义字体与明确的字重阶梯（Display 超大等宽圆体数字 / Section Bold / Body Regular / Subhead Semibold）。
- **全量等宽数字**：所有温度、价格、涨跌幅、赔率、时间戳强制 `.monospacedDigit()`，配合 `.contentTransition(.numericText(value:))`。
- **克制胶囊与文案**：同一行最多 1–2 个语义标签，删掉解释“本卡片是什么”的冗长副标题，让数据与排版自己说话。
- **44×44pt 触控底线**：所有独立按钮与可点击行均保障 `≥ 44pt` 舒适触控热区。

---

## 4. 品牌灵魂组件：「活体冰核 · Living Ice Core」

位于 [LivingIceCoreView.swift](../IceBrief/DesignSystem/LivingIceCoreView.swift) 的程序化矢量光学冰块，是 IceBrief 区别于所有常规行情 App 的核心视觉签名：

1. **多面体等轴水晶建模**：顶面高透白冰、左面冰川青折射、右面深晶蓝切面、内嵌悬浮霜核、斜切内部光带与顶部镜面高光棱。
2. **数据驱动的真实物态**：
   - 冰核内发光（Subsurface Glow）直接映射 `0°–35°C` 综合冰温；
   - 冰块折射清澈度与棱面对比度映射 **冰层厚度（Ice Depth）**；
   - 当存在 **冰裂背离（Ice Cracks ≥ 8°C）** 时，晶体内自动生成锐利折线裂隙光脉，并伴随轻柔警示脉动。
3. **静谧呼吸光学扫描**：通过克制的 `PhaseAnimator` / 镜面斜光扫过冰棱（尊重 `@Environment(\.accessibilityReduceMotion)`），绝不做成廉价旋转玩具。

---

## 5. 冰晶动效与触感体系（Cryo Motion）

位于 [IceMotion.swift](../IceBrief/DesignSystem/IceMotion.swift)：

| 场景 | 物理曲线 / API | 触感反馈（`.sensoryFeedback`） |
| :--- | :--- | :--- |
| **冰核 → 冰度全景** | `.matchedTransitionSource(id:in:)` + `.navigationTransition(.zoom(sourceID:in:))` | `.impact(flexibility: .solid, intensity: 0.5)` |
| **筛选 / 视角液态切换** | `GlassEffectContainer` + `glassEffectID` + `.spring(duration: 0.34, bounce: 0.16)` | `.selection` |
| **数值更新（冰温 / 价格 / 赔率）** | `.contentTransition(.numericText(value:))` | 无（静默平滑翻滚） |
| **关注星标 / 冰析收藏** | `.symbolEffect(.bounce, value:)` | `.impact(flexibility: .soft, intensity: 0.55)` |
| **可交互冰块按压** | `IceCrystallineButtonStyle`（按压微缩 `0.975` + 极快冰脆回弹） | 按语义绑定 |
| **横向海报 / 冰卡滚动** | `.scrollTransition(.interactive, axis: .horizontal)` 微缩放与透明度收敛 | 无 |
| **图表手势交互** | Swift Charts `.chartXSelection(value:)`（30 日冰层剖面 & BYOK K 线十字准星） | 切换数据点 `.selection` |
| **六面雷达交互** | 点选/拖动任意维度节点聚焦对比 30 日基线与拆解 | `.selection` |

- **120fps 性能底线**：所有卡片阴影只挂在纯色/渐变 `RoundedRectangle` 原语上（O(1) 解析 `shadowPath`），长列表坚持 `LazyVStack`，动画属性严禁在滚动中触发布局重排。
- **无障碍铁律**：读取 `@Environment(\.accessibilityReduceMotion)`，开启减弱动态效果时自动降级为极简交叉淡入，关闭镜面扫光与位移动画。

---

## 6. 核心组件与源码地图

- [IcePalette.swift](../IceBrief/DesignSystem/IcePalette.swift)：V4 光学色板、排版辅助、轻盈冰面容器、刊物分节头（`IceSectionHeader`）、冰温刻度轨（`IceThermalTrackView`）、游标卡尺（`IceRangeGaugeView`）与精准进度条。
- [IceMotion.swift](../IceBrief/DesignSystem/IceMotion.swift)：统一弹簧预设（`IceSpring`）、冰脆按压样式（`IceCrystallineButtonStyle`）、液态玻璃分段切换器（`IceLiquidSegmentedBar`）与液态胶囊筛选条（`IceLiquidFilterStrip`）。
- [LivingIceCoreView.swift](../IceBrief/DesignSystem/LivingIceCoreView.swift)：数据驱动的「活体冰核」多面体光学晶体组件（含冰裂晶脉、次表面散射、呼吸镜面光扫与紧凑徽标模式）。
- [StockLogoView.swift](../IceBrief/DesignSystem/StockLogoView.swift)：120fps 后台 CoreGraphics SVG 光栅化股票徽标。
