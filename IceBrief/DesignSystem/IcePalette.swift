import SwiftUI

/// 旗舰级「冰川微雾 × 纯白冰块」视觉体系 V3
/// - O(1) GPU 阴影（阴影只挂载在纯色/渐变 RoundedRectangle 背景原语上，绝不对子视图树做离屏 Alpha 光栅化，120fps 锁帧）
/// - 冰川微雾基底（#EDF6FD → #F6FAFE → #FAFCFF）自然衬出纯白立体冰棱卡片，告别平淡白框
public enum IcePalette {
    // 品牌冰色
    public static let sky = Color(red: 20 / 255, green: 142 / 255, blue: 236 / 255)        // #148EEC 冰晶蓝
    public static let aqua = Color(red: 14 / 255, green: 184 / 255, blue: 174 / 255)       // #0EB8AE 冰川青
    public static let glacier = Color(red: 236 / 255, green: 246 / 255, blue: 254 / 255)   // #ECF6FE 冰川微雾

    // 语义色（雾彩校准）
    public static let sage = Color(red: 20 / 255, green: 152 / 255, blue: 108 / 255)       // #14986C (美股涨 / Call 偏向)
    public static let amber = Color(red: 208 / 255, green: 120 / 255, blue: 22 / 255)      // #D07816 (升温 / 盘前 / 提醒)
    public static let coral = Color(red: 220 / 255, green: 72 / 255, blue: 76 / 255)       // #DC484C (美股跌 / Put 偏向 / 沸腾)
    public static let indigo = Color(red: 56 / 255, green: 98 / 255, blue: 214 / 255)      // #3862D6 (宏观 / 利率)
    public static let wisteria = Color(red: 122 / 255, green: 92 / 255, blue: 218 / 255)   // #7A5CDA (期权 / 产业链)
    public static let rose = Color(red: 214 / 255, green: 84 / 255, blue: 128 / 255)

    // 冰川微雾画布与中性文字
    public static let canvasWhite = Color(red: 245 / 255, green: 250 / 255, blue: 254 / 255) // #F5FAFE
    public static let frostTop = Color(red: 234 / 255, green: 245 / 255, blue: 253 / 255)    // #EAF5FD
    public static let frostBottom = Color(red: 249 / 255, green: 252 / 255, blue: 255 / 255) // #F9FCFF
    public static let subSurface = Color(red: 243 / 255, green: 248 / 255, blue: 253 / 255)  // #F3F8FD
    public static let editorialWhite = Color.white
    public static let ink = Color(red: 16 / 255, green: 25 / 255, blue: 42 / 255)
    public static let inkSecondary = Color(red: 94 / 255, green: 110 / 255, blue: 134 / 255)
    public static let hairline = Color(red: 217 / 255, green: 232 / 255, blue: 247 / 255)    // #D9E8F7 冰棱细边
    public static let heroBorder = Color(red: 186 / 255, green: 220 / 255, blue: 248 / 255)  // #BADCF8 冰晶主卡棱边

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
        thermalColor(for: temperature).opacity(0.095)
    }

    /// 语义名到品牌色映射（用于日报频道等）
    public static func accentColor(_ name: String) -> Color {
        switch name.lowercased() {
        case "amber", "premarket": return amber
        case "wisteria", "option": return wisteria
        case "aqua": return aqua
        case "sage": return sage
        case "coral": return coral
        case "indigo": return indigo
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

/// 极速 O(1) GPU 阴影「冰块」卡片：
/// 关键性能原则：`.shadow(...)` 必须只挂载在纯背景 `shape` 上，绝不能挂在包含子视图的容器外层，
/// 这样 CoreAnimation 直接使用解析圆角 shadowPath，元素再多滚动都稳锁 120fps。
public struct IceGlassCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let padding: CGFloat
    let heroTinted: Bool

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .background {
                if heroTinted {
                    shape
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color(red: 233 / 255, green: 246 / 255, blue: 255 / 255), location: 0.0),
                                    .init(color: Color(red: 246 / 255, green: 251 / 255, blue: 255 / 255), location: 0.42),
                                    .init(color: Color.white, location: 1.0),
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: IcePalette.sky.opacity(0.10), radius: 12, x: 0, y: 5)
                } else {
                    shape
                        .fill(Color.white)
                        .shadow(color: Color(red: 16 / 255, green: 62 / 255, blue: 112 / 255).opacity(0.055), radius: 10, x: 0, y: 4)
                }
            }
            .overlay {
                shape.strokeBorder(
                    heroTinted ? IcePalette.heroBorder : IcePalette.hairline,
                    lineWidth: heroTinted ? 1.15 : 0.9
                )
            }
    }
}

/// 旗舰级「冰川微雾 × 晶体折射」静帧画布：
/// - 实现 `Equatable` 永久返回 true，滚动或数据刷新绝不重绘背景
/// - 柔和冷白冰川基底自然托起纯白卡片，右上与左上铺极清透的立体冰块切面光束
public struct IceFrostBackground: View, Equatable {
    public init() {}

    public static func == (lhs: IceFrostBackground, rhs: IceFrostBackground) -> Bool {
        true
    }

    public var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: Color(red: 233 / 255, green: 245 / 255, blue: 254 / 255), location: 0.0),
                    .init(color: Color(red: 244 / 255, green: 250 / 255, blue: 254 / 255), location: 0.28),
                    .init(color: Color(red: 248 / 255, green: 251 / 255, blue: 255 / 255), location: 0.65),
                    .init(color: Color(red: 243 / 255, green: 248 / 255, blue: 253 / 255), location: 1.0),
                ],
                startPoint: .topTrailing,
                endPoint: .bottomLeading
            )

            // 顶部极淡立体冰晶棱面折射（静态矢量轻绘，零离屏缓冲）
            Canvas(opaque: false, colorMode: .linear, rendersAsynchronously: false) { context, size in
                let w = size.width
                let h = min(size.height, 440)

                // 右上主冰晶斜切面
                var facetA = Path()
                facetA.move(to: CGPoint(x: w * 0.44, y: 0))
                facetA.addLine(to: CGPoint(x: w, y: 0))
                facetA.addLine(to: CGPoint(x: w, y: h * 0.56))
                facetA.addLine(to: CGPoint(x: w * 0.66, y: h * 0.36))
                facetA.closeSubpath()
                context.fill(
                    facetA,
                    with: .linearGradient(
                        Gradient(colors: [Color.white.opacity(0.65), IcePalette.sky.opacity(0.08)]),
                        startPoint: CGPoint(x: w * 0.5, y: 0),
                        endPoint: CGPoint(x: w, y: h * 0.56)
                    )
                )
                context.stroke(facetA, with: .color(Color.white.opacity(0.85)), lineWidth: 1.0)

                // 右侧冰晶折射副棱面
                var facetB = Path()
                facetB.move(to: CGPoint(x: w * 0.66, y: h * 0.36))
                facetB.addLine(to: CGPoint(x: w, y: h * 0.56))
                facetB.addLine(to: CGPoint(x: w * 0.78, y: h * 0.80))
                facetB.addLine(to: CGPoint(x: w * 0.50, y: h * 0.52))
                facetB.closeSubpath()
                context.fill(facetB, with: .color(IcePalette.aqua.opacity(0.055)))
                context.stroke(facetB, with: .color(IcePalette.sky.opacity(0.11)), lineWidth: 0.75)

                // 左上清透霜晶小棱角
                var facetC = Path()
                facetC.move(to: CGPoint(x: 0, y: h * 0.04))
                facetC.addLine(to: CGPoint(x: w * 0.30, y: 0))
                facetC.addLine(to: CGPoint(x: w * 0.18, y: h * 0.29))
                facetC.addLine(to: CGPoint(x: 0, y: h * 0.36))
                facetC.closeSubpath()
                context.fill(facetC, with: .color(Color.white.opacity(0.45)))
                context.stroke(facetC, with: .color(IcePalette.sky.opacity(0.10)), lineWidth: 0.75)
            }
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }
}

/// 旗舰级纯矢量 3D 透光冰晶方块徽标（对齐设计稿冰块意象，零位图体积、3× 视网膜锐利）
public struct IceCubeEmblem: View, Equatable {
    public var size: CGFloat = 46

    public init(size: CGFloat = 46) {
        self.size = size
    }

    public var body: some View {
        let radius = max(10, size * 0.28)
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 242 / 255, green: 250 / 255, blue: 255 / 255),
                            Color(red: 222 / 255, green: 241 / 255, blue: 254 / 255),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.95), lineWidth: 1.2)
                )

            Canvas { ctx, sz in
                let cx = sz.width * 0.5
                let cy = sz.height * 0.5
                let r = min(sz.width, sz.height) * 0.34
                let dx = r * 0.866
                let dy = r * 0.50

                let top = CGPoint(x: cx, y: cy - r)
                let rightTop = CGPoint(x: cx + dx, y: cy - dy)
                let rightBot = CGPoint(x: cx + dx, y: cy + dy)
                let bottom = CGPoint(x: cx, y: cy + r)
                let leftBot = CGPoint(x: cx - dx, y: cy + dy)
                let leftTop = CGPoint(x: cx - dx, y: cy - dy)
                let center = CGPoint(x: cx, y: cy)

                // 顶面（高透白冰）
                var topFace = Path()
                topFace.move(to: top)
                topFace.addLine(to: rightTop)
                topFace.addLine(to: center)
                topFace.addLine(to: leftTop)
                topFace.closeSubpath()
                ctx.fill(
                    topFace,
                    with: .linearGradient(
                        Gradient(colors: [Color.white, Color(red: 214 / 255, green: 239 / 255, blue: 255 / 255)]),
                        startPoint: top,
                        endPoint: center
                    )
                )

                // 左侧面（清透冰青）
                var leftFace = Path()
                leftFace.move(to: leftTop)
                leftFace.addLine(to: center)
                leftFace.addLine(to: bottom)
                leftFace.addLine(to: leftBot)
                leftFace.closeSubpath()
                ctx.fill(
                    leftFace,
                    with: .linearGradient(
                        Gradient(colors: [Color(red: 162 / 255, green: 216 / 255, blue: 252 / 255), Color(red: 98 / 255, green: 184 / 255, blue: 244 / 255)]),
                        startPoint: leftTop,
                        endPoint: bottom
                    )
                )

                // 右侧面（深邃晶蓝）
                var rightFace = Path()
                rightFace.move(to: center)
                rightFace.addLine(to: rightTop)
                rightFace.addLine(to: rightBot)
                rightFace.addLine(to: bottom)
                rightFace.closeSubpath()
                ctx.fill(
                    rightFace,
                    with: .linearGradient(
                        Gradient(colors: [Color(red: 112 / 255, green: 194 / 255, blue: 250 / 255), Color(red: 36 / 255, green: 138 / 255, blue: 232 / 255)]),
                        startPoint: rightTop,
                        endPoint: bottom
                    )
                )

                // 内部悬浮霜核（赋予厚冰折射层次）
                let ir = r * 0.42
                let idx = ir * 0.866
                let idy = ir * 0.5
                var innerCore = Path()
                innerCore.move(to: CGPoint(x: cx, y: cy - ir))
                innerCore.addLine(to: CGPoint(x: cx + idx, y: cy - idy))
                innerCore.addLine(to: CGPoint(x: cx + idx, y: cy + idy))
                innerCore.addLine(to: CGPoint(x: cx, y: cy + ir))
                innerCore.addLine(to: CGPoint(x: cx - idx, y: cy + idy))
                innerCore.addLine(to: CGPoint(x: cx - idx, y: cy - idy))
                innerCore.closeSubpath()
                ctx.fill(innerCore, with: .color(Color.white.opacity(0.32)))

                // 冰棱高光线
                var ridge = Path()
                ridge.move(to: leftTop)
                ridge.addLine(to: center)
                ridge.addLine(to: rightTop)
                ridge.move(to: center)
                ridge.addLine(to: bottom)
                ctx.stroke(ridge, with: .color(Color.white.opacity(0.85)), lineWidth: max(0.9, sz.width * 0.025))

                var outline = Path()
                outline.move(to: top)
                outline.addLine(to: rightTop)
                outline.addLine(to: rightBot)
                outline.addLine(to: bottom)
                outline.addLine(to: leftBot)
                outline.addLine(to: leftTop)
                outline.closeSubpath()
                ctx.stroke(outline, with: .color(IcePalette.sky.opacity(0.45)), lineWidth: 0.8)
            }
        }
        .frame(width: size, height: size)
    }
}

/// 零 GeometryReader 的 0°C–35°C 温标进度轨（单次绘制，绝不触发滚动多轮重排）
public struct IceThermalTrackView: View, Equatable {
    public let progress: Double
    public let thumbColor: Color

    public init(progress: Double, thumbColor: Color) {
        self.progress = min(max(progress, 0.02), 0.98)
        self.thumbColor = thumbColor
    }

    public var body: some View {
        Canvas { ctx, size in
            let trackH: CGFloat = 5
            let trackY = (size.height - trackH) / 2
            let trackRect = CGRect(x: 0, y: trackY, width: size.width, height: trackH)
            let trackPath = Path(roundedRect: trackRect, cornerRadius: trackH / 2)
            ctx.fill(
                trackPath,
                with: .linearGradient(
                    Gradient(colors: [
                        IcePalette.sky.opacity(0.9),
                        IcePalette.aqua.opacity(0.9),
                        IcePalette.amber.opacity(0.9),
                        IcePalette.coral.opacity(0.9),
                    ]),
                    startPoint: CGPoint(x: 0, y: size.height / 2),
                    endPoint: CGPoint(x: size.width, y: size.height / 2)
                )
            )

            let thumbD: CGFloat = 12
            let cx = max(thumbD / 2, min(size.width - thumbD / 2, size.width * progress))
            let thumbRect = CGRect(x: cx - thumbD / 2, y: (size.height - thumbD) / 2, width: thumbD, height: thumbD)
            ctx.fill(Path(ellipseIn: thumbRect), with: .color(.white))
            ctx.stroke(Path(ellipseIn: thumbRect), with: .color(thumbColor), lineWidth: 2.6)
        }
        .frame(height: 14)
    }
}

/// 零 GeometryReader 的单色水平进度条（可选 30 日基线刻度标）
public struct IceProgressBar: View, Equatable {
    public let progress: Double
    public let color: Color
    public var baselineMark: Double? = nil
    public var height: CGFloat = 5

    public init(progress: Double, color: Color, baselineMark: Double? = nil, height: CGFloat = 5) {
        self.progress = min(max(progress, 0.03), 1.0)
        self.color = color
        self.baselineMark = baselineMark
        self.height = height
    }

    public var body: some View {
        Canvas { ctx, size in
            let bgRect = CGRect(x: 0, y: (size.height - height) / 2, width: size.width, height: height)
            ctx.fill(Path(roundedRect: bgRect, cornerRadius: height / 2), with: .color(IcePalette.hairline.opacity(0.85)))

            let fillW = max(height, size.width * progress)
            let fillRect = CGRect(x: 0, y: (size.height - height) / 2, width: fillW, height: height)
            ctx.fill(Path(roundedRect: fillRect, cornerRadius: height / 2), with: .color(color.opacity(0.88)))

            if let base = baselineMark {
                let bx = max(1, min(size.width - 2, size.width * min(max(base, 0.02), 0.98)))
                let tick = CGRect(x: bx - 0.75, y: 0, width: 1.5, height: size.height)
                ctx.fill(Path(tick), with: .color(IcePalette.ink.opacity(0.5)))
            }
        }
        .frame(height: baselineMark != nil ? height + 3 : height)
    }
}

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
            .padding(.vertical, 3.5)
            .background(
                Capsule(style: .continuous)
                    .fill(filled ? color : color.opacity(0.11))
            )
    }
}

public extension View {
    func iceGlassCard(cornerRadius: CGFloat = 18, padding: CGFloat = 15) -> some View {
        modifier(IceGlassCardModifier(cornerRadius: cornerRadius, padding: padding, heroTinted: false))
    }

    func iceHeroCard(cornerRadius: CGFloat = 20, padding: CGFloat = 16) -> some View {
        modifier(IceGlassCardModifier(cornerRadius: cornerRadius, padding: padding, heroTinted: true))
    }

    func iceSubTile(cornerRadius: CGFloat = 12) -> some View {
        self
            .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(IcePalette.hairline.opacity(0.8), lineWidth: 0.75)
            )
    }
}
