import Charts
import SwiftUI

/// Linear -50° to +50° calibration helpers shared by the thermal rail and tests.
enum IceThermalScale {
    static let boundaries: [Double] = [-50, -30, -15, -5, 5, 15, 30, 50]

    static func progress(_ temperature: Double) -> Double {
        IceIndexCalculator.normalizedProgress(for: temperature.isFinite ? temperature : 0)
    }
}

/// V9 Luminous Optical Crystal Hero Stage:
/// - Left side carries poster-grade same-hue mist glow, fading smoothly to pure #FFFFFF under the 3D crystal cube
/// - Supports live historical scrub synesthesia (`scrubbedPoint`) so dragging the curve below morphs the crystal & tint live
/// - Playable 3D optical crystal cube with tactile spring tilt & glass sheen
struct MarketIceHero: View {
    let snapshot: IceIndexSnapshot
    let animated: Bool
    var showTitle: Bool = true
    var interactiveCrystal: Bool = true
    var scrubbedPoint: IceHistoryPointDTO? = nil
    @Environment(\.dynamicTypeSize) private var type

    private var activeTemp: Double {
        scrubbedPoint?.composite ?? snapshot.compositeTemperature
    }

    private var activeBand: IceThermalBand {
        scrubbedPoint.map { IceThermalBand.from(temperature: $0.composite) } ?? snapshot.band
    }

    private var bandHue: IceHue {
        IcePalette.hue(forBand: activeBand)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 7) {
                    if showTitle {
                        Text("market.temperature")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(IcePalette.inkSecondary)
                    } else if let pt = scrubbedPoint {
                        Text("历史回看 · \(pt.day)")
                            .font(IceTypography.microMono(10.5))
                            .foregroundStyle(bandHue.ink)
                    } else {
                        Text("ICE INDEX · 6D COMPOSITE")
                            .font(IceTypography.microMono(9.5))
                            .foregroundStyle(IcePalette.inkTertiary)
                            .tracking(0.6)
                    }

                    Text(IceFormat.temperature(activeTemp, decimals: 1))
                        .font(IceTypography.heroNum(52))
                        .foregroundStyle(bandHue.ink)
                        .tracking(-2.0)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.62)
                        .contentTransition(.numericText(value: activeTemp))

                    // Optical frosted status pill + 90D percentile chip
                    HStack(spacing: 6) {
                        HStack(spacing: 5.5) {
                            Circle()
                                .fill(bandHue.iconGradient)
                                .frame(width: 7, height: 7)
                            Text(activeBand.rawValue)
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(bandHue.ink)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4.5)
                        .background(Color.white.opacity(0.86), in: Capsule(style: .continuous))
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(bandHue.pillBorder, lineWidth: 0.75)
                        )
                        .shadow(color: bandHue.mark.opacity(0.08), radius: 4, x: 0, y: 1.5)

                        Text("P\(snapshot.percentile90d)")
                            .font(IceTypography.microMono(11))
                            .foregroundStyle(IcePalette.inkSecondary)
                            .padding(.horizontal, 8.5)
                            .padding(.vertical, 4.5)
                            .background(Color.white.opacity(0.84), in: Capsule(style: .continuous))
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(IcePalette.hairline, lineWidth: 0.7)
                            )
                    }

                    // 90D percentile micro-bar
                    VStack(alignment: .leading, spacing: 4) {
                        Text("90日历史分位 · P\(snapshot.percentile90d)")
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(IcePalette.inkSecondary)

                        IceProgressBar(
                            progress: Double(snapshot.percentile90d) / 100.0,
                            hue: bandHue,
                            height: 5
                        )
                        .frame(maxWidth: 132)
                        .accessibilityHidden(true)
                    }
                    .padding(.top, 1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Optical 3D crystal cube resting cleanly over the pure-white trailing zone
                LivingIceCoreView(
                    band: activeBand,
                    size: type.isAccessibilitySize ? 112 : 146,
                    animated: animated,
                    interactive: interactiveCrystal && animated
                )
            }

            // Full-width calibrated -50° ~ +50° linear rail
            VStack(spacing: 3) {
                IceThermalTrackView(
                    progress: IceThermalScale.progress(activeTemp),
                    thumbColor: bandHue.mark
                )
                HStack {
                    Text(verbatim: "−50°")
                    Spacer()
                    Text("0° 冰点")
                        .fontWeight(.semibold)
                        .foregroundStyle(IcePalette.inkSecondary)
                    Spacer()
                    Text(verbatim: "+50°")
                }
                .font(IceTypography.microMono(10, weight: .semibold))
                .foregroundStyle(IcePalette.inkTertiary)
            }
            .accessibilityHidden(true)
        }
        .padding(15)
        .background(
            shape
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: bandHue.bentoStart, location: 0.0),
                            .init(color: bandHue.bentoMid, location: 0.36),
                            .init(color: Color.white, location: 0.62),
                            .init(color: Color.white, location: 1.0),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(color: bandHue.mark.opacity(0.09), radius: 16, x: 0, y: 6)
                .shadow(color: IcePalette.cardShadow, radius: 4, x: 0, y: 1.5)
        )
        .overlay(
            shape.strokeBorder(
                LinearGradient(
                    colors: [Color.white, bandHue.bentoBorder],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1.0
            )
        )
        .foregroundStyle(IcePalette.ink)
    }
}

/// 首页与冰度全景共用的加宽多周期冰度走势 + 四维光学遥测积木组件
struct MarketTrend: View {
    let history: [IceHistoryPointDTO]
    let metrics: CryoMetricsDTO?
    let bed: MacroIceBedDTO?
    var cracks: [IceCrackDTO] = []
    var facets: [IceFacetReading] = []
    var animated: Bool = true
    var onScrubPoint: ((IceHistoryPointDTO?) -> Void)? = nil

    @State private var selectedRange: IceTrendRange = .thirtyDays
    @State private var selection: Int?
    @State private var expandedMetric: Int?
    @Namespace private var rangeNS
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
        VStack(alignment: .leading, spacing: 12) {
            if !visibleHistory.isEmpty {
                let activeIdx = (selection.flatMap { visibleHistory.indices.contains($0) ? $0 : nil }) ?? (visibleHistory.count - 1)
                let point = visibleHistory[activeIdx]

                // 标题 + 轻盈浮白周期切换器（7日 / 30日 / 90日 / 1年）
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
                                    .foregroundStyle(sel ? IcePalette.sky : IcePalette.inkSecondary)
                                    .padding(.horizontal, 9)
                                    .frame(minWidth: 26, minHeight: 30)
                                    .background {
                                        if sel {
                                            RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                                                .fill(Color.white)
                                                .shadow(color: IcePalette.cardShadow, radius: 3, x: 0, y: 1)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                                                        .strokeBorder(IceHue.sky.pillBorder.opacity(0.8), lineWidth: 0.7)
                                                )
                                                .matchedGeometryEffect(id: "ice_trend_range_thumb", in: rangeNS)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(sel ? .isSelected : [])
                            .accessibilityIdentifier("ice_trend_range_\(r.rawValue)")
                        }
                    }
                    .padding(2.5)
                    .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(IcePalette.hairline, lineWidth: 0.6)
                    )
                    .animation(reduceMotion ? nil : IceSpring.crisp, value: selectedRange)
                    .sensoryFeedback(.selection, trigger: selectedRange)
                }

                // 当前读数条 + 优雅单行宏观锚点提示（绝不折成臃肿双行胶囊）
                VStack(alignment: .leading, spacing: 4) {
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

                        if isScrubbingHistorical {
                            IcePillBadge("历史回看", color: IcePalette.sky)
                        }
                    }

                    if let anchor = point.anchorLabel, !anchor.isEmpty {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(IceHue.wisteria.mark)
                                .frame(width: 5.5, height: 5.5)
                            Text(anchor)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(IcePalette.wisteria)
                                .lineLimit(1)
                        }
                    }
                }

                // 同色渐变 0° 冰点对称走势图（V9 加宽加高，直观大气，滑动实时联动上方冰核）
                mainTrendChart(at: activeIdx)
                    .transaction { $0.animation = nil }
                    .onChange(of: selection) { _, newIdx in
                        if let i = newIdx, visibleHistory.indices.contains(i), i != visibleHistory.count - 1 {
                            onScrubPoint?(visibleHistory[i])
                        } else {
                            onScrubPoint?(nil)
                        }
                    }
            }

            IceHairline()

            // 四维紧凑读数卡片（轻雾微格，点击展开同色雾光抽屉）
            if metrics != nil || bed != nil {
                let displayedRate = isScrubbingHistorical ? activePoint?.meltRate1d : metrics?.meltRate1d
                let displayedDepth = isScrubbingHistorical ? activePoint?.iceDepth : metrics?.iceDepth
                let displayedCrack = isScrubbingHistorical ? activePoint?.crackIndex : metrics?.crackIndex
                let displayedBed = isScrubbingHistorical ? activePoint?.macroBedTemp : bed?.temperature

                LazyVGrid(
                    columns: Array(
                        repeating: GridItem(.flexible(), spacing: 7),
                        count: type.isAccessibilitySize ? 2 : 4
                    ),
                    spacing: 7
                ) {
                    statCell(
                        0,
                        label: "market.change",
                        value: displayedRate.map { IceFormat.deltaTemperature($0) },
                        status: isScrubbingHistorical ? rateLabel(for: displayedRate) : metrics?.meltTrendLabel,
                        hue: rateHue(for: displayedRate),
                        tint: rateColor(for: displayedRate),
                        id: "ice_stat_change"
                    )
                    statCell(
                        1,
                        label: "market.depth",
                        value: displayedDepth.map { String($0) },
                        status: isScrubbingHistorical ? depthLabel(for: displayedDepth) : metrics?.iceDepthLabel,
                        hue: depthHue(for: displayedDepth),
                        tint: depthColor(for: displayedDepth),
                        id: "ice_stat_depth"
                    )
                    statCell(
                        2,
                        label: "market.cracks",
                        value: displayedCrack.map { String(format: "%.1f°", $0) },
                        status: isScrubbingHistorical ? crackLabel(for: displayedCrack) : metrics?.crackLevel,
                        hue: crackHue(for: displayedCrack),
                        tint: crackColor(for: displayedCrack),
                        id: "ice_stat_cracks"
                    )
                    statCell(
                        3,
                        label: "market.bed",
                        value: displayedBed.map { IceFormat.temperature($0, decimals: 1) },
                        status: isScrubbingHistorical ? bedLabel(for: displayedBed) : bed?.statusLabel,
                        hue: displayedBed.map { IcePalette.hue(forTemperature: $0) } ?? .indigo,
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

    // MARK: - Main Zero-Anchored Luminous Same-Hue Ice Trend Chart

    private func mainTrendChart(at activeIdx: Int) -> some View {
        let values = visibleHistory.map(\.composite)
        let spec = IceTrendRange.yAxisSpec(for: values)
        let domain = spec.domain
        let dataMin = values.min() ?? 0.0
        let dataMax = values.max() ?? 0.0
        let xTicks = evenlySpacedIndices(count: visibleHistory.count, desired: 4).map(Double.init)
        let activeVal = visibleHistory[activeIdx].composite
        let activeHue = IcePalette.hue(forTemperature: activeVal)
        let maxX = Double(max(visibleHistory.count - 1, 1))
        let xDomain: ClosedRange<Double> = -0.35...(maxX + max(0.85, maxX * 0.045))
        let doubleSelection = Binding<Double?>(
            get: { selection.map(Double.init) },
            set: { newVal in
                guard let v = newVal, !visibleHistory.isEmpty else {
                    selection = nil
                    return
                }
                selection = min(max(0, Int(v.rounded())), visibleHistory.count - 1)
            }
        )

        // Same-hue translucent area wash split cleanly at 0°
        let areaGradient: LinearGradient = {
            if dataMax <= 0.0 {
                return LinearGradient(
                    colors: [IceHue.sky.soft.opacity(0.05), IceHue.sky.mark.opacity(0.32)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            if dataMin >= 0.0 {
                return LinearGradient(
                    colors: [IceHue.coral.mark.opacity(0.32), IceHue.coral.soft.opacity(0.06)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            let z = min(max(dataMax / max(dataMax - dataMin, 0.01), 0.01), 0.99)
            return LinearGradient(
                stops: [
                    .init(color: IceHue.coral.mark.opacity(0.30), location: 0.0),
                    .init(color: IceHue.coral.soft.opacity(0.06), location: z),
                    .init(color: IceHue.sky.soft.opacity(0.06), location: z),
                    .init(color: IceHue.sky.mark.opacity(0.32), location: 1.0),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }()

        // Same-hue luminous curve stroke split cleanly at 0°
        let lineGradient: LinearGradient = {
            if dataMax <= 0.0 {
                return LinearGradient(
                    colors: [IceHue.sky.soft, IceHue.sky.mark, IceHue.cobalt.mark],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            if dataMin >= 0.0 {
                return LinearGradient(
                    colors: [IceHue.coral.mark, IceHue.coral.soft],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            let z = min(max(dataMax / max(dataMax - dataMin, 0.01), 0.01), 0.99)
            return LinearGradient(
                stops: [
                    .init(color: IceHue.coral.mark, location: 0.0),
                    .init(color: IceHue.coral.soft, location: max(0.0, z - 0.008)),
                    .init(color: IceHue.sky.soft, location: min(1.0, z + 0.008)),
                    .init(color: IceHue.sky.mark, location: 1.0),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }()

        return Chart {
            RuleMark(y: .value("冰点", 0.0))
                .lineStyle(StrokeStyle(lineWidth: 1.0, dash: [4, 3]))
                .foregroundStyle(IcePalette.inkTertiary.opacity(0.55))
                .annotation(position: .top, alignment: .leading, spacing: 2) {
                    Text("0° 冰点")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(IcePalette.inkSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.white.opacity(0.92), in: Capsule(style: .continuous))
                }

            ForEach(Array(visibleHistory.enumerated()), id: \.element.id) { i, point in
                AreaMark(
                    x: .value("日", Double(i)),
                    yStart: .value("零轴", 0.0),
                    yEnd: .value("冰度", point.composite)
                )
                .foregroundStyle(areaGradient)
                .interpolationMethod(.monotone)

                LineMark(
                    x: .value("日", Double(i)),
                    y: .value("冰度", point.composite)
                )
                .foregroundStyle(lineGradient)
                .lineStyle(StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.monotone)

                if let anchor = point.anchorLabel, !anchor.isEmpty {
                    PointMark(x: .value("日", Double(i)), y: .value("冰度", point.composite))
                        .foregroundStyle(IceHue.wisteria.mark)
                        .symbol {
                            Circle()
                                .fill(IceHue.wisteria.mark)
                                .frame(width: 7, height: 7)
                                .overlay { Circle().stroke(Color.white, lineWidth: 1.5) }
                        }
                }
            }

            if selection != nil {
                RuleMark(x: .value("选中", Double(activeIdx)))
                    .foregroundStyle(IcePalette.ink.opacity(0.32))
                    .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
            }

            PointMark(x: .value("日", Double(activeIdx)), y: .value("冰度", activeVal))
                .foregroundStyle(activeHue.mark)
                .symbol {
                    ZStack {
                        Circle()
                            .fill(activeHue.mark.opacity(0.20))
                            .frame(width: 19, height: 19)
                        Circle()
                            .fill(activeHue.mark)
                            .frame(width: 10, height: 10)
                            .overlay { Circle().stroke(Color.white, lineWidth: 2.2) }
                    }
                }
        }
        .chartXScale(domain: xDomain)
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
                    if let d = mark.as(Double.self) {
                        let i = Int(d.rounded())
                        if visibleHistory.indices.contains(i) {
                            Text(String(visibleHistory[i].day.suffix(5)))
                                .font(.system(size: 10))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                    }
                }
            }
        }
        .chartXSelection(value: doubleSelection)
        .frame(height: 184)
        .sensoryFeedback(.selection, trigger: selection)
    }

    // MARK: - 4 Compact Interactive Telemetry Mini-Cards

    private func statCell(
        _ index: Int,
        label: LocalizedStringKey,
        value: String?,
        status: String?,
        hue: IceHue,
        tint: Color,
        id: String
    ) -> some View {
        let isExpanded = expandedMetric == index
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        return Button {
            withAnimation(reduceMotion ? nil : IceSpring.crisp) {
                expandedMetric = isExpanded ? nil : index
            }
        } label: {
            VStack(spacing: 4) {
                HStack(spacing: 2.5) {
                    Text(label)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(isExpanded ? hue.ink : IcePalette.inkSecondary)
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(isExpanded ? hue.ink : IcePalette.inkTertiary.opacity(0.8))
                }
                Text(value ?? "—")
                    .font(IceTypography.metricNum(19))
                    .monospacedDigit()
                    .tracking(-0.5)
                    .foregroundStyle(tint)
                Text(status ?? "—")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(IcePalette.inkSecondary)
            }
            .lineLimit(type.isAccessibilitySize ? 2 : 1)
            .minimumScaleFactor(0.74)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
            .background {
                if isExpanded {
                    shape.fill(hue.bentoGradient)
                } else {
                    shape.fill(hue.mistGradient)
                }
            }
            .overlay(
                shape.strokeBorder(
                    isExpanded ? hue.bentoBorder : hue.cardBorder.opacity(0.65),
                    lineWidth: isExpanded ? 1.15 : 0.7
                )
            )
            .shadow(color: isExpanded ? hue.mark.opacity(0.10) : .clear, radius: 6, x: 0, y: 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(value == nil)
        .accessibilityAddTraits(isExpanded ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    // MARK: - Inline Space-Saving Expandable Metric Drawer

    private func drawerHue(for index: Int) -> IceHue {
        switch index {
        case 0: return rateHue(for: metrics?.meltRate1d)
        case 1: return depthHue(for: metrics?.iceDepth)
        case 2: return crackHue(for: metrics?.crackIndex)
        default: return bed.map { IcePalette.hue(forTemperature: $0.temperature) } ?? .indigo
        }
    }

    @ViewBuilder
    private func expandedMetricDrawer(for index: Int) -> some View {
        let hue = drawerHue(for: index)
        VStack(alignment: .leading, spacing: 11) {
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
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceMistCard(hue: hue, cornerRadius: 16, padding: 13)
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
                    .frame(width: 92)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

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
                            .foregroundStyle(IcePalette.inkTertiary.opacity(0.5))
                            .lineStyle(StrokeStyle(lineWidth: 0.8))
                        ForEach(points, id: \.0) { idx, _, val in
                            BarMark(
                                x: .value("日", idx),
                                yStart: .value("零", 0.0),
                                yEnd: .value("温变", val),
                                width: .ratio(0.65)
                            )
                            .foregroundStyle(val >= 0 ? IceHue.coral.verticalBarGradient : IceHue.sky.verticalBarGradient)
                            .cornerRadius(2)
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
                    .frame(width: 92)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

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
                            .foregroundStyle(IceHue.jade.mark.opacity(0.45))
                            .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                        RuleMark(y: .value("薄冰", 45))
                            .foregroundStyle(IceHue.crimson.mark.opacity(0.45))
                            .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                        ForEach(points, id: \.0) { idx, _, val in
                            AreaMark(x: .value("日", idx), yStart: .value("底", 10), yEnd: .value("厚", val))
                                .foregroundStyle(IceHue.sky.areaGradient(topOpacity: 0.24, bottomOpacity: 0.02))
                                .interpolationMethod(.monotone)
                            LineMark(x: .value("日", idx), y: .value("厚", val))
                                .foregroundStyle(IceHue.sky.mark)
                                .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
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
                    .frame(width: 92)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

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
                            .foregroundStyle(IceHue.crimson.mark.opacity(0.55))
                            .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [4, 3]))
                        ForEach(points, id: \.0) { idx, _, val in
                            AreaMark(x: .value("日", idx), yStart: .value("底", 0), yEnd: .value("裂", val))
                                .foregroundStyle(IceHue.crimson.areaGradient(topOpacity: 0.24, bottomOpacity: 0.02))
                                .interpolationMethod(.monotone)
                            LineMark(x: .value("日", idx), y: .value("裂", val))
                                .foregroundStyle(IceHue.crimson.mark)
                                .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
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

            if !cracks.isEmpty {
                IceHairline()
                VStack(alignment: .leading, spacing: 0) {
                    Text("当前活跃背离（\(cracks.count) 组）")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                        .padding(.bottom, 6)
                    ForEach(Array(cracks.prefix(4).enumerated()), id: \.element.id) { idx, crack in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text(crack.title)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                IcePillBadge(String(format: "温差 %.1f°", crack.deltaTemperature), color: IcePalette.coral)
                            }
                            IceCrackDivergenceBar(
                                hotLabel: crack.hotLabel,
                                coldLabel: crack.coldLabel,
                                spread: crack.deltaTemperature
                            )
                            Text(crack.description)
                                .font(.caption2)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineSpacing(2)
                        }
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)

                        if idx < min(cracks.count, 4) - 1 {
                            IceHairline()
                        }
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
                            .foregroundStyle(IcePalette.inkTertiary.opacity(0.55))
                            .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
                        ForEach(points, id: \.0) { idx, _, val in
                            AreaMark(x: .value("日", idx), yStart: .value("零", 0.0), yEnd: .value("冰床", val))
                                .foregroundStyle(IceHue.indigo.areaGradient(topOpacity: 0.20, bottomOpacity: 0.02))
                                .interpolationMethod(.monotone)
                            LineMark(x: .value("日", idx), y: .value("冰床", val))
                                .foregroundStyle(IceHue.indigo.mark)
                                .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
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
        .padding(.vertical, 4)
    }

    // MARK: - Hue & Color Helpers

    private func rateHue(for rate: Double?) -> IceHue {
        guard let rate, abs(rate) >= 0.05 else { return .sky }
        return rate > 0 ? .coral : .sky
    }

    private func depthHue(for depth: Int?) -> IceHue {
        guard let depth else { return .sky }
        if depth >= 70 { return .jade }
        if depth < 45 { return .crimson }
        return .sky
    }

    private func crackHue(for crack: Double?) -> IceHue {
        guard let crack else { return .sky }
        if crack >= 28 { return .crimson }
        if crack >= 18 { return .coral }
        return .aqua
    }

    private func rateColor(for rate: Double?) -> Color {
        guard let rate, abs(rate) >= 0.05 else { return IcePalette.ink }
        return rate > 0 ? IcePalette.warmingInk : IcePalette.sky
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
        if crack >= 18 { return IcePalette.warmingInk }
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
