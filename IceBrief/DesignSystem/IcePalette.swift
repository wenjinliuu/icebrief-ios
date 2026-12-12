import SwiftUI

/// 纯白冰块极简视觉体系 V2（120fps 零实时高斯模糊开销 · 雾彩 14 色校准）
public enum IcePalette {
    // 品牌冰色
    public static let sky = Color(red: 22 / 255, green: 148 / 255, blue: 238 / 255)        // #1694EE 冰晶蓝
    public static let aqua = Color(red: 14 / 255, green: 186 / 255, blue: 176 / 255)       // #0EBAB0 冰川青
    public static let glacier = Color(red: 242 / 255, green: 248 / 255, blue: 255 / 255)   // #F2F8FF 极淡冰雾

    // 语义色（克制雾彩）
    public static let sage = Color(red: 22 / 255, green: 152 / 255, blue: 108 / 255)       // #16986C (美股涨 / Call 偏向)
    public static let amber = Color(red: 204 / 255, green: 122 / 255, blue: 24 / 255)      // #CC7A18 (升温 / 提醒)
    public static let coral = Color(red: 218 / 255, green: 72 / 255, blue: 76 / 255)       // #DA484C (美股跌 / Put 偏向 / 沸腾)
    public static let indigo = Color(red: 52 / 255, green: 98 / 255, blue: 212 / 255)      // #3462D4 (宏观 / 锚点)
    public static let wisteria = Color(red: 118 / 255, green: 96 / 255, blue: 214 / 255)   // #7660D6 (产业链)
    public static let rose = Color(red: 214 / 255, green: 84 / 255, blue: 128 / 255)

    // 纯白冰块基底与中性文字
    public static let canvasWhite = Color.white
    public static let frostTop = Color(red: 247 / 255, green: 251 / 255, blue: 255 / 255)  // #F7FBFF
    public static let frostBottom = Color.white
    public static let subSurface = Color(red: 246 / 255, green: 250 / 255, blue: 254 / 255) // #F6FAFE
    public static let editorialWhite = Color.white
    public static let ink = Color(red: 18 / 255, green: 26 / 255, blue: 42 / 255)
    public static let inkSecondary = Color(red: 100 / 255, green: 114 / 255, blue: 136 / 255)
    public static let hairline = Color(red: 226 / 255, green: 237 / 255, blue: 248 / 255)  // #E2EDF8 冰棱细线
    public static let iceEdgeTop = Color.white
    public static let iceEdgeBottom = Color(red: 210 / 255, green: 228 / 255, blue: 246 / 255)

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

/// 极简「冰块」卡片：纯白高透基底 + 顶部微光冰面渐层 + 1pt 冰棱切边 + 极轻投影（零 live backdrop blur，锁定 120fps）
public struct IceGlassCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let padding: CGFloat

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 248 / 255, green: 252 / 255, blue: 255 / 255),
                        Color.white,
                        Color.white,
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: shape
            )
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color(red: 214 / 255, green: 232 / 255, blue: 250 / 255).opacity(0.95),
                            Color(red: 231 / 255, green: 241 / 255, blue: 250 / 255).opacity(0.85),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            )
            .overlay(alignment: .top) {
                // 极细冰块顶部折射高光线，赋予冰块切面通透感
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .inset(by: 1)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.95), Color.clear],
                            startPoint: .top,
                            endPoint: UnitPoint(x: 0.5, y: 0.28)
                        ),
                        lineWidth: 1
                    )
                    .allowsHitTesting(false)
            }
            .shadow(color: IcePalette.sky.opacity(0.05), radius: 8, x: 0, y: 3)
    }
}

/// 纯白冰块画布背景：95%+ 极净纯白，顶部铺极淡若隐若现的几何冰块切面折射（静态轻绘，零滚动开销）
public struct IceFrostBackground: View {
    public init() {}

    public var body: some View {
        ZStack {
            Color.white

            // 顶部极淡冰川微光，向下迅速融入纯白
            LinearGradient(
                stops: [
                    .init(color: IcePalette.sky.opacity(0.055), location: 0.0),
                    .init(color: IcePalette.aqua.opacity(0.025), location: 0.16),
                    .init(color: Color.white.opacity(0.0), location: 0.36),
                ],
                startPoint: .topTrailing,
                endPoint: .bottomLeading
            )

            // 极淡几何冰块切面纹理（opacity 0.03–0.05，干净高级不喧宾夺主）
            Canvas { context, size in
                let w = size.width
                let h = min(size.height, 420)

                // 右上大冰块斜切面
                var facetA = Path()
                facetA.move(to: CGPoint(x: w * 0.56, y: 0))
                facetA.addLine(to: CGPoint(x: w, y: 0))
                facetA.addLine(to: CGPoint(x: w, y: h * 0.52))
                facetA.addLine(to: CGPoint(x: w * 0.70, y: h * 0.34))
                facetA.closeSubpath()
                context.fill(facetA, with: .color(IcePalette.sky.opacity(0.032)))
                context.stroke(facetA, with: .color(IcePalette.sky.opacity(0.06)), lineWidth: 0.75)

                // 右上折射副切面
                var facetB = Path()
                facetB.move(to: CGPoint(x: w * 0.70, y: h * 0.34))
                facetB.addLine(to: CGPoint(x: w, y: h * 0.52))
                facetB.addLine(to: CGPoint(x: w * 0.78, y: h * 0.72))
                facetB.addLine(to: CGPoint(x: w * 0.54, y: h * 0.48))
                facetB.closeSubpath()
                context.fill(facetB, with: .color(IcePalette.aqua.opacity(0.024)))
                context.stroke(facetB, with: .color(IcePalette.sky.opacity(0.045)), lineWidth: 0.65)

                // 左上极淡冰晶棱角
                var facetC = Path()
                facetC.move(to: CGPoint(x: 0, y: h * 0.08))
                facetC.addLine(to: CGPoint(x: w * 0.24, y: 0))
                facetC.addLine(to: CGPoint(x: w * 0.16, y: h * 0.26))
                facetC.addLine(to: CGPoint(x: 0, y: h * 0.34))
                facetC.closeSubpath()
                context.fill(facetC, with: .color(IcePalette.sky.opacity(0.022)))
                context.stroke(facetC, with: .color(IcePalette.sky.opacity(0.04)), lineWidth: 0.6)
            }
            .drawingGroup()
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }
}

public struct IcePillBadge: View {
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
            .padding(.vertical, 3.5)
            .background(
                Capsule(style: .continuous)
                    .fill(filled ? color : color.opacity(0.095))
            )
    }
}

public extension View {
    func iceGlassCard(cornerRadius: CGFloat = 18, padding: CGFloat = 15) -> some View {
        modifier(IceGlassCardModifier(cornerRadius: cornerRadius, padding: padding))
    }

    func iceSubTile(cornerRadius: CGFloat = 12) -> some View {
        self
            .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(IcePalette.hairline.opacity(0.85), lineWidth: 0.8)
            )
    }
}
