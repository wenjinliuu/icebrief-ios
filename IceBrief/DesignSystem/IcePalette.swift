import SwiftUI

/// IceBrief V4 — 纯净浅色「瑞士极简刊物 × 光学冰晶」视觉体系
/// - 遵循 Apple iOS 26 双层材质原则：内容层保持纯净通透与清晰排版，Liquid Glass 专用于悬浮控制层
/// - 保持 O(1) GPU 阴影原则：阴影仅挂载于背景 Shape 原语，滚动稳锁 120fps
public enum IcePalette {
    // 品牌光学冰色
    public static let sky = Color(red: 13 / 255, green: 138 / 255, blue: 232 / 255)         // #0D8AE8 冰晶蓝（唯一主交互色）
    public static let aqua = Color(red: 11 / 255, green: 181 / 255, blue: 170 / 255)        // #0BB5AA 冰川青
    public static let glacier = Color(red: 234 / 255, green: 245 / 255, blue: 254 / 255)    // #EAF5FE 冰雾高光
    public static let iceMist = Color(red: 246 / 255, green: 250 / 255, blue: 254 / 255)    // #F6FAFE 极淡冰川雾

    // 语义色（客观高对比校准）
    public static let sage = Color(red: 18 / 255, green: 143 / 255, blue: 102 / 255)        // #128F66 (美股涨 / Call 偏向)
    public static let amber = Color(red: 201 / 255, green: 115 / 255, blue: 18 / 255)       // #C97312 (升温 / 盘前 / 提醒)
    public static let coral = Color(red: 214 / 255, green: 66 / 255, blue: 73 / 255)        // #D64249 (美股跌 / Put 偏向 / 沸腾)
    public static let indigo = Color(red: 52 / 255, green: 92 / 255, blue: 209 / 255)       // #345CD1 (宏观 / 利率)
    public static let wisteria = Color(red: 110 / 255, green: 82 / 255, blue: 212 / 255)    // #6E52D4 (期权 / 产业链)
    public static let rose = Color(red: 207 / 255, green: 78 / 255, blue: 122 / 255)

    // 纯净浅色表面与瑞士排版墨色阶梯
    public static let canvasWhite = Color(red: 248 / 255, green: 251 / 255, blue: 254 / 255) // #F8FBFE
    public static let frostTop = Color(red: 234 / 255, green: 244 / 255, blue: 253 / 255)    // #EAF4FD
    public static let frostBottom = Color.white
    public static let subSurface = Color(red: 242 / 255, green: 247 / 255, blue: 252 / 255)  // #F2F7FC 轻霜槽
    public static let editorialWhite = Color.white
    public static let ink = Color(red: 13 / 255, green: 21 / 255, blue: 38 / 255)            // #0D1526 深石墨墨色
    public static let inkSecondary = Color(red: 88 / 255, green: 106 / 255, blue: 132 / 255) // #586A84 冷岩灰
    public static let inkTertiary = Color(red: 134 / 255, green: 152 / 255, blue: 176 / 255) // #8698B0 雾灰标注
    public static let hairline = Color(red: 220 / 255, green: 234 / 255, blue: 247 / 255)    // #DCEAF7 0.75pt 冰棱细线
    public static let heroBorder = Color(red: 181 / 255, green: 218 / 255, blue: 247 / 255)  // #B5DAF7 主冰晶棱边

    /// 0°C – 35°C 温标对应语义色
    public static func thermalColor(for temperature: Double) -> Color {
        switch temperature {
        case ..<9.0: return sky
        case 9.0..<16.0: return aqua
        case 16.0..<25.0: return amber
        default: return coral
        }
    }

    /// 温标极淡冰面底色
    public static func thermalSurface(for temperature: Double) -> Color {
        thermalColor(for: temperature).opacity(0.085)
    }

    /// 温标对应的极浅光学氛围顶色（用于顶部冰川天穹的柔和色温呼应）
    public static func atmosphereTint(for temperature: Double) -> Color {
        switch temperature {
        case ..<9.0:
            return Color(red: 220 / 255, green: 240 / 255, blue: 255 / 255)
        case 9.0..<16.0:
            return Color(red: 222 / 255, green: 245 / 255, blue: 250 / 255)
        case 16.0..<25.0:
            return Color(red: 248 / 255, green: 243 / 255, blue: 236 / 255)
        default:
            return Color(red: 252 / 255, green: 240 / 255, blue: 242 / 255)
        }
    }

    /// 语义名到品牌色映射（用于日报频道等）
    public static func accentColor(_ name: String) -> Color {
        switch name.lowercased() {
        case "amber", "premarket": return amber
        case "wisteria", "option": return wisteria
        case "aqua": return aqua
        case "sage": return sage
        case "coral": return coral
        case "indigo", "research": return indigo
        default: return sky
        }
    }

    /// 客观涨跌 / 方向语义色（美股绿涨红跌）
    public static func toneColor(_ tone: String) -> Color {
        switch tone.lowercased() {
        case "bull", "up", "call": return sage
        case "bear", "down", "put": return coral
        case "warn", "hot", "amber": return amber
        default: return inkSecondary
        }
    }

    public static func optionLeanColor(_ lean: String) -> Color {
        if lean.contains("Call") { return sage }
        if lean.contains("Put") { return coral }
        if lean.contains("分歧") { return amber }
        return inkSecondary
    }
}

// MARK: - Glacial Light Canvas (MeshGradient + 极轻光学冰棱折射)

/// 纯净浅色冰川光学画布：
/// - 顶部以极克制的 MeshGradient 呈现光学冰川冷雾，中下部平稳过渡至纯白刊物纸面
/// - 可选按市场温度轻微呼吸色温，同时实现 `Equatable` 避免滚动重绘
public struct IceFrostBackground: View, Equatable {
    public var temperature: Double?

    public init(temperature: Double? = nil) {
        self.temperature = temperature
    }

    public static func == (lhs: IceFrostBackground, rhs: IceFrostBackground) -> Bool {
        let lBucket = lhs.temperature.map { Int(($0 / 3.0).rounded()) }
        let rBucket = rhs.temperature.map { Int(($0 / 3.0).rounded()) }
        return lBucket == rBucket
    }

    private var topAtmosphere: Color {
        if let temperature {
            return IcePalette.atmosphereTint(for: temperature)
        }
        return Color(red: 226 / 255, green: 242 / 255, blue: 254 / 255)
    }

    public var body: some View {
        ZStack(alignment: .top) {
            Color(red: 249 / 255, green: 252 / 255, blue: 255 / 255)

            MeshGradient(
                width: 3,
                height: 3,
                points: [
                    SIMD2<Float>(0.0, 0.0), SIMD2<Float>(0.5, 0.0), SIMD2<Float>(1.0, 0.0),
                    SIMD2<Float>(0.0, 0.48), SIMD2<Float>(0.56, 0.44), SIMD2<Float>(1.0, 0.50),
                    SIMD2<Float>(0.0, 1.0), SIMD2<Float>(0.5, 1.0), SIMD2<Float>(1.0, 1.0),
                ],
                colors: [
                    Color(red: 238 / 255, green: 247 / 255, blue: 255 / 255),
                    topAtmosphere,
                    Color(red: 222 / 255, green: 241 / 255, blue: 255 / 255),
                    Color(red: 248 / 255, green: 251 / 255, blue: 255 / 255),
                    Color(red: 244 / 255, green: 250 / 255, blue: 255 / 255),
                    Color(red: 239 / 255, green: 248 / 255, blue: 255 / 255),
                    Color.white,
                    Color(red: 251 / 255, green: 253 / 255, blue: 255 / 255),
                    Color.white,
                ],
                smoothsColors: true
            )
            .frame(height: 460)
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .white, location: 0.0),
                        .init(color: .white.opacity(0.85), location: 0.55),
                        .init(color: .clear, location: 1.0),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .allowsHitTesting(false)

            // 顶部极细腻光学晶体斜切棱线（瑞士极简留白，不抢内容）
            Canvas(opaque: false, colorMode: .linear, rendersAsynchronously: false) { context, size in
                let w = size.width
                let h: CGFloat = 340

                var prism = Path()
                prism.move(to: CGPoint(x: w * 0.56, y: 0))
                prism.addLine(to: CGPoint(x: w, y: 0))
                prism.addLine(to: CGPoint(x: w, y: h * 0.62))
                prism.addLine(to: CGPoint(x: w * 0.74, y: h * 0.34))
                prism.closeSubpath()

                context.fill(
                    prism,
                    with: .linearGradient(
                        Gradient(colors: [Color.white.opacity(0.62), IcePalette.sky.opacity(0.055)]),
                        startPoint: CGPoint(x: w * 0.58, y: 0),
                        endPoint: CGPoint(x: w, y: h * 0.62)
                    )
                )
                context.stroke(prism, with: .color(Color.white.opacity(0.92)), lineWidth: 0.9)

                var specularRay = Path()
                specularRay.move(to: CGPoint(x: w * 0.74, y: h * 0.34))
                specularRay.addLine(to: CGPoint(x: w * 0.50, y: h * 0.54))
                context.stroke(specularRay, with: .color(IcePalette.sky.opacity(0.08)), lineWidth: 0.75)
            }
            .frame(height: 340)
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Sculpted Content Surfaces (内容层：克制立体、绝不卡中套卡)

public struct IceGlassCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let padding: CGFloat
    let heroTinted: Bool
    let accentColor: Color?

    public init(cornerRadius: CGFloat, padding: CGFloat, heroTinted: Bool, accentColor: Color? = nil) {
        self.cornerRadius = cornerRadius
        self.padding = padding
        self.heroTinted = heroTinted
        self.accentColor = accentColor
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let tint = accentColor ?? IcePalette.sky

        content
            .padding(padding)
            .background {
                if heroTinted {
                    shape
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.white, location: 0.0),
                                    .init(color: Color(red: 247 / 255, green: 251 / 255, blue: 255 / 255), location: 0.55),
                                    .init(color: tint.opacity(0.055), location: 1.0),
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: Color(red: 13 / 255, green: 52 / 255, blue: 96 / 255).opacity(0.065), radius: 18, x: 0, y: 8)
                } else {
                    shape
                        .fill(Color.white)
                        .shadow(color: Color(red: 13 / 255, green: 48 / 255, blue: 88 / 255).opacity(0.038), radius: 10, x: 0, y: 3)
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: heroTinted
                            ? [Color.white, tint.opacity(0.28), IcePalette.hairline]
                            : [Color.white.opacity(0.95), IcePalette.hairline.opacity(0.9)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: heroTinted ? 1.05 : 0.75
                )
            }
    }
}

// MARK: - Swiss Editorial Section Header & Hairline

/// 瑞士刊物风分节头：充足顶部留白、干净的标题层级、可选右侧轻操作，杜绝无意义小圆点与装饰胶囊
public struct IceSectionHeader: View {
    public let title: String
    public var subtitle: String?
    public var trailingTitle: String?
    public var trailingAction: (() -> Void)?

    public init(
        _ title: String,
        subtitle: String? = nil,
        trailingTitle: String? = nil,
        trailingAction: (() -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.trailingTitle = trailingTitle
        self.trailingAction = trailingAction
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkSecondary)
                }
            }
            Spacer(minLength: 8)
            if let trailingTitle, let trailingAction {
                Button(action: trailingAction) {
                    HStack(spacing: 3) {
                        Text(trailingTitle)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                }
                .buttonStyle(.plain)
            } else if let trailingTitle {
                Text(trailingTitle)
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkTertiary)
            }
        }
    }
}

public struct IceHairline: View {
    public var insetLeading: CGFloat = 0

    public init(insetLeading: CGFloat = 0) {
        self.insetLeading = insetLeading
    }

    public var body: some View {
        Rectangle()
            .fill(IcePalette.hairline.opacity(0.85))
            .frame(height: 0.75)
            .padding(.leading, insetLeading)
    }
}

// MARK: - Precision Thermal & Quantitative Micro-Visualizations

/// 0°C – 35°C 精密冰温刻度轨（零 GeometryReader、带 9° / 16° / 25° 临界刻度标与光学圆珠）
public struct IceThermalTrackView: View, Equatable {
    public let progress: Double
    public let thumbColor: Color

    public init(progress: Double, thumbColor: Color) {
        self.progress = min(max(progress, 0.02), 0.98)
        self.thumbColor = thumbColor
    }

    public var body: some View {
        Canvas { ctx, size in
            let trackH: CGFloat = 6
            let trackY = (size.height - trackH) / 2
            let trackRect = CGRect(x: 0, y: trackY, width: size.width, height: trackH)
            let trackPath = Path(roundedRect: trackRect, cornerRadius: trackH / 2)

            ctx.fill(
                trackPath,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: IcePalette.sky.opacity(0.92), location: 0.0),
                        .init(color: IcePalette.aqua.opacity(0.92), location: 0.34),
                        .init(color: IcePalette.amber.opacity(0.92), location: 0.66),
                        .init(color: IcePalette.coral.opacity(0.94), location: 1.0),
                    ]),
                    startPoint: CGPoint(x: 0, y: size.height / 2),
                    endPoint: CGPoint(x: size.width, y: size.height / 2)
                )
            )

            // 温标临界切槽（9° / 16° / 25°）
            for mark in [9.0 / 35.0, 16.0 / 35.0, 25.0 / 35.0] {
                let x = size.width * mark
                let notch = CGRect(x: x - 0.75, y: trackY, width: 1.5, height: trackH)
                ctx.fill(Path(notch), with: .color(Color.white.opacity(0.75)))
            }

            // 光学圆珠游标
            let thumbD: CGFloat = 14
            let cx = max(thumbD / 2, min(size.width - thumbD / 2, size.width * progress))
            let glowRect = CGRect(x: cx - 10, y: (size.height - 20) / 2, width: 20, height: 20)
            ctx.fill(Path(ellipseIn: glowRect), with: .color(thumbColor.opacity(0.18)))

            let thumbRect = CGRect(x: cx - thumbD / 2, y: (size.height - thumbD) / 2, width: thumbD, height: thumbD)
            ctx.fill(Path(ellipseIn: thumbRect), with: .color(.white))
            ctx.stroke(Path(ellipseIn: thumbRect), with: .color(thumbColor), lineWidth: 3)
        }
        .frame(height: 20)
    }
}

/// 精密单色水平刻度条（可选 30 日基线刻度标）
public struct IceProgressBar: View, Equatable {
    public let progress: Double
    public let color: Color
    public var baselineMark: Double? = nil
    public var height: CGFloat = 5

    public init(progress: Double, color: Color, baselineMark: Double? = nil, height: CGFloat = 5) {
        self.progress = min(max(progress, 0.02), 1.0)
        self.color = color
        self.baselineMark = baselineMark
        self.height = height
    }

    public var body: some View {
        Canvas { ctx, size in
            let bgRect = CGRect(x: 0, y: (size.height - height) / 2, width: size.width, height: height)
            ctx.fill(Path(roundedRect: bgRect, cornerRadius: height / 2), with: .color(IcePalette.hairline.opacity(0.75)))

            let fillW = max(height, size.width * progress)
            let fillRect = CGRect(x: 0, y: (size.height - height) / 2, width: fillW, height: height)
            ctx.fill(Path(roundedRect: fillRect, cornerRadius: height / 2), with: .color(color.opacity(0.92)))

            if let base = baselineMark {
                let bx = max(1, min(size.width - 2, size.width * min(max(base, 0.02), 0.98)))
                let tick = CGRect(x: bx - 1.0, y: 0, width: 2.0, height: size.height)
                ctx.fill(Path(roundedRect: tick, cornerRadius: 1), with: .color(IcePalette.ink.opacity(0.65)))
            }
        }
        .frame(height: baselineMark != nil ? height + 5 : height)
    }
}

/// 精密游标卡尺（用于外资目标价区间：低 / 中位 / 高 + 可选参考现价指针）
public struct IceRangeGaugeView: View, Equatable {
    public let medianPosition: Double
    public let currentPosition: Double?

    public init(medianPosition: Double, currentPosition: Double? = nil) {
        self.medianPosition = min(max(medianPosition, 0.03), 0.97)
        self.currentPosition = currentPosition.map { min(max($0, 0.02), 0.98) }
    }

    public var body: some View {
        Canvas { ctx, size in
            let trackH: CGFloat = 7
            let y = (size.height - trackH) / 2
            let fullRect = CGRect(x: 0, y: y, width: size.width, height: trackH)
            ctx.fill(Path(roundedRect: fullRect, cornerRadius: trackH / 2), with: .color(IcePalette.hairline.opacity(0.85)))

            // 区间冰川渐变填充至中位值
            let medX = size.width * medianPosition
            let fillRect = CGRect(x: 0, y: y, width: max(trackH, medX), height: trackH)
            ctx.fill(
                Path(roundedRect: fillRect, cornerRadius: trackH / 2),
                with: .linearGradient(
                    Gradient(colors: [IcePalette.sky, IcePalette.aqua]),
                    startPoint: CGPoint(x: 0, y: size.height / 2),
                    endPoint: CGPoint(x: medX, y: size.height / 2)
                )
            )

            // 端标细刻线
            for edgeX in [CGFloat(1), size.width - 2] {
                ctx.fill(Path(CGRect(x: edgeX, y: y - 3, width: 1.5, height: trackH + 6)), with: .color(IcePalette.inkTertiary.opacity(0.6)))
            }

            // 若有参考现价，绘墨色竖针
            if let curPos = currentPosition {
                let cx = size.width * curPos
                let pin = CGRect(x: cx - 1.25, y: 1, width: 2.5, height: size.height - 2)
                ctx.fill(Path(roundedRect: pin, cornerRadius: 1.25), with: .color(IcePalette.ink))
            }

            // 中位值光学圆珠
            let d: CGFloat = 14
            let clampedMed = max(d / 2, min(size.width - d / 2, medX))
            let knob = CGRect(x: clampedMed - d / 2, y: (size.height - d) / 2, width: d, height: d)
            ctx.fill(Path(ellipseIn: knob), with: .color(.white))
            ctx.stroke(Path(ellipseIn: knob), with: .color(IcePalette.sky), lineWidth: 3)
        }
        .frame(height: 22)
    }
}

/// 精炼语义胶囊（保底 11pt 可读字号，克制透明度）
public struct IcePillBadge: View, Equatable {
    let text: String
    let color: Color
    var filled: Bool = false

    public init(_ text: String, color: Color = IcePalette.sky, filled: Bool = false) {
        self.text = text
        self.color = color
        self.filled = filled
    }

    public var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(filled ? Color.white : color)
            .padding(.horizontal, 8.5)
            .padding(.vertical, 3.5)
            .background(
                Capsule(style: .continuous)
                    .fill(filled ? color : color.opacity(0.10))
            )
    }
}

/// 兼容旧引用的紧凑冰晶徽标（委托给全新 LivingIceCoreView）
public struct IceCubeEmblem: View, Equatable {
    public var size: CGFloat = 46
    public var temperature: Double = 12.0

    public init(size: CGFloat = 46, temperature: Double = 12.0) {
        self.size = size
        self.temperature = temperature
    }

    public var body: some View {
        LivingIceCoreView(
            temperature: temperature,
            iceDepth: 76,
            crackCount: 0,
            crackIndex: 0,
            size: size,
            animated: false
        )
    }
}

public extension View {
    /// 轻盈刊物内容面（默认用于大模块承载，严禁嵌套使用）
    func iceGlassCard(cornerRadius: CGFloat = 20, padding: CGFloat = 16) -> some View {
        modifier(IceGlassCardModifier(cornerRadius: cornerRadius, padding: padding, heroTinted: false))
    }

    /// 光学主舞台冰面（用于冰核 Hero / 重要焦点）
    func iceHeroCard(cornerRadius: CGFloat = 24, padding: CGFloat = 18, accent: Color? = nil) -> some View {
        modifier(IceGlassCardModifier(cornerRadius: cornerRadius, padding: padding, heroTinted: true, accentColor: accent))
    }

    /// 极淡冷霜内嵌槽（零重边框、零冗余阴影，取代旧版套娃卡片）
    func iceSubTile(cornerRadius: CGFloat = 12) -> some View {
        self
            .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
