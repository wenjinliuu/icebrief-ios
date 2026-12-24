import Charts
import SwiftUI

// MARK: - Data-Aware Polymarket Visualization Classifier

public enum PolymarketChartMode: Equatable, Sendable {
    /// Non-exclusive descending probability ladder (e.g. "Capex above $73B: 91%, $77B: 72%, $81B: 59%")
    case thresholdLadder
    /// Mutually exclusive multi-outcome distribution (sum ≈ 100%, e.g. Fed +25bp 84.5% / Hold 14.5%)
    case mutuallyExclusive
    /// Single leading probability / binary YES-NO event
    case binary

    public static func classify(outcomes: [PolymarketOutcomeDTO]) -> PolymarketChartMode {
        let valid = outcomes.compactMap(\.prob).filter { $0.isFinite && $0 >= 0 }
        guard valid.count >= 2 else { return .binary }
        let total = valid.reduce(0, +)
        if valid.count >= 3 && total > 105.0 {
            return .thresholdLadder
        }
        if total <= 108.0 {
            return .mutuallyExclusive
        }
        return valid.count >= 3 ? .thresholdLadder : .binary
    }
}

/// Shared unified model so both `ExploreView` (`PolymarketEventDTO`) and `TodayRadarView` (`MacroOddsPreviewDTO`)
/// render with the exact same V9 Optical Odds Instrument.
public struct PolymarketCardModel: Identifiable, Equatable {
    public let id: String
    public let tag: String
    public let title: String
    public let leadLabel: String
    public let leadProb: Double?
    public let chg24h: Double?
    public let vol24h: Double?
    public let summary: String
    public let outcomes: [PolymarketOutcomeDTO]
    public let url: URL?

    public init(event: PolymarketEventDTO) {
        self.id = event.id
        self.tag = event.tag
        self.title = event.displayTitle
        self.leadLabel = event.displayLeadLabel
        self.leadProb = event.leadProb
        self.chg24h = event.chg24h
        self.vol24h = event.vol24h > 0 ? event.vol24h : nil
        self.summary = event.displaySummary
        self.outcomes = (event.outcomes ?? []).filter { $0.prob != nil }
        self.url = event.url.flatMap(URL.init(string:))
    }

    public init(preview: MacroOddsPreviewDTO) {
        self.id = preview.id
        self.tag = preview.tag
        self.title = preview.displayTitle
        self.leadLabel = preview.displayLeadLabel
        self.leadProb = preview.leadProb
        self.chg24h = preview.chg24h
        self.vol24h = nil
        self.summary = preview.displaySummary
        self.outcomes = (preview.outcomes ?? []).filter { $0.prob != nil }
        self.url = preview.url.flatMap(URL.init(string:))
    }
}

// MARK: - Optical Half-Ring Consensus Arc Gauge

/// Precision half-ring probability dial with same-hue luminous gradient arc and specular tip orb.
public struct OpticalOddsArcGauge: View, Equatable {
    public let probability: Double // 0...100
    public let hue: IceHue
    public var size: CGFloat = 68

    public init(probability: Double, hue: IceHue = .indigo, size: CGFloat = 68) {
        self.probability = min(max(probability.isFinite ? probability : 0, 0), 100)
        self.hue = hue
        self.size = size
    }

    public var body: some View {
        let fraction = probability / 100.0
        ZStack(alignment: .bottom) {
            Canvas { ctx, sz in
                let strokeW: CGFloat = max(4.8, sz.width * 0.082)
                let radius = (min(sz.width, sz.height * 1.92) - strokeW - 6) / 2
                let center = CGPoint(x: sz.width / 2, y: sz.height - strokeW * 0.65 - 1)

                var bgPath = Path()
                bgPath.addArc(
                    center: center,
                    radius: radius,
                    startAngle: .degrees(180),
                    endAngle: .degrees(0),
                    clockwise: false
                )
                ctx.stroke(
                    bgPath,
                    with: .color(hue.mark.opacity(0.14)),
                    style: StrokeStyle(lineWidth: strokeW, lineCap: .round)
                )

                let endDeg = 180.0 + 180.0 * max(0.02, fraction)
                var fgPath = Path()
                fgPath.addArc(
                    center: center,
                    radius: radius,
                    startAngle: .degrees(180),
                    endAngle: .degrees(endDeg),
                    clockwise: false
                )
                ctx.stroke(
                    fgPath,
                    with: .linearGradient(
                        Gradient(colors: [hue.soft, hue.mark]),
                        startPoint: CGPoint(x: center.x - radius, y: center.y),
                        endPoint: CGPoint(x: center.x + radius, y: center.y)
                    ),
                    style: StrokeStyle(lineWidth: strokeW, lineCap: .round)
                )

                // Tip luminous pearl
                let rad = endDeg * .pi / 180.0
                let tip = CGPoint(x: center.x + radius * cos(rad), y: center.y + radius * sin(rad))
                let halo = CGRect(x: tip.x - 5.0, y: tip.y - 5.0, width: 10.0, height: 10.0)
                ctx.fill(Path(ellipseIn: halo), with: .color(hue.mark.opacity(0.22)))
                let dot = CGRect(x: tip.x - 3.2, y: tip.y - 3.2, width: 6.4, height: 6.4)
                ctx.fill(Path(ellipseIn: dot), with: .color(.white))
                ctx.stroke(Path(ellipseIn: dot), with: .color(hue.mark), lineWidth: 1.8)
            }
            .frame(width: size, height: size * 0.64)

            VStack(spacing: 0) {
                Text(probability >= 10 ? String(format: "%.0f%%", probability) : String(format: "%.1f%%", probability))
                    .font(.system(size: size * 0.205, weight: .bold))
                    .monospacedDigit()
                    .tracking(-0.5)
                    .foregroundStyle(hue.ink)
            }
            .offset(y: -1)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - V9 Luminous Polymarket Optical Bento Card

public struct PolymarketOpticalCard: View {
    public let model: PolymarketCardModel
    public var compact: Bool = false
    public let onTap: () -> Void

    public init(model: PolymarketCardModel, compact: Bool = false, onTap: @escaping () -> Void) {
        self.model = model
        self.compact = compact
        self.onTap = onTap
    }

    private var mode: PolymarketChartMode {
        PolymarketChartMode.classify(outcomes: model.outcomes)
    }

    private var cardHue: IceHue {
        let tag = model.tag
        if tag.contains("利率") || tag.contains("联储") || tag.contains("Fed") { return .indigo }
        if tag.contains("关税") || tag.contains("通胀") || tag.contains("地缘") { return .coral }
        if tag.contains("AI") || tag.contains("科技") || tag.contains("芯片") { return .wisteria }
        return .sky
    }

    private func outcomeHue(at index: Int) -> IceHue {
        switch index {
        case 0: return cardHue
        case 1: return cardHue == .indigo ? .sky : (cardHue == .coral ? .amber : .aqua)
        case 2: return .wisteria
        default: return .slate
        }
    }

    private func formatVolume(_ vol: Double?) -> String? {
        guard let vol, vol >= 1_000 else { return nil }
        if vol >= 1_000_000 { return String(format: "24h $%.1fM", vol / 1_000_000) }
        return String(format: "24h $%.0fK", vol / 1_000)
    }

    public var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 11) {
                // Header row: Tag + Title + Consensus Arc Gauge
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            IcePillBadge(model.tag.isEmpty ? "宏观赔率" : model.tag, color: cardHue.ink)
                            if let chg = model.chg24h, abs(chg) >= 0.1 {
                                Text("\(chg >= 0 ? "↗" : "↘") \(String(format: "%.1fpp", abs(chg)))")
                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(chg >= 0 ? IcePalette.sage : IcePalette.coral)
                                    .padding(.horizontal, 6.5)
                                    .padding(.vertical, 2.5)
                                    .background(Color.white.opacity(0.84), in: Capsule(style: .continuous))
                            }
                            if let volStr = formatVolume(model.vol24h) {
                                Text(volStr)
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(IcePalette.inkTertiary)
                                    .lineLimit(1)
                            }
                        }

                        Text(model.title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)

                        if !model.leadLabel.isEmpty {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(cardHue.iconGradient)
                                    .frame(width: 5.5, height: 5.5)
                                Text("共识领跑：\(model.leadLabel)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(cardHue.ink)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if let p = model.leadProb {
                        OpticalOddsArcGauge(probability: p, hue: cardHue, size: compact ? 64 : 72)
                    }
                }

                // Data-aware modern visual chart body
                switch mode {
                case .thresholdLadder:
                    thresholdLadderChart
                case .mutuallyExclusive:
                    mutuallyExclusiveSpectrum
                case .binary:
                    binaryOpposingBar
                }
            }
            .iceBentoTile(hue: cardHue, cornerRadius: 20, padding: 14)
            .contentShape(Rectangle())
        }
        .iceCrystallinePress(scale: 0.985)
    }

    // MARK: - 1. Threshold Survival Curve (e.g. TSMC Capex >$73B / >$77B / >$81B)

    private var thresholdLadderChart: some View {
        let items = Array(model.outcomes.prefix(5))
        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("阶梯阈值概率衰减曲线")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(IcePalette.inkSecondary)
                Spacer()
                Text("非互斥 · 独立达标率")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(IcePalette.inkTertiary)
            }

            Chart {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, out in
                    let p = min(max(out.prob ?? 0, 0), 100)
                    AreaMark(
                        x: .value("档位", idx),
                        yStart: .value("底", 0.0),
                        yEnd: .value("概率", p)
                    )
                    .foregroundStyle(cardHue.areaGradient(topOpacity: 0.30, bottomOpacity: 0.03))
                    .interpolationMethod(.monotone)

                    LineMark(
                        x: .value("档位", idx),
                        y: .value("概率", p)
                    )
                    .foregroundStyle(cardHue.toneGradient)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)

                    PointMark(
                        x: .value("档位", idx),
                        y: .value("概率", p)
                    )
                    .symbol {
                        ZStack {
                            Circle()
                                .fill(cardHue.mark.opacity(0.20))
                                .frame(width: 15, height: 15)
                            Circle()
                                .fill(Color.white)
                                .frame(width: 8.5, height: 8.5)
                                .overlay { Circle().stroke(cardHue.mark, lineWidth: 2.2) }
                        }
                    }
                    .annotation(position: .top, spacing: 4) {
                        Text(String(format: "%.0f%%", p))
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(idx == 0 ? cardHue.ink : IcePalette.ink)
                    }
                }
            }
            .chartYScale(domain: 0...112)
            .chartXScale(domain: -0.35...(Double(max(items.count - 1, 1)) + 0.35))
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: Array(0..<items.count)) { val in
                    AxisValueLabel {
                        if let i = val.as(Int.self), items.indices.contains(i) {
                            Text(items[i].displayLabel)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .frame(height: compact ? 86 : 102)

            // Per-step 24h delta pills when available
            let withDelta = items.filter { ($0.chg24h ?? 0) != 0 }
            if !withDelta.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(withDelta) { out in
                            let d = out.chg24h ?? 0
                            HStack(spacing: 4) {
                                Text(out.displayLabel)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                Text(String(format: "%+.1fpp", d))
                                    .foregroundStyle(d >= 0 ? IcePalette.sage : IcePalette.coral)
                            }
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Color.white.opacity(0.88), in: Capsule(style: .continuous))
                            .overlay(Capsule().strokeBorder(IcePalette.hairline, lineWidth: 0.6))
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(11)
        .background(IcePalette.subSurface.opacity(0.76), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(IcePalette.hairline, lineWidth: 0.7)
        )
    }

    // MARK: - 2. Mutually Exclusive 100% Optical Consensus Ribbon

    private var mutuallyExclusiveSpectrum: some View {
        let topOutcomes = Array(model.outcomes.prefix(3))
        let sumTop = topOutcomes.reduce(0.0) { $0 + max(0, $1.prob ?? 0) }
        let residual = max(0.0, 100.0 - sumTop)
        let denom = max(100.0, sumTop)

        return VStack(alignment: .leading, spacing: 9) {
            // Full-width segmented luminous spectrum ribbon
            GeometryReader { geo in
                let totalW = max(1, geo.size.width)
                let gap: CGFloat = 3
                let segCount = topOutcomes.count + (residual >= 2.0 ? 1 : 0)
                let usableW = max(1, totalW - gap * CGFloat(max(0, segCount - 1)))

                HStack(spacing: gap) {
                    ForEach(Array(topOutcomes.enumerated()), id: \.element.id) { idx, out in
                        let frac = max(0.04, (out.prob ?? 0) / denom)
                        let h = outcomeHue(at: idx)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(h.toneGradient)
                            .frame(width: max(8, usableW * frac))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.55), lineWidth: 0.7)
                            )
                    }
                    if residual >= 2.0 {
                        let frac = residual / denom
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(IceHue.slate.soft.opacity(0.55))
                            .frame(width: max(6, usableW * frac))
                    }
                }
            }
            .frame(height: 12)

            // Crisp ranked outcome chips with exact probability + 24h delta
            VStack(spacing: 5.5) {
                ForEach(Array(topOutcomes.enumerated()), id: \.element.id) { idx, out in
                    let h = outcomeHue(at: idx)
                    HStack(spacing: 7) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(h.iconGradient)
                            .frame(width: 9, height: 9)
                        Text(out.displayLabel)
                            .font(.caption.weight(idx == 0 ? .bold : .medium))
                            .foregroundStyle(idx == 0 ? IcePalette.ink : IcePalette.inkSecondary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if let chg = out.chg24h, abs(chg) >= 0.1 {
                            Text(String(format: "%+.1fpp", chg))
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(chg >= 0 ? IcePalette.sage : IcePalette.coral)
                        }
                        Text(String(format: "%.1f%%", out.prob ?? 0))
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(idx == 0 ? h.ink : IcePalette.inkSecondary)
                            .frame(minWidth: 42, alignment: .trailing)
                    }
                }
                if residual >= 2.0 {
                    HStack(spacing: 7) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(IceHue.slate.soft)
                            .frame(width: 9, height: 9)
                        Text("其他选项")
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkTertiary)
                        Spacer()
                        Text(String(format: "%.1f%%", residual))
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(IcePalette.inkTertiary)
                            .frame(minWidth: 42, alignment: .trailing)
                    }
                }
            }
        }
        .padding(11)
        .background(IcePalette.subSurface.opacity(0.76), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(IcePalette.hairline, lineWidth: 0.7)
        )
    }

    // MARK: - 3. Binary YES vs NO Opposing Probability Force Bar

    private var binaryOpposingBar: some View {
        let yesPct = min(max(model.leadProb ?? 50, 0), 100)
        let noPct = max(0, 100 - yesPct)

        return VStack(spacing: 7) {
            GeometryReader { geo in
                let w = max(1, geo.size.width - 3)
                HStack(spacing: 3) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(cardHue.toneGradient)
                        .frame(width: max(8, w * (yesPct / 100.0)))
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(IceHue.slate.soft.opacity(0.60))
                        .frame(width: max(8, w * (noPct / 100.0)))
                }
            }
            .frame(height: 11)

            HStack {
                Text("\(model.leadLabel.isEmpty ? "领跑" : model.leadLabel) \(String(format: "%.1f%%", yesPct))")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(cardHue.ink)
                    .lineLimit(1)
                Spacer()
                Text("对立侧 \(String(format: "%.1f%%", noPct))")
                    .font(.caption.weight(.medium).monospacedDigit())
                    .foregroundStyle(IcePalette.inkTertiary)
            }
        }
        .padding(11)
        .background(IcePalette.subSurface.opacity(0.76), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(IcePalette.hairline, lineWidth: 0.7)
        )
    }
}
