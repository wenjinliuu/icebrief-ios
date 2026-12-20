import Charts
import SwiftUI

/// The open arc maps a degree to the same angle in every band, even at the extremes.
enum IceDialScale {
    static let boundaries: [Double] = [-50, -30, -15, -5, 5, 15, 30, 50]

    static func degrees(_ temperature: Double) -> Double {
        150 + 240 * IceIndexCalculator.normalizedProgress(for: temperature.isFinite ? temperature : 0)
    }
}

private struct IceTemperatureDial: View {
    let temperature: Double

    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height * 0.51)
            let radius = side * 0.445
            let width = side * 0.041
            let colors = [IcePalette.deepFrost, IcePalette.coldMark, IcePalette.blueLight,
                          IcePalette.mintLight, IcePalette.sun, IcePalette.warming, IcePalette.lossMark]
            func point(_ value: Double, at distance: CGFloat) -> CGPoint {
                let angle = IceDialScale.degrees(value) * .pi / 180
                return CGPoint(x: center.x + distance * cos(angle), y: center.y + distance * sin(angle))
            }
            for (index, color) in colors.enumerated() {
                let lower = IceDialScale.boundaries[index]
                let upper = IceDialScale.boundaries[index + 1]
                var path = Path()
                path.addArc(center: center, radius: radius,
                            startAngle: .degrees(IceDialScale.degrees(lower) + 1.2),
                            endAngle: .degrees(IceDialScale.degrees(upper) - 1.2), clockwise: false)
                context.stroke(path, with: .color(color), lineWidth: width)
            }
            for tick in stride(from: -50, through: 50, by: 5) {
                var mark = Path()
                mark.move(to: point(Double(tick), at: radius - width))
                mark.addLine(to: point(Double(tick), at: radius - width * (tick.isMultiple(of: 10) ? 1.8 : 1.38)))
                context.stroke(mark, with: .color(tick == 0 ? IcePalette.ink : IcePalette.inkTertiary.opacity(0.55)), lineWidth: 1)
            }
            let pin = point(temperature, at: radius)
            let dot = Path(ellipseIn: CGRect(x: pin.x - width, y: pin.y - width, width: width * 2, height: width * 2))
            context.fill(dot, with: .color(IcePalette.ink))
            context.stroke(dot, with: .color(.white), lineWidth: 2.5)
            for value in [-50.0, 50.0] {
                let end = point(value, at: radius)
                let label = Text(verbatim: value < 0 ? "−50°" : "+50°")
                    .font(.system(size: min(11, side * 0.067), weight: .semibold, design: .rounded))
                    .foregroundStyle(IcePalette.inkSecondary)
                context.draw(label, at: CGPoint(x: end.x, y: end.y + side * 0.112))
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct MarketIceHero: View {
    let snapshot: IceIndexSnapshot
    let animated: Bool
    var showTitle: Bool = true
    @Environment(\.dynamicTypeSize) private var type

    private var tint: Color {
        switch snapshot.band {
        case .icePoint: IcePalette.aqua
        case .deepFreeze, .hardFrost, .lightChill: IcePalette.sky
        case .earlyThaw, .warming, .boiling: IcePalette.amber
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 7) {
                if showTitle {
                    Text("market.temperature")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(IcePalette.ink)
                }
                Text(IceFormat.temperature(snapshot.compositeTemperature, decimals: 1))
                    .font(.system(size: 58, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                    .tracking(-1.6)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.63)
                    .contentTransition(.numericText(value: snapshot.compositeTemperature))
                Text(snapshot.band.rawValue)
                    .font(.headline.bold())
                    .foregroundStyle(IcePalette.ink)
                Text("90日分位 · P\(snapshot.percentile90d)")
                    .font(.caption.weight(.medium).monospacedDigit())
                    .foregroundStyle(IcePalette.inkSecondary)
                    .padding(.top, 5)
                Capsule()
                    .fill(IcePalette.hairline)
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in
                            Capsule().fill(IcePalette.brandGradient)
                                .frame(width: proxy.size.width * CGFloat(snapshot.percentile90d) / 100)
                        }
                    }
                    .frame(maxWidth: 128, maxHeight: 5)
                    .frame(height: 5)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(IcePalette.ink)
            .frame(maxWidth: .infinity, alignment: .leading)

            GeometryReader { geo in
                let side = min(geo.size.width, geo.size.height)
                LivingIceCoreView(band: snapshot.band, size: side * 0.84, animated: animated)
                    .frame(width: side, height: side)
                    .overlay { IceTemperatureDial(temperature: snapshot.compositeTemperature) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: type.isAccessibilitySize ? 120 : 200)
            .frame(height: 182)
        }
        .frame(minHeight: 182)
    }
}

/// 首页与冰度全景共用的多周期冰度走势 + 四维遥测交互展开组件
struct MarketTrend: View {
    let history: [IceHistoryPointDTO]
    let metrics: CryoMetricsDTO?
    let bed: MacroIceBedDTO?
    var cracks: [IceCrackDTO] = []
    var facets: [IceFacetReading] = []
    var animated: Bool = true

    @State private var selectedRange: IceTrendRange = .thirtyDays
    @State private var selection: Int?
    @State private var expandedMetric: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type

    private var visibleHistory: [IceHistoryPointDTO] {
        IceTrendRange.slice(history, range: selectedRange)
    }

    private var activePoint: IceHistoryPointDTO? {
        guard !visibleHistory.isEmpty else { return nil }
        if let sel = selection, visibleHistory.indices.contains(sel) {
            return visibleHistory[sel]
        }
        return visibleHistory.last
    }

    private var isScrubbingHistorical: Bool {
        guard let sel = selection, visibleHistory.indices.contains(sel) else { return false }
        return sel != visibleHistory.count - 1
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !visibleHistory.isEmpty {
                let activeIdx = (selection.flatMap { visibleHistory.indices.contains($0) ? $0 : nil }) ?? (visibleHistory.count - 1)
                let point = visibleHistory[activeIdx]

                // 标题 + 周期切换（7日 / 30日 / 90日 / 1年）
                HStack(alignment: .center, spacing: 8) {
                    Text("market.trend")
                        .font(.subheadline.bold())
                        .foregroundStyle(IcePalette.ink)

                    Spacer(minLength: 4)

                    HStack(spacing: 2) {
                        ForEach(IceTrendRange.allCases) { r in
                            let sel = selectedRange == r
                            Button {
                                guard selectedRange != r else { return }
                                selectedRange = r
                                selection = nil
                            } label: {
                                Text(LocalizedStringKey(r.rawValue))
                                    .font(.system(size: 12, weight: sel ? .bold : .medium))
                                    .foregroundStyle(sel ? Color.white : IcePalette.inkSecondary)
                                    .padding(.horizontal, 8)
                                    .frame(minWidth: 24, minHeight: 32)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(sel ? IcePalette.sky : Color.clear)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(sel ? .isSelected : [])
                            .accessibilityIdentifier("ice_trend_range_\(r.rawValue)")
                        }
                    }
                    .padding(2)
                    .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .animation(reduceMotion ? nil : IceSpring.crisp, value: selectedRange)
                    .sensoryFeedback(.selection, trigger: selectedRange)
                }

                // 当前读数条 + 宏观锚点胶囊
                HStack(spacing: 6) {
                    Text(point.day)
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.inkSecondary)
                    Text(IceFormat.temperature(point.composite, decimals: 1))
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.thermalColor(for: point.composite))
                    Text("· \(point.band)")
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    if let anchor = point.anchorLabel, !anchor.isEmpty {
                        IcePillBadge(anchor, color: IcePalette.amber)
                    } else if isScrubbingHistorical {
                        Text("历史回看")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(IcePalette.sky)
                    }
                }

                // 精修带 0° 冰点线与右侧刻度的走势图
                mainTrendChart(at: activeIdx)
                    .transaction { $0.animation = nil }
            }

            IceHairline()

            // 四维紧凑读数条（点击任一项平滑展开详情曲线与背离明细）
            if metrics != nil || bed != nil {
                let displayedRate = isScrubbingHistorical ? activePoint?.meltRate1d : metrics?.meltRate1d
                let displayedDepth = isScrubbingHistorical ? activePoint?.iceDepth : metrics?.iceDepth
                let displayedCrack = isScrubbingHistorical ? activePoint?.crackIndex : metrics?.crackIndex
                let displayedBed = isScrubbingHistorical ? activePoint?.macroBedTemp : bed?.temperature

                LazyVGrid(
                    columns: Array(
                        repeating: GridItem(.flexible(), spacing: 6),
                        count: type.isAccessibilitySize ? 2 : 4
                    ),
                    spacing: 6
                ) {
                    statCell(
                        0,
                        label: "market.change",
                        value: displayedRate.map { IceFormat.deltaTemperature($0) },
                        status: isScrubbingHistorical ? rateLabel(for: displayedRate) : metrics?.meltTrendLabel,
                        tint: rateColor(for: displayedRate),
                        id: "ice_stat_change"
                    )
                    statCell(
                        1,
                        label: "market.depth",
                        value: displayedDepth.map { String($0) },
                        status: isScrubbingHistorical ? depthLabel(for: displayedDepth) : metrics?.iceDepthLabel,
                        tint: depthColor(for: displayedDepth),
                        id: "ice_stat_depth"
                    )
                    statCell(
                        2,
                        label: "market.cracks",
                        value: displayedCrack.map { String(format: "%.1f°", $0) },
                        status: isScrubbingHistorical ? crackLabel(for: displayedCrack) : metrics?.crackLevel,
                        tint: crackColor(for: displayedCrack),
                        id: "ice_stat_cracks"
                    )
                    statCell(
                        3,
                        label: "market.bed",
                        value: displayedBed.map { IceFormat.temperature($0, decimals: 1) },
                        status: isScrubbingHistorical ? bedLabel(for: displayedBed) : bed?.statusLabel,
                        tint: displayedBed.map { IcePalette.thermalColor(for: $0) } ?? IcePalette.ink,
                        id: "ice_stat_bed"
                    )
                }

                .sensoryFeedback(.selection, trigger: expandedMetric)

                if let expandedMetric {
                    expandedMetricDrawer(for: expandedMetric)
                        .id(expandedMetric)
                        .transition(.opacity)
                }
            } else {
                Text("ice.metrics.unavailable")
                    .font(.footnote)
                    .foregroundStyle(IcePalette.inkSecondary)
            }
        }
        .foregroundStyle(IcePalette.ink)
    }

    // MARK: - Main Zero-Anchored Ice Trend Chart

    private func mainTrendChart(at activeIdx: Int) -> some View {
        let values = visibleHistory.map(\.composite)
        let spec = IceTrendRange.yAxisSpec(for: values)
        let domain = spec.domain
        let dataMin = values.min() ?? 0.0
        let dataMax = values.max() ?? 0.0
        let xTicks = evenlySpacedIndices(count: visibleHistory.count, desired: 4)
        let activeColor = IcePalette.thermalColor(for: visibleHistory[activeIdx].composite)

        // Swift Charts applies LinearGradient across the mark's OWN plotted Y bounds, not chartYScale.
        // Anchor color splits strictly against actual plotted min/max so sub-zero curves never bleed orange.
        let areaGradient: LinearGradient = {
            if dataMax <= 0.0 {
                return LinearGradient(
                    colors: [IcePalette.mintLight.opacity(0.08), IcePalette.blueLight.opacity(0.38)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            if dataMin >= 0.0 {
                return LinearGradient(
                    colors: [IcePalette.warming.opacity(0.36), IcePalette.sun.opacity(0.09)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            let z = min(max(dataMax / max(dataMax - dataMin, 0.01), 0.01), 0.99)
            return LinearGradient(
                stops: [
                    .init(color: IcePalette.warming.opacity(0.36), location: 0.0),
                    .init(color: IcePalette.sun.opacity(0.09), location: z),
                    .init(color: IcePalette.mintLight.opacity(0.08), location: z),
                    .init(color: IcePalette.blueLight.opacity(0.38), location: 1.0),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }()

        let lineGradient: LinearGradient = {
            if dataMax <= 0.0 {
                return LinearGradient(
                    colors: [IcePalette.turquoise, IcePalette.coldMark, IcePalette.deepFrost],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            if dataMin >= 0.0 {
                return LinearGradient(
                    colors: [IcePalette.coral, IcePalette.warming],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            let z = min(max(dataMax / max(dataMax - dataMin, 0.01), 0.01), 0.99)
            return LinearGradient(
                stops: [
                    .init(color: IcePalette.coral, location: 0.0),
                    .init(color: IcePalette.warming, location: max(0.0, z - 0.008)),
                    .init(color: IcePalette.turquoise, location: min(1.0, z + 0.008)),
                    .init(color: IcePalette.coldMark, location: 1.0),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }()

        return Chart {
            // 0° 冰点硬中轴线（明确标注 0° 冰点，绝不杂乱）
            RuleMark(y: .value("冰点", 0.0))
                .lineStyle(StrokeStyle(lineWidth: 1.15, dash: [4, 3]))
                .foregroundStyle(IcePalette.inkTertiary.opacity(0.85))
                .annotation(position: .top, alignment: .leading, spacing: 2) {
                    Text("0° 冰点")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(IcePalette.inkSecondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Color.white.opacity(0.92), in: Capsule(style: .continuous))
                }

            ForEach(Array(visibleHistory.enumerated()), id: \.element.id) { i, point in
                AreaMark(
                    x: .value("日", i),
                    yStart: .value("零轴", 0.0),
                    yEnd: .value("冰度", point.composite)
                )
                .foregroundStyle(areaGradient)
                .interpolationMethod(.monotone)

                LineMark(
                    x: .value("日", i),
                    y: .value("冰度", point.composite)
                )
                .foregroundStyle(lineGradient)
                .lineStyle(StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.monotone)

                // 宏观锚点微圆点标记
                if let anchor = point.anchorLabel, !anchor.isEmpty {
                    PointMark(x: .value("日", i), y: .value("冰度", point.composite))
                        .foregroundStyle(IcePalette.indigo)
                        .symbolSize(26)
                }
            }

            if selection != nil {
                RuleMark(x: .value("选中", activeIdx))
                    .foregroundStyle(IcePalette.ink.opacity(0.38))
                    .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
            }

            PointMark(x: .value("日", activeIdx), y: .value("冰度", visibleHistory[activeIdx].composite))
                .foregroundStyle(activeColor)
                .symbol {
                    Circle().fill(activeColor).frame(width: 10, height: 10)
                        .overlay { Circle().stroke(Color.white, lineWidth: 2) }
                        .background { Circle().fill(activeColor.opacity(0.17)).frame(width: 18, height: 18) }
                }
        }
        .chartYScale(domain: domain)
        .chartYAxis {
            AxisMarks(position: .trailing, values: spec.ticks) { val in
                let d = val.as(Double.self) ?? 0
                if abs(d) > 0.01 {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
                        .foregroundStyle(IcePalette.hairline)
                }
                AxisValueLabel {
                    Text(IceFormat.temperature(d, decimals: 0))
                        .font(.system(size: 10, weight: abs(d) < 0.01 ? .bold : .regular))
                        .monospacedDigit()
                        .foregroundStyle(abs(d) < 0.01 ? IcePalette.ink : IcePalette.inkTertiary)
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: xTicks) { mark in
                AxisValueLabel {
                    if let i = mark.as(Int.self), visibleHistory.indices.contains(i) {
                        Text(String(visibleHistory[i].day.suffix(5)))
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }
        }
        .chartXSelection(value: $selection)
        .frame(height: 144)
        .sensoryFeedback(.selection, trigger: selection)
    }

    // MARK: - 4 Compact Interactive Telemetry Cells

    private func statCell(
        _ index: Int,
        label: LocalizedStringKey,
        value: String?,
        status: String?,
        tint: Color,
        id: String
    ) -> some View {
        let isExpanded = expandedMetric == index
        return Button {
            withAnimation(reduceMotion ? nil : IceSpring.crisp) {
                expandedMetric = isExpanded ? nil : index
            }
        } label: {
            VStack(spacing: 3.5) {
                HStack(spacing: 2.5) {
                    Text(label)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isExpanded ? IcePalette.ink : IcePalette.inkSecondary)
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(isExpanded ? IcePalette.sky : IcePalette.inkTertiary.opacity(0.8))
                }
                Text(value ?? "—")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                Text(status ?? "—")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(IcePalette.inkSecondary)
            }
            .lineLimit(type.isAccessibilitySize ? 2 : 1)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .padding(.horizontal, 4)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isExpanded ? IcePalette.glacier : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isExpanded ? IcePalette.blueLight.opacity(0.22) : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(value == nil)
        .accessibilityAddTraits(isExpanded ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    // MARK: - Inline Space-Saving Expandable Metric Drawer (Curve + Visual + Divergence Detail)

    @ViewBuilder
    private func expandedMetricDrawer(for index: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            switch index {
            case 0:
                rateDrawerContent
            case 1:
                depthDrawerContent
            case 2:
                cracksDrawerContent
            default:
                macroBedDrawerContent
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(IcePalette.iceMist, in: .rect(cornerRadius: 14))
        .accessibilityIdentifier("ice_metric_drawer_\(index)")
    }

    private var rateDrawerContent: some View {
        let rateVal = metrics?.meltRate1d ?? 0
        let points: [(Int, String, Double)] = visibleHistory.enumerated().compactMap { i, p in
            guard let v = p.meltRate1d else { return nil }
            return (i, p.day, v)
        }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                IceIndicatorView(indicator: .rate(rateVal), animated: animated)
                    .frame(width: 96)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("温变速率")
                            .font(.footnote.weight(.bold))
                        if let m = metrics {
                            IcePillBadge(m.meltTrendLabel, color: rateColor(for: m.meltRate1d))
                        }
                    }
                    HStack(spacing: 12) {
                        Text("单日 \(metrics.map { IceFormat.deltaTemperature($0.meltRate1d) } ?? "—")")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(rateColor(for: metrics?.meltRate1d))
                        Text("5日 \(metrics.map { IceFormat.deltaTemperature($0.meltRate5d) } ?? "—")")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                    Text("单日变化 ≥ ±8° 为快速切换，±2.5° 内为平稳区间。")
                        .font(.caption2)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(2)
                }
            }

            if points.count >= 2 {
                let absMax = max(points.map { abs($0.2) }.max() ?? 10, 8.0) * 1.15
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(selectedRange.rawValue)单日温变 Δ° 分布")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(IcePalette.inkTertiary)
                    Chart {
                        RuleMark(y: .value("零", 0.0))
                            .foregroundStyle(IcePalette.inkTertiary.opacity(0.6))
                            .lineStyle(StrokeStyle(lineWidth: 0.8))
                        ForEach(points, id: \.0) { idx, _, val in
                            BarMark(
                                x: .value("日", idx),
                                yStart: .value("零", 0.0),
                                yEnd: .value("温变", val),
                                width: .ratio(0.65)
                            )
                            .foregroundStyle(val >= 0 ? IcePalette.warming.opacity(0.82) : IcePalette.sky.opacity(0.82))
                            .cornerRadius(1.5)
                        }
                    }
                    .chartYScale(domain: (-absMax)...absMax)
                    .chartXAxis(.hidden)
                    .chartYAxis {
                        AxisMarks(position: .trailing, values: [-8, 0, 8]) { v in
                            AxisValueLabel {
                                if let d = v.as(Double.self) {
                                    Text(IceFormat.deltaTemperature(d, decimals: 0))
                                        .font(.system(size: 9.5))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.inkTertiary)
                                }
                            }
                        }
                    }
                    .frame(height: 68)
                }
            }
        }
    }

    private var depthDrawerContent: some View {
        let depthVal = metrics?.iceDepth ?? 50
        let points: [(Int, String, Int)] = visibleHistory.enumerated().compactMap { i, p in
            guard let v = p.iceDepth else { return nil }
            return (i, p.day, v)
        }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                IceIndicatorView(indicator: .depth(depthVal), animated: animated)
                    .frame(width: 96)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("冰层厚度（0–100）")
                            .font(.footnote.weight(.bold))
                        if let m = metrics {
                            IcePillBadge(m.iceDepthLabel, color: depthColor(for: m.iceDepth))
                        }
                    }
                    Text("衡量市场结构抗冲击稳固度：综合 VIX 与期限倒挂、跨维离散、高热/窄幅热融与宏观冰床约束。")
                        .font(.caption2)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(2)
                }
            }

            if points.count >= 2 {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(selectedRange.rawValue)冰层厚度走势（≥70 厚冰 · <45 薄冰）")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(IcePalette.inkTertiary)
                    Chart {
                        RuleMark(y: .value("厚冰", 70))
                            .foregroundStyle(IcePalette.sage.opacity(0.45))
                            .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                        RuleMark(y: .value("薄冰", 45))
                            .foregroundStyle(IcePalette.coral.opacity(0.45))
                            .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                        ForEach(points, id: \.0) { idx, _, val in
                            AreaMark(x: .value("日", idx), yStart: .value("底", 10), yEnd: .value("厚", val))
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [IcePalette.deepFrost.opacity(0.20), IcePalette.deepFrost.opacity(0.01)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .interpolationMethod(.monotone)
                            LineMark(x: .value("日", idx), y: .value("厚", val))
                                .foregroundStyle(IcePalette.deepFrost)
                                .lineStyle(StrokeStyle(lineWidth: 2.0))
                                .interpolationMethod(.monotone)
                        }
                    }
                    .chartYScale(domain: 10...100)
                    .chartXAxis(.hidden)
                    .chartYAxis {
                        AxisMarks(position: .trailing, values: [45, 70, 95]) { v in
                            AxisValueLabel {
                                if let d = v.as(Double.self) {
                                    Text("\(Int(d))")
                                        .font(.system(size: 9.5))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.inkTertiary)
                                }
                            }
                        }
                    }
                    .frame(height: 74)
                }
            }
        }
    }

    private var cracksDrawerContent: some View {
        let crackVal = metrics?.crackIndex ?? 0
        let points: [(Int, String, Double)] = visibleHistory.enumerated().compactMap { i, p in
            guard let v = p.crackIndex else { return nil }
            return (i, p.day, v)
        }
        let sortedFacets = facets.sorted { $0.temperature > $1.temperature }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                IceIndicatorView(indicator: .crack(crackVal), animated: animated)
                    .frame(width: 96)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("大盘冰裂与背离")
                            .font(.footnote.weight(.bold))
                        if let m = metrics {
                            IcePillBadge(m.crackLevel, color: crackColor(for: m.crackIndex))
                        }
                    }
                    if let hot = sortedFacets.first, let cold = sortedFacets.last, sortedFacets.count >= 2 {
                        Text("六维极差：\(hot.kind.rawValue) \(IceFormat.temperature(hot.temperature, decimals: 1)) vs \(cold.kind.rawValue) \(IceFormat.temperature(cold.temperature, decimals: 1))")
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.ink)
                    }
                    Text("跨市场温差 ≥18° 触发显著背离，≥28° 为强裂背离。")
                        .font(.caption2)
                        .foregroundStyle(IcePalette.inkSecondary)
                }
            }

            if points.count >= 2 {
                let topY = max(40.0, (points.map(\.2).max() ?? 30) + 6)
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(selectedRange.rawValue)大盘冰裂指数走势（18° 警戒线）")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(IcePalette.inkTertiary)
                    Chart {
                        RuleMark(y: .value("警戒", 18.0))
                            .foregroundStyle(IcePalette.coral.opacity(0.55))
                            .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [4, 3]))
                        ForEach(points, id: \.0) { idx, _, val in
                            AreaMark(x: .value("日", idx), yStart: .value("底", 0), yEnd: .value("裂", val))
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [IcePalette.coral.opacity(0.22), IcePalette.coral.opacity(0.01)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .interpolationMethod(.monotone)
                            LineMark(x: .value("日", idx), y: .value("裂", val))
                                .foregroundStyle(IcePalette.coral)
                                .lineStyle(StrokeStyle(lineWidth: 2.0))
                                .interpolationMethod(.monotone)
                        }
                    }
                    .chartYScale(domain: 0...topY)
                    .chartXAxis(.hidden)
                    .chartYAxis {
                        AxisMarks(position: .trailing, values: [0, 18, 36]) { v in
                            AxisValueLabel {
                                if let d = v.as(Double.self) {
                                    Text("\(Int(d))°")
                                        .font(.system(size: 9.5))
                                        .monospacedDigit()
                                        .foregroundStyle(abs(d - 18) < 0.5 ? IcePalette.coral : IcePalette.inkTertiary)
                                }
                            }
                        }
                    }
                    .frame(height: 74)
                }
            }

            // 具名背离明细卡片（紧凑直出，一眼看清每一处结构分裂）
            if !cracks.isEmpty {
                IceHairline()
                VStack(alignment: .leading, spacing: 8) {
                    Text("当前活跃背离（\(cracks.count) 组）")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                    ForEach(cracks.prefix(4)) { crack in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text(crack.title)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                IcePillBadge(String(format: "温差 %.1f°", crack.deltaTemperature), color: IcePalette.coral)
                            }
                            HStack(spacing: 5) {
                                Text("暖端：\(crack.hotLabel)")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(IcePalette.amber)
                                Text("vs")
                                    .font(.system(size: 10))
                                    .foregroundStyle(IcePalette.inkTertiary)
                                Text("冷端：\(crack.coldLabel)")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(IcePalette.deepFrost)
                            }
                            Text(crack.description)
                                .font(.caption2)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineSpacing(2)
                        }
                        .padding(9)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                }
            }
        }
    }

    private var macroBedDrawerContent: some View {
        let points: [(Int, String, Double)] = visibleHistory.enumerated().compactMap { i, p in
            guard let v = p.macroBedTemp else { return nil }
            return (i, p.day, v)
        }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("宏观冰床（独立地基）")
                    .font(.footnote.weight(.bold))
                Spacer()
                if let bed {
                    IcePillBadge(bed.statusLabel, color: IcePalette.thermalColor(for: bed.temperature))
                }
            }

            if let bed {
                HStack(spacing: 8) {
                    macroBedMiniTile("联储 NFCI", bed.nfci.map { String(format: "%.2f", $0) } ?? "—")
                    macroBedMiniTile(
                        "4W 净流动性",
                        bed.netLiquidity4wB.map { String(format: "%+.0fB", $0) } ?? "—"
                    )
                    macroBedMiniTile("10Y 实际利率", bed.dfii10.map { String(format: "%.2f%%", $0) } ?? "—")
                }

                if let note = bed.regimeNote, !note.isEmpty {
                    Text(note)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(IcePalette.ink)
                        .lineSpacing(2)
                } else {
                    Text(bed.summary)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(2)
                }
            }

            if points.count >= 2 {
                let spec = IceTrendRange.yAxisSpec(for: points.map(\.2))
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(selectedRange.rawValue)宏观冰床水位走势")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(IcePalette.inkTertiary)
                    Chart {
                        RuleMark(y: .value("零", 0.0))
                            .foregroundStyle(IcePalette.inkTertiary.opacity(0.65))
                            .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
                        ForEach(points, id: \.0) { idx, _, val in
                            LineMark(x: .value("日", idx), y: .value("冰床", val))
                                .foregroundStyle(IcePalette.indigo)
                                .lineStyle(StrokeStyle(lineWidth: 2.0))
                                .interpolationMethod(.monotone)
                        }
                    }
                    .chartYScale(domain: spec.domain)
                    .chartXAxis(.hidden)
                    .chartYAxis {
                        AxisMarks(position: .trailing, values: spec.ticks) { v in
                            AxisValueLabel {
                                if let d = v.as(Double.self) {
                                    Text(IceFormat.temperature(d, decimals: 0))
                                        .font(.system(size: 9.5))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.inkTertiary)
                                }
                            }
                        }
                    }
                    .frame(height: 68)
                }
            }
        }
    }

    private func macroBedMiniTile(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(IcePalette.inkTertiary)
            Text(value)
                .font(.footnote.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(IcePalette.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    // MARK: - Helpers

    private func rateColor(for rate: Double?) -> Color {
        guard let rate, abs(rate) >= 0.05 else { return IcePalette.ink }
        return rate > 0 ? IcePalette.amber : IcePalette.deepFrost
    }

    private func depthColor(for depth: Int?) -> Color {
        guard let depth else { return IcePalette.ink }
        if depth >= 70 { return IcePalette.sage }
        if depth < 45 { return IcePalette.coral }
        return IcePalette.ink
    }

    private func crackColor(for crack: Double?) -> Color {
        guard let crack else { return IcePalette.ink }
        if crack >= 28 { return IcePalette.coral }
        if crack >= 18 { return IcePalette.amber }
        return IcePalette.ink
    }

    private func rateLabel(for v: Double?) -> String {
        guard let v else { return "—" }
        if v >= 8 { return "快速升温" }
        if v >= 2.5 { return "温和回暖" }
        if v <= -8 { return "快速降温" }
        if v <= -2.5 { return "温和降温" }
        return "冰温平稳"
    }

    private func depthLabel(for v: Int?) -> String {
        guard let v else { return "—" }
        return v >= 70 ? "厚冰稳态" : v >= 45 ? "中层承重" : "薄冰易碎"
    }

    private func crackLabel(for v: Double?) -> String {
        guard let v else { return "—" }
        if v >= 28 { return "强裂背离" }
        if v >= 18 { return "显著背离" }
        if v >= 10 { return "温和分化" }
        return "冰面完整"
    }

    private func bedLabel(for v: Double?) -> String {
        guard let v else { return "—" }
        if v >= 12 { return "宽松托底" }
        if v >= -8 { return "中性稳态" }
        if v >= -22 { return "温和收紧" }
        return "显著紧缩"
    }

    private func evenlySpacedIndices(count: Int, desired: Int) -> [Int] {
        guard count > 1 else { return count == 1 ? [0] : [] }
        let slots = max(2, min(desired, count))
        var out: [Int] = []
        for s in 0..<slots {
            let idx = Int((Double(s) * Double(count - 1) / Double(slots - 1)).rounded())
            if out.last != idx { out.append(idx) }
        }
        return out
    }
}
