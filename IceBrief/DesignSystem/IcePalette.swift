import SwiftUI

/// 雾彩 14 色与纯白冰霜画布体系（对齐 ima-research-options / shared/palette.js 与 docs/mockups/）
public enum IcePalette {
    // 品牌主色
    public static let sky = Color(red: 22 / 255, green: 150 / 255, blue: 240 / 255)        // #1696F0
    public static let aqua = Color(red: 14 / 255, green: 192 / 255, blue: 180 / 255)       // #0EC0B4

    // 语义色（雾彩 14 色校准）
    public static let sage = Color(red: 25 / 255, green: 153 / 255, blue: 109 / 255)       // #19996D (美股涨 / Call 偏向)
    public static let amber = Color(red: 204 / 255, green: 122 / 255, blue: 24 / 255)      // #CC7A18 (升温 / 提醒)
    public static let coral = Color(red: 220 / 255, green: 74 / 255, blue: 74 / 255)       // #DC4A4A (美股跌 / Put 偏向 / 沸腾)
    public static let indigo = Color(red: 46 / 255, green: 98 / 255, blue: 212 / 255)      // #2E62D4 (宏观 / 锚点)
    public static let wisteria = Color(red: 118 / 255, green: 96 / 255, blue: 214 / 255)   // #7660D6 (产业链专题)
    public static let rose = Color(red: 214 / 255, green: 84 / 255, blue: 128 / 255)       // #D65480

    // 中性色与冰霜画布
    public static let frostTop = Color(red: 246 / 255, green: 250 / 255, blue: 255 / 255)  // #F6FAFF
    public static let frostBottom = Color(red: 238 / 255, green: 245 / 255, blue: 252 / 255) // #EEF5FC
    public static let editorialWhite = Color.white
    public static let ink = Color(red: 21 / 255, green: 30 / 255, blue: 48 / 255)
    public static let inkSecondary = Color(red: 92 / 255, green: 106 / 255, blue: 128 / 255)
    public static let hairline = Color(red: 216 / 255, green: 228 / 255, blue: 242 / 255)

    /// 0°C – 35°C 温标对应语义色
    public static func thermalColor(for temperature: Double) -> Color {
        switch temperature {
        case ..<9.0: return sky
        case 9.0..<16.0: return aqua
        case 16.0..<25.0: return amber
        default: return coral
        }
    }

    /// 温标柔雾底色（用于矩阵冰块与胶囊）
    public static func thermalSurface(for temperature: Double) -> Color {
        thermalColor(for: temperature).opacity(0.13)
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

public struct IceGlassCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let padding: CGFloat

    public func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.88), lineWidth: 1)
            )
            .shadow(color: IcePalette.sky.opacity(0.08), radius: 14, x: 0, y: 6)
    }
}

public struct IceFrostBackground: View {
    public init() {}

    public var body: some View {
        LinearGradient(
            colors: [IcePalette.frostTop, IcePalette.frostBottom],
            startPoint: .top,
            endPoint: .bottom
        )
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
            .padding(.vertical, 3)
            .background(
                Capsule(style: .continuous)
                    .fill(filled ? color : color.opacity(0.13))
            )
    }
}

public extension View {
    func iceGlassCard(cornerRadius: CGFloat = 22, padding: CGFloat = 16) -> some View {
        modifier(IceGlassCardModifier(cornerRadius: cornerRadius, padding: padding))
    }
}
