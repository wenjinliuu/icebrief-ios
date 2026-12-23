import SwiftUI

/// Luminous Mist-Chroma Hue Families (V7 Crystalline Mist)
/// Each hue carries synchronized tiers:
/// - `mark`: vibrant graphic/chart/accent fill (matches IceBrief 3D ice & editorial posters)
/// - `soft`: ~38% white-mixed same-hue light stop for monochromatic gradients
/// - `ink`: calibrated ≥ 4.5:1 WCAG AA readable ink on pure white
/// - `mistStart` / `mistMid` / `border`: delicate diagonal same-hue surface wash & hairline
public enum IceHue: String, CaseIterable, Sendable {
    case sky        // Primary Glacier Ice Blue (#1696F0)
    case cobalt     // Deep Frost Cobalt (#3170F2)
    case aqua       // Crystal Seafoam (#0EC0B4)
    case coral      // Vibrant Warm Coral / Premarket (#FF6A36)
    case wisteria   // Translucent Lavender / Options (#A178F7)
    case indigo     // Periwinkle / Research & SEC (#6884F5)
    case orchid     // Editorial Orchid / Digest (#CF5ADC)
    case amber      // Bright Tangerine-Amber (#FF9F1A)
    case jade       // US Bull / Gain (#0FB586)
    case crimson    // US Bear / Loss / Divergence (#EA384D)
    case rose       // Berry Rose (#F0488A)
    case slate      // Cool Neutral Mist (#8D96AC)

    var markHex: Int {
        switch self {
        case .sky:      0x1696f0
        case .cobalt:   0x3170f2
        case .aqua:     0x0ec0b4
        case .coral:    0xff6a36
        case .wisteria: 0xa178f7
        case .indigo:   0x6884f5
        case .orchid:   0xcf5adc
        case .amber:    0xff9f1a
        case .jade:     0x0fb586
        case .crimson:  0xea384d
        case .rose:     0xf0488a
        case .slate:    0x8d96ac
        }
    }

    var softHex: Int {
        switch self {
        case .sky:      0x6ec5fa
        case .cobalt:   0x80aafa
        case .aqua:     0x6ce4dc
        case .coral:    0xffa584
        case .wisteria: 0xceb8fc
        case .indigo:   0xaabbfa
        case .orchid:   0xe8a2f0
        case .amber:    0xffc970
        case .jade:     0x63dbb7
        case .crimson:  0xff8291
        case .rose:     0xf995bc
        case .slate:    0xc8cfdf
        }
    }

    var inkHex: Int {
        switch self {
        case .sky:      0x0b74cc
        case .cobalt:   0x1a5fd1
        case .aqua:     0x047a74
        case .coral:    0xc94116
        case .wisteria: 0x7046dc
        case .indigo:   0x4357d8
        case .orchid:   0xa130b2
        case .amber:    0xad5600
        case .jade:     0x057d58
        case .crimson:  0xcc1e35
        case .rose:     0xc62064
        case .slate:    0x55607a
        }
    }

    /// Deepened vivid stop for high-contrast white-text gradient pills (e.g. +1.30% / active capsules)
    var solidDeepHex: Int {
        switch self {
        case .sky:      0x0e7de0
        case .cobalt:   0x205ee0
        case .aqua:     0x07988f
        case .coral:    0xe65322
        case .wisteria: 0x7d51e5
        case .indigo:   0x4c64e2
        case .orchid:   0xb33cc4
        case .amber:    0xd97706
        case .jade:     0x07966b
        case .crimson:  0xd42238
        case .rose:     0xd62d71
        case .slate:    0x68728a
        }
    }

    public var mark: Color { HeatScale.color(markHex) }
    public var soft: Color { HeatScale.color(softHex) }
    public var ink: Color { HeatScale.color(inkHex) }
    public var solidDeep: Color { HeatScale.color(solidDeepHex) }

    public var pillFill: Color { HeatScale.mix(markHex, 0xffffff, fraction: 0.90) }
    public var pillBorder: Color { HeatScale.mix(markHex, 0xffffff, fraction: 0.74) }
    public var mistStart: Color { HeatScale.mix(markHex, 0xffffff, fraction: 0.89) }
    public var mistMid: Color { HeatScale.mix(markHex, 0xffffff, fraction: 0.955) }
    /// Slightly richer poster-grade Bento wash (soft colorful top-left fading into luminous crystal white)
    public var bentoStart: Color { HeatScale.mix(markHex, 0xffffff, fraction: 0.84) }
    public var bentoMid: Color { HeatScale.mix(markHex, 0xffffff, fraction: 0.94) }
    public var cardBorder: Color { HeatScale.mix(markHex, 0xffffff, fraction: 0.76) }
    public var bentoBorder: Color { HeatScale.mix(markHex, 0xffffff, fraction: 0.70) }

    /// Same-hue horizontal luminous gradient (soft -> vibrant mark)
    public var toneGradient: LinearGradient {
        LinearGradient(colors: [soft, mark], startPoint: .leading, endPoint: .trailing)
    }

    /// Same-hue vertical bar/chart gradient (vibrant mark at top -> soft at bottom)
    public var verticalBarGradient: LinearGradient {
        LinearGradient(colors: [mark, soft], startPoint: .top, endPoint: .bottom)
    }

    /// Same-hue diagonal badge/icon gradient (soft -> mark)
    public var iconGradient: LinearGradient {
        LinearGradient(colors: [soft, mark], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Same-hue high-contrast gradient for white text pills/buttons
    public var solidPillGradient: LinearGradient {
        LinearGradient(colors: [mark, solidDeep], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Same-hue diagonal mist wash fading smoothly into crisp white
    public var mistGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: mistStart, location: 0.0),
                .init(color: mistMid, location: 0.56),
                .init(color: Color.white, location: 1.0),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// V9 Luminous Poster Bento Tile wash (colorful top-left fading into pure white bottom-right for seamless crystal pairing)
    public var bentoGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: bentoStart, location: 0.0),
                .init(color: bentoMid, location: 0.50),
                .init(color: Color.white, location: 1.0),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// Translucent chart area wash in the exact same hue
    public func areaGradient(topOpacity: Double = 0.28, bottomOpacity: Double = 0.02) -> LinearGradient {
        LinearGradient(
            colors: [mark.opacity(topOpacity), soft.opacity(bottomOpacity)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

/// IceBrief V7 Crystalline Mist Palette
/// - Signature glacier ice-blue primary (#1696F0 mark / #0B74CC calibrated ink)
/// - Luminous mist-chroma secondary hues with abundant same-hue gradients
/// - Whisper ice-porcelain outer canvas (#F4F7FC) elevating crisp pure-white (#FFFFFF) cards
public enum IcePalette {
    // Primary Glacier Ice Blue (calibrated inks ≥ 4.5:1 on white)
    public static let sky = IceHue.sky.ink
    public static let deepFrost = IceHue.cobalt.ink
    public static let aqua = IceHue.aqua.ink

    // Vibrant graphic marks & light gradient stops
    public static let skyMark = IceHue.sky.mark
    public static let blueLight = IceHue.sky.soft
    public static let mintLight = IceHue.aqua.mark
    public static let mintSoft = IceHue.aqua.soft
    public static let cobaltMark = IceHue.cobalt.mark

    /// Primary same-hue crystal ice-blue gradient
    public static let brandGradient = LinearGradient(
        colors: [IceHue.sky.soft, IceHue.sky.mark],
        startPoint: .leading,
        endPoint: .trailing
    )

    /// Crisp white-text primary CTA/pill same-hue ice-blue gradient
    public static let primaryPillGradient = IceHue.sky.solidPillGradient

    // Mist tints
    public static let glacier = HeatScale.color(0xe7f4ff)
    public static let iceMist = HeatScale.color(0xf4f9ff)

    // Calibrated semantic inks (all ≥ 4.5:1 against #FFFFFF)
    public static let sage = IceHue.jade.ink
    public static let amber = IceHue.amber.ink
    public static let warmingInk = IceHue.coral.ink
    public static let coral = IceHue.crimson.ink
    public static let indigo = IceHue.indigo.ink
    public static let wisteria = IceHue.wisteria.ink
    public static let orchid = IceHue.orchid.ink
    public static let rose = IceHue.rose.ink

    // Vibrant marks for charts, bars, dots & icons
    public static let warming = IceHue.coral.mark
    public static let warmingSoft = IceHue.coral.soft
    static let turquoise = IceHue.aqua.mark
    static let gainMark = IceHue.jade.mark
    static let gainSoft = IceHue.jade.soft
    static let lossMark = IceHue.crimson.mark
    static let lossSoft = IceHue.crimson.soft
    static let sun = IceHue.amber.mark
    static let coldMark = IceHue.sky.mark
    static let wisteriaMark = IceHue.wisteria.mark
    static let indigoMark = IceHue.indigo.mark
    public static let radarLine = IceHue.sky.mark

    // Neutral Pure-White Editorial Surface Hierarchy (V8 Frameless Pure White × V7 Luminous Mist-Chroma)
    public static let canvas = Color.white                      // Open pure-white editorial canvas (zero card walls)
    public static let canvasWhite = Color.white                 // Crisp pure-white surface
    public static let frostTop = iceMist
    public static let frostBottom = canvasWhite
    public static let subSurface = HeatScale.color(0xf5f8fc)    // Quiet cool-mist inner pill / track on white
    public static let sectionBand = HeatScale.color(0xf4f7fc)   // Whisper structural separator band between major zones
    public static let editorialWhite = canvasWhite
    public static let ink = HeatScale.color(0x161b2e)           // Deep refined slate-ink (not harsh black)
    public static let inkSecondary = HeatScale.color(0x4a546e)
    public static let inkTertiary = HeatScale.color(0x626d87)
    public static let hairline = HeatScale.color(0xebf0f7)      // Gossamer editorial row divider
    public static let cardBorder = HeatScale.color(0xe3ebf6)    // Subtle crisp border for focal/grid tiles
    public static let heroBorder = HeatScale.color(0xd4e8fa)
    public static let cardShadow = Color(.sRGB, red: 16 / 255, green: 42 / 255, blue: 88 / 255, opacity: 0.036)

    // MARK: - Hue Mapping Helpers

    public static func hue(forTemperature temperature: Double) -> IceHue {
        if temperature < -5 { return .sky }
        if temperature > 5 { return .coral }
        return .aqua
    }

    public static func hue(forBand band: IceThermalBand) -> IceHue {
        switch band {
        case .deepFreeze, .hardFrost: return .cobalt
        case .lightChill: return .sky
        case .icePoint: return .aqua
        case .earlyThaw: return .amber
        case .warming, .boiling: return .coral
        }
    }

    public static func hue(forReport kind: DailyReportKind) -> IceHue {
        switch kind {
        case .premarket: return .coral
        case .option: return .wisteria
        case .research: return .sky
        }
    }

    public static func hue(forAccentName name: String) -> IceHue {
        switch name.lowercased() {
        case "premarket", "coral", "warm": return .coral
        case "option", "wisteria": return .wisteria
        case "research", "sky", "blue": return .sky
        case "digest", "gallery", "orchid": return .orchid
        case "amber", "warn", "hot": return .amber
        case "aqua", "mint": return .aqua
        case "sage", "jade", "bull", "up", "call": return .jade
        case "crimson", "bear", "down", "put": return .crimson
        case "indigo", "sec": return .indigo
        case "rose", "berry": return .rose
        default: return .sky
        }
    }

    /// Calibrated high-contrast thermal text ink
    public static func thermalColor(for temperature: Double) -> Color {
        if temperature < -5 { return sky }
        if temperature > 5 { return warmingInk }
        return aqua
    }

    public static func thermalSurface(for temperature: Double) -> Color {
        hue(forTemperature: temperature).pillFill
    }

    /// Subtle atmosphere tint for temperature bucketing
    public static func atmosphereTint(for temperature: Double) -> Color {
        switch temperature {
        case ..<(-15.0):
            return HeatScale.color(0xe3f2ff)
        case (-15.0)...5.0:
            return HeatScale.color(0xe7faf8)
        case ...30.0:
            return HeatScale.color(0xfff2eb)
        default:
            return HeatScale.color(0xffeae6)
        }
    }

    /// Semantic channel accent color (Premarket coral, Option wisteria, Research sky)
    public static func accentColor(_ name: String) -> Color {
        hue(forAccentName: name).ink
    }

    /// Objective US stock gain/loss color (jade up, crimson down)
    public static func changeColor(_ change: Double) -> Color {
        guard change.isFinite, change != 0 else { return inkSecondary }
        return change > 0 ? sage : coral
    }

    public static func changeBadgeGradient(_ change: Double) -> LinearGradient {
        guard change.isFinite, change != 0 else { return IceHue.slate.solidPillGradient }
        return change > 0 ? IceHue.jade.solidPillGradient : IceHue.crimson.solidPillGradient
    }

    public static func toneColor(_ tone: String) -> Color {
        switch tone.lowercased() {
        case "bull", "up", "call": return sage
        case "bear", "down", "put": return coral
        case "warn", "hot", "amber": return warmingInk
        default: return inkSecondary
        }
    }

    public static func optionLeanColor(_ lean: String) -> Color {
        if lean.contains("Call") { return sage }
        if lean.contains("Put") { return coral }
        if lean.contains("分歧") { return warmingInk }
        return inkSecondary
    }
}

// MARK: - Pure White / Porcelain Surface Containers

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
        IcePalette.canvas.ignoresSafeArea()
    }
}

/// Crisp pure-white elevated paper card on the cool porcelain canvas (O(1) shadowPath via shape fill).
public struct IcePaperCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let padding: CGFloat

    public init(cornerRadius: CGFloat = 20, padding: CGFloat = 16) {
        self.cornerRadius = cornerRadius
        self.padding = padding
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .background(
                shape
                    .fill(Color.white)
                    .shadow(color: IcePalette.cardShadow, radius: 10, x: 0, y: 3)
            )
            .overlay(
                shape.strokeBorder(IcePalette.cardBorder, lineWidth: 0.85)
            )
    }
}

/// Signature same-hue diagonal mist wash card (inspired by our editorial posters).
public struct IceMistCardModifier: ViewModifier {
    let hue: IceHue
    let cornerRadius: CGFloat
    let padding: CGFloat

    public init(hue: IceHue = .sky, cornerRadius: CGFloat = 18, padding: CGFloat = 14) {
        self.hue = hue
        self.cornerRadius = cornerRadius
        self.padding = padding
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .background(shape.fill(hue.mistGradient))
            .overlay(shape.strokeBorder(hue.cardBorder, lineWidth: 0.9))
    }
}

/// V9 Optical Crystal Bento Tile: poster-grade same-hue mist wash + top-edge specular white highlight
/// + delicate tinted ambient elevation (one hue owns one modular block).
public struct IceBentoTileModifier: ViewModifier {
    let hue: IceHue
    let cornerRadius: CGFloat
    let padding: CGFloat

    public init(hue: IceHue = .sky, cornerRadius: CGFloat = 22, padding: CGFloat = 14) {
        self.hue = hue
        self.cornerRadius = cornerRadius
        self.padding = padding
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .background(
                shape
                    .fill(hue.bentoGradient)
                    .shadow(color: hue.mark.opacity(0.085), radius: 14, x: 0, y: 5)
                    .shadow(color: IcePalette.cardShadow, radius: 4, x: 0, y: 1.5)
            )
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.95), hue.bentoBorder],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
            )
    }
}

/// Sharp geometric editorial numeric typography helpers (V9: precision terminal contrast, zero childish rounded blobs).
public enum IceTypography {
    public static func heroNum(_ size: CGFloat = 52) -> Font {
        .system(size: size, weight: .heavy, design: .default)
    }

    public static func metricNum(_ size: CGFloat = 20) -> Font {
        .system(size: size, weight: .bold, design: .default)
    }

    public static func microMono(_ size: CGFloat = 10, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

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
        let tint = accentColor ?? IcePalette.skyMark

        content
            .padding(padding)
            .background {
                if heroTinted {
                    shape
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: tint.opacity(0.09), location: 0.0),
                                    .init(color: tint.opacity(0.03), location: 0.55),
                                    .init(color: Color.white, location: 1.0),
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: IcePalette.cardShadow, radius: 10, x: 0, y: 3)
                } else {
                    shape
                        .fill(Color.white)
                        .shadow(color: IcePalette.cardShadow, radius: 10, x: 0, y: 3)
                }
            }
            .overlay {
                shape.strokeBorder(
                    heroTinted ? tint.opacity(0.24) : IcePalette.cardBorder,
                    lineWidth: 0.85
                )
            }
    }
}

// MARK: - Editorial Section Header, Hairline & Section Band

/// Refined editorial section header with either a subtle same-hue vertical accent capsule
/// or an optional Tier-2 two-tone Keyline square emblem for landmark sections.
public struct IceSectionHeader: View {
    public let title: String
    public var subtitle: String?
    public var accent: IceHue?
    public var icon: IceIcon?
    public var trailingTitle: String?
    public var trailingAction: (() -> Void)?

    public init(
        _ title: String,
        subtitle: String? = nil,
        accent: IceHue? = .sky,
        icon: IceIcon? = nil,
        trailingTitle: String? = nil,
        trailingAction: (() -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.accent = accent
        self.icon = icon
        self.trailingTitle = trailingTitle
        self.trailingAction = trailingAction
    }

    public var body: some View {
        HStack(alignment: .center, spacing: icon == nil ? 8 : 9) {
            if let icon {
                IceGlyph(icon, hue: accent ?? .sky, container: .square(26))
            } else if let accent {
                Capsule(style: .continuous)
                    .fill(accent.verticalBarGradient)
                    .frame(width: 3.5, height: subtitle == nil ? 16 : 26)
                    .accessibilityHidden(true)
            }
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
                    .font(.caption.weight(.medium))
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
            .frame(height: 0.65)
            .padding(.leading, insetLeading)
    }
}

/// Whisper structural band separating major logical sections on pure `#FFFFFF` canvas.
public struct IceSectionBand: View {
    public var height: CGFloat = 6

    public init(height: CGFloat = 6) {
        self.height = height
    }

    public var body: some View {
        Rectangle()
            .fill(IcePalette.sectionBand)
            .frame(height: height)
    }
}

// MARK: - Precision Thermal & Quantitative Micro-Visualizations (Same-Hue Gradients)

/// Linear -50° ~ +50° crystalline thermal rail with exact 0° zero-point notch and luminous orb thumb.
/// Cleanly replaces the circular dial behind the 3D ice cube.
public struct IceThermalTrackView: View, Equatable {
    public let progress: Double
    public let thumbColor: Color

    public init(progress: Double, thumbColor: Color) {
        self.progress = min(max(progress, 0.02), 0.98)
        self.thumbColor = thumbColor
    }

    public var body: some View {
        Canvas { ctx, size in
            let trackH: CGFloat = 6.0
            let trackY = (size.height - trackH) / 2
            let trackRect = CGRect(x: 0, y: trackY, width: size.width, height: trackH)
            let trackPath = Path(roundedRect: trackRect, cornerRadius: trackH / 2)

            ctx.fill(
                trackPath,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: IceHue.cobalt.mark, location: 0.0),
                        .init(color: IceHue.sky.mark, location: 0.24),
                        .init(color: IceHue.sky.soft, location: 0.41),
                        .init(color: IceHue.aqua.soft.opacity(0.85), location: 0.50),
                        .init(color: IceHue.coral.soft, location: 0.64),
                        .init(color: IceHue.coral.mark, location: 0.86),
                        .init(color: IceHue.crimson.mark, location: 1.0),
                    ]),
                    startPoint: CGPoint(x: 0, y: size.height / 2),
                    endPoint: CGPoint(x: size.width, y: size.height / 2)
                )
            )

            // Subtle -30° / 0° / +30° precision notches
            for (idx, mark) in [0.20, 0.50, 0.80].enumerated() {
                let x = size.width * mark
                let notchH = idx == 1 ? trackH + 4.5 : trackH
                let notchY = (size.height - notchH) / 2
                let notch = CGRect(x: x - 0.85, y: notchY, width: 1.7, height: notchH)
                ctx.fill(
                    Path(roundedRect: notch, cornerRadius: 0.85),
                    with: .color(idx == 1 ? IcePalette.ink.opacity(0.45) : Color.white.opacity(0.9))
                )
            }

            let thumbD: CGFloat = 13.5
            let cx = max(thumbD / 2, min(size.width - thumbD / 2, size.width * progress))
            let glowRect = CGRect(x: cx - 10, y: (size.height - 20) / 2, width: 20, height: 20)
            ctx.fill(Path(ellipseIn: glowRect), with: .color(thumbColor.opacity(0.20)))

            let thumbRect = CGRect(x: cx - thumbD / 2, y: (size.height - thumbD) / 2, width: thumbD, height: thumbD)
            ctx.fill(Path(ellipseIn: thumbRect), with: .color(.white))
            ctx.stroke(Path(ellipseIn: thumbRect), with: .color(thumbColor), lineWidth: 3.0)
        }
        .frame(height: 20)
    }
}

/// 0°-centered diverging bar with luminous same-hue gradient fill and optional 30D baseline tick.
public struct IceDivergingBar: View, Equatable {
    public let temperature: Double
    public let color: Color
    public var baselineTemperature: Double? = nil
    public var height: CGFloat = 6.0

    public init(temperature: Double, color: Color, baselineTemperature: Double? = nil, height: CGFloat = 6.0) {
        self.temperature = IceIndexCalculator.clampTemperature(temperature)
        self.color = color
        self.baselineTemperature = baselineTemperature.map { IceIndexCalculator.clampTemperature($0) }
        self.height = height
    }

    public var body: some View {
        Canvas { ctx, size in
            let y = (size.height - height) / 2
            let bgRect = CGRect(x: 0, y: y, width: size.width, height: height)
            ctx.fill(Path(roundedRect: bgRect, cornerRadius: height / 2), with: .color(IcePalette.subSurface))

            let midX = size.width * 0.5
            let valX = size.width * IceIndexCalculator.normalizedProgress(for: temperature)
            let startX = min(midX, valX)
            let fillW = max(height * 0.9, abs(valX - midX))
            let fillRect = CGRect(x: startX, y: y, width: fillW, height: height)

            let hue = IcePalette.hue(forTemperature: temperature)
            let startColor = temperature >= 0 ? hue.soft : hue.mark
            let endColor = temperature >= 0 ? hue.mark : hue.soft
            ctx.fill(
                Path(roundedRect: fillRect, cornerRadius: height / 2),
                with: .linearGradient(
                    Gradient(colors: [startColor, endColor]),
                    startPoint: CGPoint(x: startX, y: size.height / 2),
                    endPoint: CGPoint(x: startX + fillW, y: size.height / 2)
                )
            )

            // 0° axis tick
            let zeroLine = CGRect(x: midX - 0.65, y: 1, width: 1.3, height: size.height - 2)
            ctx.fill(Path(zeroLine), with: .color(IcePalette.inkTertiary.opacity(0.45)))

            if let base = baselineTemperature {
                let bx = max(1, min(size.width - 2, size.width * IceIndexCalculator.normalizedProgress(for: base)))
                let tick = CGRect(x: bx - 1.1, y: 0, width: 2.2, height: size.height)
                ctx.fill(Path(roundedRect: tick, cornerRadius: 1.1), with: .color(IcePalette.ink.opacity(0.68)))
            }
        }
        .frame(height: baselineTemperature != nil ? height + 5 : height + 2)
    }
}

/// Same-hue horizontal progress bar (soft light start -> vivid saturated tip, matching our posters).
public struct IceProgressBar: View, Equatable {
    public let progress: Double
    public let color: Color
    public var hue: IceHue? = nil
    public var baselineMark: Double? = nil
    public var height: CGFloat = 6

    public init(
        progress: Double,
        color: Color = IcePalette.skyMark,
        hue: IceHue? = nil,
        baselineMark: Double? = nil,
        height: CGFloat = 6
    ) {
        self.progress = min(max(progress, 0.02), 1.0)
        self.color = color
        self.hue = hue
        self.baselineMark = baselineMark
        self.height = height
    }

    public var body: some View {
        Canvas { ctx, size in
            let bgRect = CGRect(x: 0, y: (size.height - height) / 2, width: size.width, height: height)
            ctx.fill(Path(roundedRect: bgRect, cornerRadius: height / 2), with: .color(IcePalette.subSurface))

            let fillW = max(height, size.width * progress)
            let fillRect = CGRect(x: 0, y: (size.height - height) / 2, width: fillW, height: height)
            let startC = hue?.soft ?? color.opacity(0.48)
            let endC = hue?.mark ?? color
            ctx.fill(
                Path(roundedRect: fillRect, cornerRadius: height / 2),
                with: .linearGradient(
                    Gradient(colors: [startC, endC]),
                    startPoint: CGPoint(x: 0, y: size.height / 2),
                    endPoint: CGPoint(x: fillW, y: size.height / 2)
                )
            )

            if let base = baselineMark {
                let bx = max(1, min(size.width - 2, size.width * min(max(base, 0.02), 0.98)))
                let tick = CGRect(x: bx - 1.0, y: 0, width: 2.0, height: size.height)
                ctx.fill(Path(roundedRect: tick, cornerRadius: 1), with: .color(IcePalette.ink.opacity(0.65)))
            }
        }
        .frame(height: baselineMark != nil ? height + 5 : height)
    }
}

/// Precision range caliper gauge with same-hue Ice-Blue gradient fill (target prices / 52W range).
public struct IceRangeGaugeView: View, Equatable {
    public let medianPosition: Double
    public let currentPosition: Double?

    public init(medianPosition: Double, currentPosition: Double? = nil) {
        self.medianPosition = min(max(medianPosition, 0.03), 0.97)
        self.currentPosition = currentPosition.map { min(max($0, 0.02), 0.98) }
    }

    public var body: some View {
        Canvas { ctx, size in
            let trackH: CGFloat = 6.5
            let y = (size.height - trackH) / 2
            let fullRect = CGRect(x: 0, y: y, width: size.width, height: trackH)
            ctx.fill(Path(roundedRect: fullRect, cornerRadius: trackH / 2), with: .color(IcePalette.subSurface))

            let medX = size.width * medianPosition
            let fillRect = CGRect(x: 0, y: y, width: max(trackH, medX), height: trackH)
            ctx.fill(
                Path(roundedRect: fillRect, cornerRadius: trackH / 2),
                with: .linearGradient(
                    Gradient(colors: [IceHue.sky.soft, IceHue.sky.mark]),
                    startPoint: CGPoint(x: 0, y: size.height / 2),
                    endPoint: CGPoint(x: medX, y: size.height / 2)
                )
            )

            for edgeX in [CGFloat(1), size.width - 2] {
                ctx.fill(Path(CGRect(x: edgeX, y: y - 3, width: 1.5, height: trackH + 6)), with: .color(IcePalette.inkTertiary.opacity(0.45)))
            }

            if let curPos = currentPosition {
                let cx = size.width * curPos
                let pin = CGRect(x: cx - 1.3, y: 1, width: 2.6, height: size.height - 2)
                ctx.fill(Path(roundedRect: pin, cornerRadius: 1.3), with: .color(IcePalette.ink))
            }

            let d: CGFloat = 13.5
            let clampedMed = max(d / 2, min(size.width - d / 2, medX))
            let glow = CGRect(x: clampedMed - 9.5, y: (size.height - 19) / 2, width: 19, height: 19)
            ctx.fill(Path(ellipseIn: glow), with: .color(IceHue.sky.mark.opacity(0.18)))

            let knob = CGRect(x: clampedMed - d / 2, y: (size.height - d) / 2, width: d, height: d)
            ctx.fill(Path(ellipseIn: knob), with: .color(.white))
            ctx.stroke(Path(ellipseIn: knob), with: .color(IceHue.sky.mark), lineWidth: 2.8)
        }
        .frame(height: 20)
    }
}

/// Refined Mist-Tinted Pill Badge (poster-inspired soft tinted fill + crisp thin border, or solid same-hue gradient).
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
        let shape = Capsule(style: .continuous)
        Text(text)
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)
            .foregroundStyle(filled ? Color.white : color)
            .padding(.horizontal, 8.5)
            .padding(.vertical, 3.5)
            .background {
                if filled {
                    shape.fill(
                        LinearGradient(
                            colors: [color.opacity(0.86), color],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                } else {
                    shape.fill(color.opacity(0.10))
                }
            }
            .overlay {
                if !filled {
                    shape.strokeBorder(color.opacity(0.22), lineWidth: 0.7)
                }
            }
    }
}

/// Compact ice cube emblem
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
    func icePaperCard(cornerRadius: CGFloat = 20, padding: CGFloat = 16) -> some View {
        modifier(IcePaperCardModifier(cornerRadius: cornerRadius, padding: padding))
    }

    func iceMistCard(hue: IceHue = .sky, cornerRadius: CGFloat = 18, padding: CGFloat = 14) -> some View {
        modifier(IceMistCardModifier(hue: hue, cornerRadius: cornerRadius, padding: padding))
    }

    func iceBentoTile(hue: IceHue = .sky, cornerRadius: CGFloat = 22, padding: CGFloat = 14) -> some View {
        modifier(IceBentoTileModifier(hue: hue, cornerRadius: cornerRadius, padding: padding))
    }

    func iceGlassCard(cornerRadius: CGFloat = 18, padding: CGFloat = 16) -> some View {
        modifier(IceGlassCardModifier(cornerRadius: cornerRadius, padding: padding, heroTinted: false))
    }

    func iceHeroCard(cornerRadius: CGFloat = 20, padding: CGFloat = 18, accent: Color? = nil) -> some View {
        modifier(IceGlassCardModifier(cornerRadius: cornerRadius, padding: padding, heroTinted: true, accentColor: accent))
    }

    func iceSubTile(cornerRadius: CGFloat = 11) -> some View {
        self
            .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(IcePalette.hairline, lineWidth: 0.65)
            )
    }
}

/// Consistent same-hue gradient channel badge matching our editorial poster system:
/// - Premarket: Vibrant Coral (#FFA584 -> #FF6A36)
/// - Option: Soft Wisteria (#CEB8FC -> #A178F7)
/// - Research: Glacier Ice Blue (#6EC5FA -> #1696F0)
struct ReportGlyph: View {
    let kind: DailyReportKind
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 36

    init(kind: DailyReportKind) { self.kind = kind }

    private var hue: IceHue { IcePalette.hue(forReport: kind) }

    var body: some View {
        let size = min(side, 42)
        IceGlyph(kind.iceIcon, hue: hue, container: .filledSquare(size))
    }
}
