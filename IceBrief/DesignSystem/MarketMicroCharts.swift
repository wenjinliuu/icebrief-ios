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

// MARK: - 5. Poster-Grade Option CP Center-Zero Deviation Bar & Cards (Direct Option-Report Visual Grammar)

/// Center-zero calibrated deviation track modeled directly after our Option Pro Report (`.dev .track`):
/// - `#EEF1F7` pill track with `25%` & `75%` precision quarter ticks
/// - Sharp dark `#3A3B4E` center baseline needle extending above/below track
/// - Same-hue emerald (positive) / crimson (negative) directional gradient bar growing out from center
public struct OptionCPDeviationBar: View, Equatable {
    /// Deviation percentage from baseline (e.g. `-23.0` means 23% below normal CP; clamped to `-60...+60` visually)
    public let deviationPct: Double
    public var maxScalePct: Double = 55.0
    public var showLabel: Bool = true

    public init(deviationPct: Double, maxScalePct: Double = 55.0, showLabel: Bool = true) {
        self.deviationPct = deviationPct.isFinite ? deviationPct : 0
        self.maxScalePct = max(10.0, maxScalePct)
        self.showLabel = showLabel
    }

    public var body: some View {
        let clamped = min(max(deviationPct / maxScalePct, -1.0), 1.0)
        let isPositive = deviationPct >= 0
        let hue: IceHue = abs(deviationPct) < 2.0 ? .slate : (isPositive ? .jade : .crimson)

        HStack(spacing: 8) {
            Canvas { ctx, size in
                let trackH: CGFloat = 10
                let y = (size.height - trackH) / 2
                let trackRect = CGRect(x: 0, y: y, width: size.width, height: trackH)
                ctx.fill(Path(roundedRect: trackRect, cornerRadius: trackH / 2), with: .color(HeatScale.color(0xeef1f7)))

                // Quarter ticks at 25% & 75%
                for frac in [0.25, 0.75] {
                    let tx = size.width * frac
                    let tick = CGRect(x: tx - 0.75, y: y + 2, width: 1.5, height: trackH - 4)
                    ctx.fill(Path(tick), with: .color(HeatScale.color(0xd5d9e6)))
                }

                // Directional gradient fill from center
                let midX = size.width * 0.5
                let span = abs(clamped) * (size.width * 0.48)
                let fillW = max(abs(deviationPct) < 1.0 ? 3 : 6, span)
                let fillX = isPositive ? midX : (midX - fillW)
                let fillRect = CGRect(x: fillX, y: y, width: fillW, height: trackH)
                let startC = isPositive ? hue.soft : hue.mark
                let endC = isPositive ? hue.mark : hue.soft
                let fillOpacity = abs(deviationPct) < 5.0 ? 0.55 : 1.0

                ctx.fill(
                    Path(roundedRect: fillRect, cornerRadius: trackH / 2),
                    with: .linearGradient(
                        Gradient(colors: [startC.opacity(fillOpacity), endC.opacity(fillOpacity)]),
                        startPoint: CGPoint(x: fillX, y: size.height / 2),
                        endPoint: CGPoint(x: fillX + fillW, y: size.height / 2)
                    )
                )

                // Dark center zero baseline needle
                let needle = CGRect(x: midX - 1.25, y: 0, width: 2.5, height: size.height)
                ctx.fill(Path(roundedRect: needle, cornerRadius: 1.25), with: .color(HeatScale.color(0x3a3b4e)))
            }
            .frame(height: 16)

            if showLabel {
                Text(String(format: "%+.0f%%", deviationPct))
                    .font(IceTypography.microMono(11.5))
                    .foregroundStyle(abs(deviationPct) < 2.0 ? IcePalette.inkSecondary : hue.ink)
                    .frame(minWidth: 40, alignment: .trailing)
            }
        }
        .accessibilityHidden(true)
    }
}

/// 3-dot activity confidence indicator matching `.cdots` in the Option Pro Report.
public struct OptionConfidenceDots: View, Equatable {
    public let level: Int // 1...3
    public var accent: Color = IceHue.wisteria.mark

    public init(level: Int, accent: Color = IceHue.wisteria.mark) {
        self.level = min(max(level, 1), 3)
        self.accent = accent
    }

    public var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<3, id: \.self) { idx in
                Circle()
                    .fill(idx < level ? accent : HeatScale.color(0xdfe2ec))
                    .frame(width: 6, height: 6)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Market-wide CP vs Baseline Hero KPI Card (Option Report `.kpis` aesthetic natively in SwiftUI).
struct OptionMarketSummaryCard: View {
    let radar: OptionRadarDTO
    let onOpenReport: () -> Void

    private var deviationPct: Double? {
        guard let cp = radar.marketCp, let base = radar.marketCpBase, base > 0 else { return nil }
        return ((cp - base) / base) * 100.0
    }

    private var moodLabel: String {
        guard let dev = deviationPct else { return "中性均衡" }
        if dev >= 10 { return "偏多扩张" }
        if dev <= -10 { return "偏谨慎" }
        return dev < -1.5 ? "略谨慎" : (dev > 1.5 ? "略偏多" : "中性均衡")
    }

    private var moodColor: Color {
        guard let dev = deviationPct else { return IcePalette.wisteria }
        if dev >= 5 { return IcePalette.sage }
        if dev <= -5 { return IcePalette.coral }
        return IcePalette.wisteria
    }

    var body: some View {
        Button(action: onOpenReport) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .center, spacing: 8) {
                    Text("全市场 CP · 大盘情绪")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.inkSecondary)
                    Spacer()
                    if radar.strongCount > 0 {
                        Text("强异动 \(radar.strongCount)（AI链 \(radar.aiStrongCount)）")
                            .font(IceTypography.microMono(10, weight: .bold))
                            .foregroundStyle(IcePalette.wisteria)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(IceHue.wisteria.pillFill, in: Capsule(style: .continuous))
                    }
                }

                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    if let cp = radar.marketCp {
                        Text(String(format: "%.2f", cp))
                            .font(IceTypography.heroNum(34))
                            .monospacedDigit()
                            .tracking(-1.0)
                            .foregroundStyle(IcePalette.ink)
                    }
                    IcePillBadge(moodLabel, color: moodColor)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        if let base = radar.marketCpBase {
                            Text("常态 \(String(format: "%.2f", base))")
                                .font(.caption2.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                        if let vol = radar.marketVolX {
                            Text("成交量 \(String(format: "%.1f×", vol))")
                                .font(.caption2.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                    }
                }

                if let dev = deviationPct {
                    OptionCPDeviationBar(deviationPct: dev, maxScalePct: 35.0)
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: IcePalette.cardShadow, radius: 12, x: 0, y: 4)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(IcePalette.cardBorder, lineWidth: 0.9)
            )
        }
        .iceCrystallinePress(scale: 0.985)
    }
}

/// Pure-white 3-column high-clarity Option Stock Card modeled directly after our Option Pro Report `.pick`.
struct OptionPosterStockCard: View {
    let item: OptionRadarItemDTO
    let onTap: () -> Void

    private var cpDeviation: (pct: Double, subtitle: String) {
        if let cp = item.cp, let base = item.cpBase, base > 0 {
            let pct = ((cp - base) / base) * 100.0
            return (pct, String(format: "CP %.2f · 常态 %.2f", cp, base))
        }
        if let callPct = item.callSharePct {
            let pct = (Double(callPct) - 50.0) * 1.4
            let cpStr = item.cp.map { String(format: "CP %.2f · ", $0) } ?? ""
            return (pct, "\(cpStr)Call \(callPct)%")
        }
        return (0, item.biasDetail)
    }

    private var activityLevel: Int {
        if item.activity.contains("强") { return 3 }
        if item.activity.contains("温和") || item.activity.contains("放大") { return 2 }
        return 1
    }

    private var leapTone: Color {
        guard let leap = item.leapLabel else { return IcePalette.inkTertiary }
        if leap.contains("+") { return IcePalette.sage }
        if leap.contains("-") { return IcePalette.coral }
        return IcePalette.inkSecondary
    }

    private var formattedLeap: String {
        guard let leap = item.leapLabel, !leap.isEmpty else { return "—" }
        let cleaned = leap.replacingOccurrences(of: "LEAP", with: "").trimmingCharacters(in: .whitespaces)
        if cleaned.hasPrefix("+") { return "↑ \(cleaned)" }
        if cleaned.hasPrefix("-") { return "↓ \(cleaned)" }
        return cleaned.isEmpty ? "—" : cleaned
    }

    private var isLongDatedHot: Bool {
        (item.hotSummary ?? "").contains("远期")
    }

    var body: some View {
        let dev = cpDeviation
        let leanColor = IcePalette.optionLeanColor(item.biasDetail.isEmpty ? item.leanLabel : item.biasDetail)

        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                // Header: Logo + Symbol + Segment Tag + Bias Pill + Activity Dots
                HStack(alignment: .center, spacing: 10) {
                    StockLogoView(
                        symbol: item.symbol,
                        size: 38,
                        accentTone: item.biasDetail.contains("Call") ? "bull" : (item.biasDetail.contains("Put") ? "bear" : "flat")
                    )

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(item.symbol)
                                .font(.headline.weight(.heavy))
                                .foregroundStyle(IcePalette.ink)
                            if !item.segment.isEmpty {
                                Text(item.segment)
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2.5)
                                    .background(IceHue.wisteria.solidPillGradient, in: Capsule(style: .continuous))
                                    .lineLimit(1)
                            }
                            if !item.activity.isEmpty {
                                Text(item.activity)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(activityLevel == 3 ? IcePalette.wisteria : IcePalette.inkSecondary)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(
                                        activityLevel == 3 ? IceHue.wisteria.pillFill : IcePalette.subSurface,
                                        in: Capsule(style: .continuous)
                                    )
                            }
                        }
                        if !item.name.isEmpty && item.name != item.symbol {
                            Text(item.name)
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkTertiary)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 4)

                    VStack(alignment: .trailing, spacing: 4) {
                        IcePillBadge(item.biasDetail.isEmpty ? item.leanLabel : item.biasDetail, color: leanColor)
                        OptionConfidenceDots(level: activityLevel)
                    }
                }

                // 3-Column Poster Telemetry Strip: 量·权利金 | CP 偏离常态条 | LEAP 远期
                HStack(alignment: .center, spacing: 10) {
                    // Col 1: Volume · Premium Multiples
                    VStack(alignment: .leading, spacing: 4) {
                        Text("量 · 权利金")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(IcePalette.inkTertiary)
                        HStack(spacing: 3) {
                            let vX = item.volumeX
                            let pX = item.premiumX
                            Text(vX.map { String(format: "%.1f×", $0) } ?? "—")
                                .font(IceTypography.metricNum(14))
                                .monospacedDigit()
                                .foregroundStyle((vX ?? 0) >= 1.5 ? IcePalette.wisteria : IcePalette.ink)
                            Text("·")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(IcePalette.inkTertiary)
                            Text(pX.map { String(format: "%.1f×", $0) } ?? "—")
                                .font(IceTypography.metricNum(14))
                                .monospacedDigit()
                                .foregroundStyle((pX ?? 0) >= 1.5 ? IcePalette.wisteria : IcePalette.ink)
                        }
                    }
                    .frame(width: 88, alignment: .leading)

                    // Col 2: Center-Zero CP Deviation Track
                    VStack(alignment: .leading, spacing: 3) {
                        Text(dev.subtitle)
                            .font(.system(size: 10, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineLimit(1)
                        OptionCPDeviationBar(deviationPct: dev.pct, maxScalePct: 55.0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    // Col 3: LEAP Trend
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("LEAP")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(IcePalette.inkTertiary)
                        Text(formattedLeap)
                            .font(IceTypography.microMono(12))
                            .foregroundStyle(leapTone)
                            .lineLimit(1)
                    }
                    .frame(minWidth: 56, alignment: .trailing)
                }

                // Bottom Hot Contract Strip (matching Option Report `.hot`)
                if let hot = item.hotSummary, !hot.isEmpty {
                    IceHairline()
                    HStack(spacing: 6) {
                        Text("最热合约")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(IcePalette.inkTertiary)
                        Text(hot.replacingOccurrences(of: " 远期", with: ""))
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(IcePalette.ink)
                            .lineLimit(1)
                        Spacer()
                        Text(isLongDatedHot ? "远期" : "短线")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(
                                isLongDatedHot
                                    ? (hot.contains("Call") ? IcePalette.sage : IcePalette.coral)
                                    : IcePalette.inkSecondary
                            )
                            .padding(.horizontal, 7.5)
                            .padding(.vertical, 2.5)
                            .background(
                                isLongDatedHot
                                    ? (hot.contains("Call") ? IceHue.jade.pillFill : IceHue.crimson.pillFill)
                                    : IcePalette.subSurface,
                                in: Capsule(style: .continuous)
                            )
                    }
                }
            }
            .padding(15)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: IcePalette.cardShadow, radius: 12, x: 0, y: 4)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(IcePalette.cardBorder, lineWidth: 0.9)
            )
            .contentShape(Rectangle())
        }
        .iceCrystallinePress(scale: 0.985)
    }
}
