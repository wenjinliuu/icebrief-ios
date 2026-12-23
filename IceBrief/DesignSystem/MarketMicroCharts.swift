import SwiftUI

// MARK: - 1. Options Call vs Put Tug-of-War Balance Bar + Volume Energy Meter

public struct OptionTugOfWarBar: View, Equatable {
    public let callPct: Double // 0...100
    public let volumeX: Double?

    public init(callSharePct: Int?, cp: Double?, volumeX: Double?) {
        if let pct = callSharePct {
            self.callPct = min(max(Double(pct), 4), 96)
        } else if let cp, cp.isFinite, cp > 0 {
            let inferred = (cp / (1.0 + cp)) * 100.0
            self.callPct = min(max(inferred, 4), 96)
        } else {
            self.callPct = 50
        }
        self.volumeX = volumeX
    }

    public var body: some View {
        let putPct = max(4, 100 - callPct)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text("Call \(Int(callPct.rounded()))%")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(IcePalette.sage)
                Spacer()
                Text("Put \(Int(putPct.rounded()))%")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(IcePalette.coral)
            }

            GeometryReader { geo in
                let w = max(1, geo.size.width - 2.5)
                HStack(spacing: 2.5) {
                    Capsule(style: .continuous)
                        .fill(IceHue.jade.toneGradient)
                        .frame(width: max(6, w * (callPct / 100.0)))
                    Capsule(style: .continuous)
                        .fill(IceHue.crimson.toneGradient)
                        .frame(width: max(6, w * (putPct / 100.0)))
                }
            }
            .frame(height: 5.5)
        }
        .accessibilityHidden(true)
    }
}

/// Compact optical volume multiplier energy pips (visualizes 1x..5x+ surges cleanly).
public struct OptionSurgeEnergyPips: View, Equatable {
    public let multiple: Double
    public let hue: IceHue

    public init(multiple: Double, hue: IceHue = .wisteria) {
        self.multiple = max(0, multiple.isFinite ? multiple : 0)
        self.hue = hue
    }

    private var litCount: Int {
        if multiple >= 4.0 { return 5 }
        if multiple >= 2.8 { return 4 }
        if multiple >= 1.8 { return 3 }
        if multiple >= 1.1 { return 2 }
        return multiple > 0.1 ? 1 : 0
    }

    public var body: some View {
        HStack(alignment: .bottom, spacing: 2.5) {
            ForEach(0..<5, id: \.self) { idx in
                let h: CGFloat = 6 + CGFloat(idx) * 2.5
                let isLit = idx < litCount
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(isLit ? hue.verticalBarGradient : LinearGradient(colors: [IcePalette.hairline, IcePalette.hairline], startPoint: .top, endPoint: .bottom))
                    .frame(width: 4.5, height: h)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 2. Analyst Target Price Shift Caliper

public struct RatingTargetShiftChip: View, Equatable {
    public let tpOld: Double?
    public let tpNew: Double
    public let currency: String

    public init(tpOld: Double?, tpNew: Double, currency: String) {
        self.tpOld = tpOld
        self.tpNew = tpNew
        self.currency = currency
    }

    public var body: some View {
        let deltaPct: Double? = {
            guard let old = tpOld, old > 0 else { return nil }
            return ((tpNew - old) / old) * 100.0
        }()
        let isUp = (deltaPct ?? 1) >= 0
        let hue: IceHue = isUp ? .jade : .crimson

        VStack(alignment: .trailing, spacing: 3) {
            HStack(spacing: 4) {
                if let old = tpOld {
                    Text(IceFormat.currencyAmount(old, currency: currency))
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(IcePalette.inkTertiary)
                        .strikethrough(color: IcePalette.inkTertiary.opacity(0.6))
                    Image(systemName: "arrow.right")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(hue.ink)
                }
                Text(IceFormat.currencyAmount(tpNew, currency: currency))
                    .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(hue.ink)
            }

            if let pct = deltaPct, abs(pct) >= 0.5 {
                Text(IceFormat.signedPercent(pct, digits: 1))
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 2)
                    .background(hue.solidPillGradient, in: Capsule(style: .continuous))
            }
        }
    }
}

// MARK: - 3. Ice Crack Thermal Divergence Bar (Hot Facet vs Cold Facet)

public struct IceCrackDivergenceBar: View, Equatable {
    public let hotLabel: String
    public let coldLabel: String
    public let spread: Double

    public init(hotLabel: String, coldLabel: String, spread: Double) {
        self.hotLabel = hotLabel
        self.coldLabel = coldLabel
        self.spread = max(0, spread.isFinite ? spread : 0)
    }

    public var body: some View {
        let intensity = min(max(spread / 45.0, 0.22), 1.0)
        VStack(spacing: 5) {
            HStack(spacing: 6) {
                HStack(spacing: 4) {
                    Circle().fill(IceHue.coral.iconGradient).frame(width: 6, height: 6)
                    Text(hotLabel)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(IcePalette.warmingInk)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(String(format: "Δ %.1f°", spread))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(spread >= 28 ? IcePalette.coral : IcePalette.warmingInk)
                Spacer(minLength: 4)
                HStack(spacing: 4) {
                    Text(coldLabel)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(IcePalette.sky)
                        .lineLimit(1)
                    Circle().fill(IceHue.sky.iconGradient).frame(width: 6, height: 6)
                }
            }

            GeometryReader { geo in
                let mid = geo.size.width * 0.5
                let halfSpan = max(14, (mid - 4) * intensity)
                ZStack {
                    Capsule(style: .continuous)
                        .fill(IcePalette.subSurface)
                        .frame(height: 5.5)

                    HStack(spacing: 2) {
                        Capsule(style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [IceHue.coral.mark, IceHue.coral.soft],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: halfSpan, height: 5.5)
                        Capsule(style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [IceHue.sky.soft, IceHue.sky.mark],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: halfSpan, height: 5.5)
                    }

                    Rectangle()
                        .fill(IcePalette.ink.opacity(0.45))
                        .frame(width: 1.5, height: 9)
                }
            }
            .frame(height: 9)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 4. Cross-Asset Directional Mini Wave Glyph

public struct CrossAssetOpticalWave: View, Equatable {
    public let tone: String
    public let changePct: Double?

    public init(tone: String, changePct: Double?) {
        self.tone = tone
        self.changePct = changePct
    }

    private var hue: IceHue {
        switch tone.lowercased() {
        case "bull", "up": return .jade
        case "bear", "down": return .crimson
        case "warn", "hot", "amber": return .coral
        default: return .sky
        }
    }

    private var trendSign: Double {
        if let pct = changePct, pct.isFinite, abs(pct) >= 0.05 {
            return pct > 0 ? 1.0 : -1.0
        }
        switch tone.lowercased() {
        case "bull", "up": return 1.0
        case "bear", "down": return -1.0
        default: return 0.0
        }
    }

    public var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let pts: [CGPoint]
            if trendSign > 0 {
                pts = [
                    CGPoint(x: 1, y: h * 0.78),
                    CGPoint(x: w * 0.28, y: h * 0.64),
                    CGPoint(x: w * 0.52, y: h * 0.70),
                    CGPoint(x: w * 0.76, y: h * 0.34),
                    CGPoint(x: w - 1, y: h * 0.18),
                ]
            } else if trendSign < 0 {
                pts = [
                    CGPoint(x: 1, y: h * 0.22),
                    CGPoint(x: w * 0.28, y: h * 0.36),
                    CGPoint(x: w * 0.52, y: h * 0.30),
                    CGPoint(x: w * 0.76, y: h * 0.66),
                    CGPoint(x: w - 1, y: h * 0.82),
                ]
            } else {
                pts = [
                    CGPoint(x: 1, y: h * 0.52),
                    CGPoint(x: w * 0.33, y: h * 0.44),
                    CGPoint(x: w * 0.66, y: h * 0.56),
                    CGPoint(x: w - 1, y: h * 0.50),
                ]
            }

            var line = Path()
            line.move(to: pts[0])
            for i in 1..<pts.count {
                let prev = pts[i - 1]
                let cur = pts[i]
                let midX = (prev.x + cur.x) / 2
                line.addCurve(
                    to: cur,
                    control1: CGPoint(x: midX, y: prev.y),
                    control2: CGPoint(x: midX, y: cur.y)
                )
            }

            var fill = line
            fill.addLine(to: CGPoint(x: w - 1, y: h))
            fill.addLine(to: CGPoint(x: 1, y: h))
            fill.closeSubpath()

            ctx.fill(
                fill,
                with: .linearGradient(
                    Gradient(colors: [hue.mark.opacity(0.24), hue.soft.opacity(0.02)]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: h)
                )
            )
            ctx.stroke(
                line,
                with: .linearGradient(
                    Gradient(colors: [hue.soft, hue.mark]),
                    startPoint: CGPoint(x: 0, y: h / 2),
                    endPoint: CGPoint(x: w, y: h / 2)
                ),
                style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)
            )
        }
        .frame(height: 18)
        .accessibilityHidden(true)
    }
}
