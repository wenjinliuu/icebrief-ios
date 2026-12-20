import SwiftUI

/// Small text and controls use high-contrast ink. Luminous colors are reserved for marks.
public enum IcePalette {
    public static let sky = HeatScale.color(0x075be1)
    public static let deepFrost = HeatScale.color(0x124ccf)
    public static let aqua = HeatScale.color(0x006f74)
    public static let blueLight = HeatScale.color(0x009fff)
    public static let mintLight = HeatScale.color(0x00d9b8)
    public static let brandGradient = LinearGradient(
        colors: [sky, blueLight, mintLight], startPoint: .leading, endPoint: .trailing
    )
    public static let glacier = HeatScale.color(0xdcefff)
    public static let iceMist = HeatScale.color(0xf1faff)

    public static let sage = HeatScale.color(0x007755)
    public static let amber = HeatScale.color(0xbd3907)
    public static let coral = HeatScale.color(0xd3154b)
    public static let indigo = HeatScale.color(0x5247de)
    public static let wisteria = HeatScale.color(0x763ed8)
    public static let rose = HeatScale.color(0xc01872)
    public static let warming = HeatScale.color(0xff7140)
    static let turquoise = HeatScale.color(0x008b9b)
    static let gainMark = HeatScale.color(0x00a576)
    static let lossMark = HeatScale.color(0xff3868)
    static let sun = HeatScale.color(0xffc141)
    static let coldMark = HeatScale.color(0x006eff)
    public static let radarLine = sky

    public static let canvasWhite = Color.white
    public static let frostTop = iceMist
    public static let frostBottom = canvasWhite
    public static let subSurface = HeatScale.color(0xeff6ff)
    public static let sectionBand = HeatScale.color(0xf4f8ff)
    public static let editorialWhite = canvasWhite
    public static let ink = HeatScale.color(0x0a1a38)
    public static let inkSecondary = HeatScale.color(0x405675)
    public static let inkTertiary = HeatScale.color(0x556a86)
    public static let hairline = HeatScale.color(0xe1ebf7)
    public static let heroBorder = HeatScale.color(0xd4e8f5)

    /// Text uses high-contrast inks. The gradient endpoints are for chart fills.
    public static func thermalColor(for temperature: Double) -> Color {
        if temperature < -5 { return sky }
        if temperature > 5 { return amber }
        return inkSecondary
    }

    /// 温标极淡底色
    public static func thermalSurface(for temperature: Double) -> Color {
        thermalColor(for: temperature).opacity(0.085)
    }

    /// 温标对应的极微氛围色（用于活体冰核光晕等局部呼应）
    public static func atmosphereTint(for temperature: Double) -> Color {
        switch temperature {
        case ..<(-15.0):
            return Color(red: 222 / 255, green: 240 / 255, blue: 255 / 255)
        case (-15.0)...5.0:
            return Color(red: 228 / 255, green: 248 / 255, blue: 252 / 255)
        case ...30.0:
            return Color(red: 252 / 255, green: 245 / 255, blue: 238 / 255)
        default:
            return Color(red: 254 / 255, green: 242 / 255, blue: 243 / 255)
        }
    }

    /// 语义名到品牌色映射（用于日报频道等）
    public static func accentColor(_ name: String) -> Color {
        switch name.lowercased() {
        case "amber": return amber
        case "premarket": return sky
        case "wisteria": return wisteria
        case "option": return aqua
        case "aqua": return aqua
        case "sage": return sage
        case "coral": return coral
        case "indigo", "research": return indigo
        default: return sky
        }
    }

    /// 客观涨跌 / 方向语义色（美股绿涨红跌）
    public static func changeColor(_ change: Double) -> Color {
        guard change.isFinite, change != 0 else { return inkSecondary }
        return change > 0 ? sage : coral
    }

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

// MARK: - Pure White Gallery Canvas (纯净白底，彻底告别灰蓝渐变背景)

/// 全站统一纯白画布：
/// - 视觉上严格呈现 `#FFFFFF` 纯白纸面，让 K 线、数字、活体冰核与 Liquid Glass 悬浮按钮纤毫毕现
/// - 保留 `temperature` 分桶等价性以兼容单测与零重绘契约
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

    public var body: some View {
        Color.white.ignoresSafeArea()
    }
}

// MARK: - Minimal Content Surfaces (克制收敛：仅极少数独立封面/订阅卡使用，主体列表一律直铺纯白)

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
                    shape.fill(
                        LinearGradient(
                            colors: [IcePalette.subSurface.opacity(0.65), tint.opacity(0.045)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                } else {
                    shape.fill(IcePalette.subSurface.opacity(0.55))
                }
            }
            .overlay {
                shape.strokeBorder(
                    heroTinted ? tint.opacity(0.18) : IcePalette.hairline,
                    lineWidth: 0.75
                )
            }
    }
}

// MARK: - Brokerage Section Header, Hairline & Section Band

/// 专业券商/瑞士刊物分节头：清晰主标题 + 可选右侧轻操作，无多余圆点和堆砌胶囊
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
                    .font(.headline.bold())
                    .tracking(-0.2)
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
            .fill(IcePalette.hairline)
            .frame(height: 0.5)
            .padding(.leading, insetLeading)
    }
}

/// 专业证券页面级 5pt 极浅分区带（在纯白直铺布局中优雅区隔大模块，零卡片笨重感）
public struct IceSectionBand: View {
    public var height: CGFloat = 5

    public init(height: CGFloat = 5) {
        self.height = height
    }

    public var body: some View {
        Rectangle()
            .fill(IcePalette.sectionBand)
            .frame(height: height)
    }
}

// MARK: - Precision Thermal & Quantitative Micro-Visualizations

/// -50° ～ +50° 对称冰度刻度轨（带 -30° / 0° 冰点 / +30° 临界切槽与光学游标）
public struct IceThermalTrackView: View, Equatable {
    public let progress: Double
    public let thumbColor: Color

    public init(progress: Double, thumbColor: Color) {
        self.progress = min(max(progress, 0.02), 0.98)
        self.thumbColor = thumbColor
    }

    public var body: some View {
        Canvas { ctx, size in
            let trackH: CGFloat = 5.5
            let trackY = (size.height - trackH) / 2
            let trackRect = CGRect(x: 0, y: trackY, width: size.width, height: trackH)
            let trackPath = Path(roundedRect: trackRect, cornerRadius: trackH / 2)

            ctx.fill(
                trackPath,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: IcePalette.deepFrost.opacity(0.95), location: 0.0),
                        .init(color: IcePalette.sky.opacity(0.92), location: 0.28),
                        .init(color: IcePalette.hairline, location: 0.50),
                        .init(color: IcePalette.warming.opacity(0.8), location: 0.74),
                        .init(color: IcePalette.warming, location: 1.0),
                    ]),
                    startPoint: CGPoint(x: 0, y: size.height / 2),
                    endPoint: CGPoint(x: size.width, y: size.height / 2)
                )
            )

            // -30° (0.20) / 0° 冰点 (0.50) / +30° (0.80) 临界切槽
            for (idx, mark) in [0.20, 0.50, 0.80].enumerated() {
                let x = size.width * mark
                let notchH = idx == 1 ? trackH + 4.0 : trackH
                let notchY = (size.height - notchH) / 2
                let notch = CGRect(x: x - 0.85, y: notchY, width: 1.7, height: notchH)
                ctx.fill(Path(roundedRect: notch, cornerRadius: 0.85), with: .color(idx == 1 ? IcePalette.ink.opacity(0.55) : Color.white.opacity(0.85)))
            }

            let thumbD: CGFloat = 13
            let cx = max(thumbD / 2, min(size.width - thumbD / 2, size.width * progress))
            let glowRect = CGRect(x: cx - 9, y: (size.height - 18) / 2, width: 18, height: 18)
            ctx.fill(Path(ellipseIn: glowRect), with: .color(thumbColor.opacity(0.16)))

            let thumbRect = CGRect(x: cx - thumbD / 2, y: (size.height - thumbD) / 2, width: thumbD, height: thumbD)
            ctx.fill(Path(ellipseIn: thumbRect), with: .color(.white))
            ctx.stroke(Path(ellipseIn: thumbRect), with: .color(thumbColor), lineWidth: 2.8)
        }
        .frame(height: 18)
    }
}

/// 以 0° 冰点为中轴的双向刻度条（负温向左延伸，正温向右延伸，可选 30 日基线标）
public struct IceDivergingBar: View, Equatable {
    public let temperature: Double
    public let color: Color
    public var baselineTemperature: Double? = nil
    public var height: CGFloat = 5.5

    public init(temperature: Double, color: Color, baselineTemperature: Double? = nil, height: CGFloat = 5.5) {
        self.temperature = IceIndexCalculator.clampTemperature(temperature)
        self.color = color
        self.baselineTemperature = baselineTemperature.map { IceIndexCalculator.clampTemperature($0) }
        self.height = height
    }

    public var body: some View {
        Canvas { ctx, size in
            let y = (size.height - height) / 2
            let bgRect = CGRect(x: 0, y: y, width: size.width, height: height)
            ctx.fill(Path(roundedRect: bgRect, cornerRadius: height / 2), with: .color(IcePalette.hairline))

            let midX = size.width * 0.5
            let valX = size.width * IceIndexCalculator.normalizedProgress(for: temperature)
            let startX = min(midX, valX)
            let fillW = max(height * 0.85, abs(valX - midX))
            let fillRect = CGRect(x: startX, y: y, width: fillW, height: height)
            ctx.fill(Path(roundedRect: fillRect, cornerRadius: height / 2), with: .color(color.opacity(0.92)))

            // 0° 冰点中轴线
            let zeroLine = CGRect(x: midX - 0.6, y: 1, width: 1.2, height: size.height - 2)
            ctx.fill(Path(zeroLine), with: .color(IcePalette.inkTertiary.opacity(0.55)))

            // 可选 30 日基线刻度标
            if let base = baselineTemperature {
                let bx = max(1, min(size.width - 2, size.width * IceIndexCalculator.normalizedProgress(for: base)))
                let tick = CGRect(x: bx - 1.0, y: 0, width: 2.0, height: size.height)
                ctx.fill(Path(roundedRect: tick, cornerRadius: 1), with: .color(IcePalette.ink.opacity(0.68)))
            }
        }
        .frame(height: baselineTemperature != nil ? height + 5 : height + 2)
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
            ctx.fill(Path(roundedRect: bgRect, cornerRadius: height / 2), with: .color(IcePalette.hairline))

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

/// 精密游标卡尺（外资目标价 / 52 周区间：低 / 中位 / 高 + 现价墨色指针）
public struct IceRangeGaugeView: View, Equatable {
    public let medianPosition: Double
    public let currentPosition: Double?

    public init(medianPosition: Double, currentPosition: Double? = nil) {
        self.medianPosition = min(max(medianPosition, 0.03), 0.97)
        self.currentPosition = currentPosition.map { min(max($0, 0.02), 0.98) }
    }

    public var body: some View {
        Canvas { ctx, size in
            let trackH: CGFloat = 6
            let y = (size.height - trackH) / 2
            let fullRect = CGRect(x: 0, y: y, width: size.width, height: trackH)
            ctx.fill(Path(roundedRect: fullRect, cornerRadius: trackH / 2), with: .color(IcePalette.hairline))

            let medX = size.width * medianPosition
            let fillRect = CGRect(x: 0, y: y, width: max(trackH, medX), height: trackH)
            ctx.fill(
                Path(roundedRect: fillRect, cornerRadius: trackH / 2),
                with: .linearGradient(
                    Gradient(colors: [IcePalette.sky, IcePalette.mintLight]),
                    startPoint: CGPoint(x: 0, y: size.height / 2),
                    endPoint: CGPoint(x: medX, y: size.height / 2)
                )
            )

            for edgeX in [CGFloat(1), size.width - 2] {
                ctx.fill(Path(CGRect(x: edgeX, y: y - 3, width: 1.5, height: trackH + 6)), with: .color(IcePalette.inkTertiary.opacity(0.6)))
            }

            if let curPos = currentPosition {
                let cx = size.width * curPos
                let pin = CGRect(x: cx - 1.25, y: 1, width: 2.5, height: size.height - 2)
                ctx.fill(Path(roundedRect: pin, cornerRadius: 1.25), with: .color(IcePalette.ink))
            }

            let d: CGFloat = 13
            let clampedMed = max(d / 2, min(size.width - d / 2, medX))
            let knob = CGRect(x: clampedMed - d / 2, y: (size.height - d) / 2, width: d, height: d)
            ctx.fill(Path(ellipseIn: knob), with: .color(.white))
            ctx.stroke(Path(ellipseIn: knob), with: .color(IcePalette.sky), lineWidth: 2.8)
        }
        .frame(height: 20)
    }
}

/// 精炼语义胶囊（11pt 保底字号）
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
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(filled ? Color.white : color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(filled ? color : color.opacity(0.09))
            )
    }
}

/// 兼容旧引用的紧凑冰晶徽标
public struct IceCubeEmblem: View, Equatable {
    public var size: CGFloat = 46
    public var temperature: Double = 0.0

    public init(size: CGFloat = 46, temperature: Double = 0.0) {
        self.size = size
        self.temperature = temperature
    }

    public var body: some View {
        LivingIceCoreView(
            band: IceThermalBand.from(temperature: temperature),
            size: size,
            animated: false
        )
    }
}

public extension View {
    func iceGlassCard(cornerRadius: CGFloat = 16, padding: CGFloat = 16) -> some View {
        modifier(IceGlassCardModifier(cornerRadius: cornerRadius, padding: padding, heroTinted: false))
    }

    func iceHeroCard(cornerRadius: CGFloat = 18, padding: CGFloat = 18, accent: Color? = nil) -> some View {
        modifier(IceGlassCardModifier(cornerRadius: cornerRadius, padding: padding, heroTinted: true, accentColor: accent))
    }

    func iceSubTile(cornerRadius: CGFloat = 10) -> some View {
        self
            .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

/// A consistent channel mark in the Today rail and the digest index.
struct ReportGlyph: View {
    let kind: DailyReportKind
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 36

    init(kind: DailyReportKind) { self.kind = kind }

    private var highlight: Color {
        switch kind {
        case .premarket: IcePalette.coldMark
        case .option: IcePalette.turquoise
        case .research: IcePalette.wisteria
        }
    }

    var body: some View {
        let size = min(side, 42)
        Image(systemName: kind.systemImage)
            .font(.system(size: size * 0.51, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                LinearGradient(colors: [highlight, IcePalette.accentColor(kind.rawValue)],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                in: .rect(cornerRadius: size * 0.32)
            )
            .accessibilityHidden(true)
    }
}
