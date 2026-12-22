import Charts
import SwiftUI

public enum ProChartStyle: String, CaseIterable, Identifiable, Sendable {
    case candle = "K 线"
    case line = "走势"

    public var id: String { rawValue }
}

/// 专业券商级全宽图表引擎（供个股 StockHubView 与跨资产 CrossAssetDetailView 共用）
/// - 主图：精修蜡烛/分时走势 + MA / EMA / BOLL 叠加 + 周期高低点 + 现价虚线标签 + 纵横联动十字准星
/// - 右侧边缘：投行目标价圆点/聚类锚点（点击弹出悬浮窗展示投行名、评级、目标价与具体理由，不遮挡蜡烛）
/// - 副图：VOL / MACD / RSI / KDJ 切换，与主图共享 X 轴同步拖动
struct ProFinancialChartView: View {
    let window: ChartWindow
    var unitPrefix: String = "$"
    var unitSuffix: String = ""
    var priceDecimals: Int = 2
    var currentPrice: Double? = nil
    var eventMarkers: [ChartEventMarker] = []
    var analystTargets: [AnalystTargetPoint] = []
    @Binding var selectedBarIndex: Int?

    @State private var chartStyle: ProChartStyle = .candle
    @State private var mainOverlay: MainOverlayIndicator = .ma
    @State private var subIndicator: SubChartIndicator = .volume
    @State private var showTargetMarkers: Bool = true
    @State private var activeCluster: AnalystTargetCluster?
    @State private var activeBankIndexInPopover: Int = 0
    @State private var didInitSubIndicator = false

    private var hasVolumeData: Bool {
        visibleBars.contains { $0.volume > 0 }
    }

    private var availableSubIndicators: [SubChartIndicator] {
        hasVolumeData ? SubChartIndicator.allCases : [.macd, .rsi, .kdj]
    }

    private var visibleBars: [OHLCBar] { window.bars }
    private var indicators: TechnicalIndicatorSeries { window.indicators }

    private var activeIndex: Int? {
        guard !visibleBars.isEmpty else { return nil }
        if let sel = selectedBarIndex, sel >= 0, sel < visibleBars.count {
            return sel
        }
        return visibleBars.count - 1
    }

    private var priceDomain: ClosedRange<Double> {
        var lowVal = visibleBars.map(\.low).min() ?? 0
        var highVal = visibleBars.map(\.high).max() ?? 100

        if mainOverlay == .boll {
            if let bLow = indicators.bollLower.compactMap({ $0 }).min() { lowVal = min(lowVal, bLow) }
            if let bHigh = indicators.bollUpper.compactMap({ $0 }).max() { highVal = max(highVal, bHigh) }
        } else if mainOverlay == .ma {
            let maVals = [indicators.ma5, indicators.ma10, indicators.ma20, indicators.ma60].joined().compactMap { $0 }
            if let mLow = maVals.min() { lowVal = min(lowVal, mLow) }
            if let mHigh = maVals.max() { highVal = max(highVal, mHigh) }
        } else if mainOverlay == .ema {
            let emaVals = (indicators.ema12 + indicators.ema26).compactMap { $0 }
            if let eLow = emaVals.min() { lowVal = min(lowVal, eLow) }
            if let eHigh = emaVals.max() { highVal = max(highVal, eHigh) }
        }

        let safeLow = min(lowVal, highVal)
        let safeHigh = max(safeLow + 0.01, max(lowVal, highVal))
        let span = max(safeHigh - safeLow, abs(safeHigh) * 0.03, 0.05)
        let minY = safeLow >= 0 ? max(0, safeLow - span * 0.14) : safeLow - span * 0.14
        let maxY = safeHigh + span * 0.16
        return minY...maxY
    }

    private var periodHighIndex: Int? {
        visibleBars.enumerated().max(by: { $0.element.high < $1.element.high })?.offset
    }

    private var periodLowIndex: Int? {
        visibleBars.enumerated().min(by: { $0.element.low < $1.element.low })?.offset
    }

    var body: some View {
        let bars = visibleBars
        let ind = indicators
        let domain = priceDomain
        let clusters = showTargetMarkers ? AnalystTargetCluster.cluster(points: analystTargets, domain: domain) : []

        VStack(alignment: .leading, spacing: 6) {
            // 1. 顶部紧凑工具条（左：K线/走势；右：主图叠加 MA/EMA/BOLL + 投行点开关）
            chartToolbarRow

            // 2. 实时指标数值 HUD（单行紧凑等宽，随手指拖动瞬时回显）
            if let idx = activeIndex {
                mainIndicatorLegendRow(index: idx, bars: bars, ind: ind)
            }

            // 3. 全宽主图（蜡烛 / 走势 + 叠加指标 + 现价虚线 + 右侧投行目标价锚点）
            mainChartView(bars: bars, ind: ind, domain: domain, clusters: clusters)

            IceHairline()

            // 4. 副图切换栏 + 实时副图指标读数
            subIndicatorHeaderRow(bars: bars, ind: ind)

            // 5. 同步副图（VOL / MACD / RSI / KDJ）
            subChartView(bars: bars, ind: ind)
        }
        .onAppear {
            if !didInitSubIndicator {
                didInitSubIndicator = true
                if !hasVolumeData {
                    subIndicator = .macd
                }
            }
        }
        .onChange(of: window.bars) {
            activeCluster = nil
            activeBankIndexInPopover = 0
        }
        .onChange(of: hasVolumeData) { _, hasVol in
            if !hasVol && subIndicator == .volume {
                subIndicator = .macd
            }
        }
    }

    // MARK: - 1. Chart Toolbar

    private var chartToolbarRow: some View {
        HStack(spacing: 8) {
            HStack(spacing: 2) {
                ForEach(ProChartStyle.allCases) { style in
                    let sel = chartStyle == style
                    Button {
                        chartStyle = style
                    } label: {
                        Text(style.rawValue)
                            .font(.system(size: 11.5, weight: sel ? .bold : .medium))
                            .foregroundStyle(sel ? IcePalette.sky : IcePalette.inkSecondary)
                            .padding(.horizontal, 9)
                            .frame(minHeight: 30)
                            .background {
                                if sel {
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(Color.white)
                                        .shadow(color: IcePalette.cardShadow, radius: 3, x: 0, y: 1)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .strokeBorder(IceHue.sky.pillBorder.opacity(0.8), lineWidth: 0.7)
                                        )
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2.5)
            .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 9.5, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 9.5, style: .continuous)
                    .strokeBorder(IcePalette.hairline, lineWidth: 0.6)
            )
            .sensoryFeedback(.selection, trigger: chartStyle)

            ScrollView(.horizontal) {
                HStack(spacing: 5) {
                    ForEach(MainOverlayIndicator.allCases) { mode in
                        let sel = mainOverlay == mode
                        Button {
                            mainOverlay = mode
                        } label: {
                            Text(mode.rawValue)
                                .font(.caption.weight(sel ? .bold : .medium))
                                .foregroundStyle(sel ? IcePalette.sky : IcePalette.inkSecondary)
                                .padding(.horizontal, 9)
                                .frame(minHeight: 30)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(sel ? IceHue.sky.pillFill : IcePalette.subSurface)
                                )
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder(sel ? IceHue.sky.pillBorder : IcePalette.hairline, lineWidth: 0.75)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(sel ? .isSelected : [])
                        .accessibilityIdentifier("chart_overlay_\(mode.rawValue)")
                    }

                    if !analystTargets.isEmpty {
                        Button {
                            withAnimation(IceSpring.crisp) {
                                showTargetMarkers.toggle()
                                if !showTargetMarkers { activeCluster = nil }
                            }
                        } label: {
                            HStack(spacing: 3.5) {
                                Circle()
                                    .fill(showTargetMarkers ? IceHue.indigo.mark : IcePalette.inkTertiary)
                                    .frame(width: 5.5, height: 5.5)
                                Text("投行目标 \(analystTargets.count)")
                                    .font(.system(size: 11, weight: .semibold))
                                    .monospacedDigit()
                            }
                            .foregroundStyle(showTargetMarkers ? IcePalette.indigo : IcePalette.inkTertiary)
                            .padding(.horizontal, 9)
                            .frame(minHeight: 30)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(showTargetMarkers ? IceHue.indigo.pillFill : IcePalette.subSurface)
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(showTargetMarkers ? IceHue.indigo.pillBorder : IcePalette.hairline, lineWidth: 0.75)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("chart_target_toggle")
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 16)
    }

    // MARK: - 2. Main Indicator Live Legend HUD

    private func mainIndicatorLegendRow(index: Int, bars: [OHLCBar], ind: TechnicalIndicatorSeries) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                if selectedBarIndex != nil, bars.indices.contains(index) {
                    let b = bars[index]
                    legendTag("日期", String(b.date.suffix(5)), IcePalette.inkSecondary)
                    legendTag("开", formatPrice(b.open), IcePalette.ink)
                    legendTag("高", formatPrice(b.high), IcePalette.sage)
                    legendTag("低", formatPrice(b.low), IcePalette.coral)
                    legendTag("收", formatPrice(b.close), b.isGain ? IcePalette.sage : IcePalette.coral)
                }

                switch mainOverlay {
                case .none:
                    if selectedBarIndex == nil, let last = bars.last {
                        legendTag("最新", formatPrice(last.close), IcePalette.ink)
                        if let hiIdx = periodHighIndex {
                            legendTag("区间高", formatPrice(bars[hiIdx].high), IcePalette.sage)
                        }
                        if let loIdx = periodLowIndex {
                            legendTag("区间低", formatPrice(bars[loIdx].low), IcePalette.coral)
                        }
                    }
                case .ma:
                    if let v = safeAt(ind.ma5, index) { legendTag("MA5", formatPrice(v), IcePalette.amber) }
                    if let v = safeAt(ind.ma10, index) { legendTag("MA10", formatPrice(v), IcePalette.sky) }
                    if let v = safeAt(ind.ma20, index) { legendTag("MA20", formatPrice(v), IcePalette.indigo) }
                    if let v = safeAt(ind.ma60, index) { legendTag("MA60", formatPrice(v), IcePalette.wisteria) }
                case .ema:
                    if let v = safeAt(ind.ema12, index) { legendTag("EMA12", formatPrice(v), IcePalette.sky) }
                    if let v = safeAt(ind.ema26, index) { legendTag("EMA26", formatPrice(v), IcePalette.amber) }
                case .boll:
                    if let v = safeAt(ind.bollUpper, index) { legendTag("UP", formatPrice(v), IcePalette.amber) }
                    if let v = safeAt(ind.bollMid, index) { legendTag("MID", formatPrice(v), IcePalette.sky) }
                    if let v = safeAt(ind.bollLower, index) { legendTag("DN", formatPrice(v), IcePalette.wisteria) }
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        .frame(height: 16)
    }

    private func legendTag(_ label: String, _ value: String, _ color: Color) -> some View {
        HStack(spacing: 3) {
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(color.opacity(0.88))
            Text(value)
                .font(.system(size: 10.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(color)
        }
    }

    // MARK: - 3. Main Candlestick / Line Chart + Right-Edge Analyst Target Markers

    private func barSelectionBinding(count: Int) -> Binding<Double?> {
        Binding(
            get: { selectedBarIndex.map(Double.init) },
            set: { newValue in
                guard let v = newValue, count > 0 else {
                    selectedBarIndex = nil
                    return
                }
                selectedBarIndex = min(max(0, Int(v.rounded())), count - 1)
            }
        )
    }

    private func mainChartView(
        bars: [OHLCBar],
        ind: TechnicalIndicatorSeries,
        domain: ClosedRange<Double>,
        clusters: [AnalystTargetCluster]
    ) -> some View {
        let indexByDate = Dictionary(bars.enumerated().map { ($0.element.date, $0.offset) }, uniquingKeysWith: { _, last in last })
        let span = max(domain.upperBound - domain.lowerBound, 0.01)
        let dojiHalfBody = span * 0.0032
        let candleHalfWidth: Double = bars.count > 160 ? 0.34 : 0.38
        let xDomain: ClosedRange<Double> = -0.6...(Double(max(bars.count, 1)) - 0.4)
        let latestPrice = currentPrice ?? bars.last?.close
        let xTicks = evenlySpacedIndices(count: bars.count, desired: 4).map(Double.init)
        let hiIdx = periodHighIndex
        let loIdx = periodLowIndex

        return Chart {
            // BOLL 通道阴影与三轨（在蜡烛底层，保证蜡烛清晰锐利）
            if mainOverlay == .boll {
                ForEach(bars.indices, id: \.self) { idx in
                    if let up = ind.bollUpper[idx], let dn = ind.bollLower[idx] {
                        AreaMark(
                            x: .value("日", Double(idx)),
                            yStart: .value("下轨", dn),
                            yEnd: .value("上轨", up)
                        )
                        .foregroundStyle(IcePalette.sky.opacity(0.075))
                    }
                }
                lineOverlaySeries(ind.bollUpper, name: "BOLL-UP", color: IcePalette.amber, width: 1.0)
                lineOverlaySeries(ind.bollMid, name: "BOLL-MID", color: IcePalette.sky, width: 1.0, dashed: true)
                lineOverlaySeries(ind.bollLower, name: "BOLL-DN", color: IcePalette.wisteria, width: 1.0)
            }

            // 蜡烛图 / 走势折线
            if chartStyle == .candle {
                ForEach(bars.indices, id: \.self) { idx in
                    let bar = bars[idx]
                    let xVal = Double(idx)
                    let color = bar.isGain ? IcePalette.gainMark : IcePalette.lossMark
                    let bodyLow = min(bar.open, bar.close)
                    let bodyHigh = max(bar.open, bar.close)
                    let isFlat = (bodyHigh - bodyLow) < dojiHalfBody * 2
                    let drawLow = isFlat ? bar.close - dojiHalfBody : bodyLow
                    let drawHigh = isFlat ? bar.close + dojiHalfBody : bodyHigh

                    RuleMark(
                        x: .value("日", xVal),
                        yStart: .value("低", bar.low),
                        yEnd: .value("高", bar.high)
                    )
                    .foregroundStyle(color.opacity(0.95))
                    .lineStyle(StrokeStyle(lineWidth: bars.count > 160 ? 0.85 : 1.1))

                    RectangleMark(
                        xStart: .value("左", xVal - candleHalfWidth),
                        xEnd: .value("右", xVal + candleHalfWidth),
                        yStart: .value("体底", drawLow),
                        yEnd: .value("体顶", drawHigh)
                    )
                    .foregroundStyle(color)
                    .cornerRadius(bars.count > 140 ? 0.5 : 1.0)
                }
            } else {
                let isGain = (bars.last?.close ?? 0) >= (bars.first?.open ?? 0)
                let hue: IceHue = isGain ? .jade : .crimson
                ForEach(bars.indices, id: \.self) { idx in
                    AreaMark(
                        x: .value("日", Double(idx)),
                        yStart: .value("底", domain.lowerBound),
                        yEnd: .value("收", bars[idx].close)
                    )
                    .foregroundStyle(hue.areaGradient(topOpacity: 0.28, bottomOpacity: 0.02))
                    .interpolationMethod(.monotone)

                    LineMark(
                        x: .value("日", Double(idx)),
                        y: .value("收", bars[idx].close),
                        series: .value("线", "价格")
                    )
                    .foregroundStyle(hue.mark)
                    .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)
                }
            }

            // MA / EMA 均线叠加
            if mainOverlay == .ma {
                lineOverlaySeries(ind.ma5, name: "MA5", color: IcePalette.amber, width: 1.15)
                lineOverlaySeries(ind.ma10, name: "MA10", color: IcePalette.sky, width: 1.15)
                lineOverlaySeries(ind.ma20, name: "MA20", color: IcePalette.indigo, width: 1.15)
                lineOverlaySeries(ind.ma60, name: "MA60", color: IcePalette.wisteria, width: 1.15)
            } else if mainOverlay == .ema {
                lineOverlaySeries(ind.ema12, name: "EMA12", color: IcePalette.sky, width: 1.25)
                lineOverlaySeries(ind.ema26, name: "EMA26", color: IcePalette.amber, width: 1.25)
            }

            // 区间最高/最低价微标注
            if let hiIdx, bars.indices.contains(hiIdx) {
                PointMark(x: .value("日", Double(hiIdx)), y: .value("高点", bars[hiIdx].high))
                    .symbolSize(0)
                    .annotation(position: .top, alignment: hiIdx > bars.count / 2 ? .trailing : .leading, spacing: 3) {
                        Text("高 \(formatPrice(bars[hiIdx].high))")
                            .font(.system(size: 9.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkSecondary)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Color.white.opacity(0.90), in: RoundedRectangle(cornerRadius: 3))
                    }
            }
            if let loIdx, bars.indices.contains(loIdx), loIdx != hiIdx {
                PointMark(x: .value("日", Double(loIdx)), y: .value("低点", bars[loIdx].low))
                    .symbolSize(0)
                    .annotation(position: .bottom, alignment: loIdx > bars.count / 2 ? .trailing : .leading, spacing: 3) {
                        Text("低 \(formatPrice(bars[loIdx].low))")
                            .font(.system(size: 9.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkSecondary)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Color.white.opacity(0.90), in: RoundedRectangle(cornerRadius: 3))
                    }
            }

            // 当前价虚线 + 右侧实时价签
            if let latestPrice, domain.contains(latestPrice) {
                let isUp = (bars.last?.isGain ?? true)
                let priceColor = isUp ? IcePalette.sage : IcePalette.coral
                RuleMark(y: .value("现价", latestPrice))
                    .foregroundStyle(priceColor.opacity(0.55))
                    .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
                    .annotation(position: .trailing, alignment: .center) {
                        Text(formatPrice(latestPrice))
                            .font(.system(size: 9.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(priceColor, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
            }

            // 当前选中的投行目标价水平虚线（仅在用户点中右侧某投行点时显现，绝不乱挡蜡烛）
            if let cluster = activeCluster, cluster.placement == .inChart {
                let targetPrice = cluster.items.indices.contains(activeBankIndexInPopover)
                    ? cluster.items[activeBankIndexInPopover].tp
                    : cluster.representativePrice
                if domain.contains(targetPrice) {
                    RuleMark(y: .value("投行目标", targetPrice))
                        .foregroundStyle(IcePalette.indigo.opacity(0.75))
                        .lineStyle(StrokeStyle(lineWidth: 1.1, dash: [4, 3]))
                }
            }

            // 期权异动打点（极克制小圆点，保持画面干净）
            ForEach(eventMarkers.filter { $0.kind == .optionSurge }) { m in
                if let idx = indexByDate[m.date] {
                    PointMark(x: .value("日", Double(idx)), y: .value("事件", m.price))
                        .foregroundStyle(IcePalette.sky)
                        .symbolSize(26)
                }
            }

            // 手指拖动纵横联动十字准星
            if let sel = selectedBarIndex, bars.indices.contains(sel) {
                RuleMark(x: .value("选中日", Double(sel)))
                    .foregroundStyle(IcePalette.ink.opacity(0.42))
                    .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
                RuleMark(y: .value("选中价", bars[sel].close))
                    .foregroundStyle(IcePalette.ink.opacity(0.32))
                    .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                PointMark(x: .value("选中日", Double(sel)), y: .value("选中价", bars[sel].close))
                    .foregroundStyle(IcePalette.ink)
                    .symbolSize(34)
            }
        }
        .chartXSelection(value: barSelectionBinding(count: bars.count))
        .chartXScale(domain: xDomain)
        .chartYScale(domain: domain)
        .chartXAxis {
            AxisMarks(values: xTicks) { mark in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
                    .foregroundStyle(IcePalette.hairline.opacity(0.75))
                AxisValueLabel {
                    if let d = mark.as(Double.self) {
                        let i = Int(d.rounded())
                        if bars.indices.contains(i) {
                            Text(String(bars[i].date.suffix(5)))
                                .font(.system(size: 10))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { val in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(IcePalette.hairline)
                AxisValueLabel {
                    if let d = val.as(Double.self) {
                        Text(formatAxisPrice(d))
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }
        }
        .chartOverlay { proxy in
            if !clusters.isEmpty {
                GeometryReader { geo in
                    if let plotAnchor = proxy.plotFrame {
                        let plotRect = geo[plotAnchor]
                        ForEach(clusters) { cluster in
                            let rawY: CGFloat = {
                                switch cluster.placement {
                                case .aboveCeiling:
                                    return plotRect.minY + 14
                                case .belowFloor:
                                    return plotRect.maxY - 14
                                case .inChart:
                                    if let y = proxy.position(forY: cluster.anchorPrice) {
                                        return min(max(plotRect.minY + 12, plotRect.minY + y), plotRect.maxY - 12)
                                    }
                                    return plotRect.midY
                                }
                            }()
                            rightEdgeTargetButton(cluster: cluster)
                                .position(
                                    x: cluster.placement == .inChart ? plotRect.maxX - 10 : plotRect.maxX - 38,
                                    y: rawY
                                )
                        }
                    }
                }
            }
        }
        .frame(height: 238)
        .padding(.leading, 8)
        .padding(.trailing, 8)
        .sensoryFeedback(.selection, trigger: selectedBarIndex)
    }

    @ChartContentBuilder
    private func lineOverlaySeries(
        _ values: [Double?],
        name: String,
        color: Color,
        width: CGFloat,
        dashed: Bool = false
    ) -> some ChartContent {
        ForEach(values.indices, id: \.self) { idx in
            if let v = values[idx] {
                LineMark(
                    x: .value("日", Double(idx)),
                    y: .value(name, v),
                    series: .value("线", name)
                )
                .foregroundStyle(color)
                .lineStyle(
                    dashed
                        ? StrokeStyle(lineWidth: width, dash: [3, 3])
                        : StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
                )
            }
        }
    }

    private func rightEdgeTargetButton(cluster: AnalystTargetCluster) -> some View {
        let isSelected = activeCluster?.id == cluster.id
        return Button {
            activeBankIndexInPopover = 0
            activeCluster = cluster
        } label: {
            if cluster.placement == .inChart {
                ZStack {
                    Circle()
                        .fill(isSelected ? IcePalette.indigo : IcePalette.indigo.opacity(0.92))
                        .frame(width: cluster.items.count > 1 ? 18 : 13, height: cluster.items.count > 1 ? 18 : 13)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white, lineWidth: 2)
                        )
                        .shadow(color: IcePalette.indigo.opacity(0.28), radius: 3, y: 1)
                    if cluster.items.count > 1 {
                        Text("\(cluster.items.count)")
                            .font(.system(size: 9.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: 28, height: 28)
                .contentShape(Circle())
            } else {
                let arrow = cluster.placement == .aboveCeiling ? "arrow.up" : "arrow.down"
                HStack(spacing: 3) {
                    Image(systemName: arrow)
                        .font(.system(size: 8.5, weight: .bold))
                    Text(cluster.items.count == 1
                         ? "\(cluster.items[0].org) \(formatPrice(cluster.items[0].tp))"
                         : "目标 \(cluster.items.count)家")
                        .font(.system(size: 10, weight: .bold))
                        .monospacedDigit()
                        .lineLimit(1)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? IcePalette.ink : IcePalette.indigo)
                        .shadow(color: IcePalette.indigo.opacity(0.24), radius: 3, y: 1)
                )
            }
        }
        .buttonStyle(.plain)
        .popover(
            isPresented: Binding(
                get: { activeCluster?.id == cluster.id },
                set: { presented in
                    if !presented, activeCluster?.id == cluster.id {
                        activeCluster = nil
                    }
                }
            ),
            arrowEdge: .trailing
        ) {
            AnalystTargetPopoverCard(
                cluster: cluster,
                selectedIndex: $activeBankIndexInPopover
            )
            .presentationCompactAdaptation(.popover)
        }
        .accessibilityLabel("查看投行目标价详情")
        .accessibilityIdentifier("analyst_target_dot_\(cluster.id)")
    }

    // MARK: - 4. Sub-Indicator Selector & Live Readout

    private func subIndicatorHeaderRow(bars: [OHLCBar], ind: TechnicalIndicatorSeries) -> some View {
        let idx = activeIndex ?? max(0, bars.count - 1)
        return HStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(availableSubIndicators) { mode in
                    let sel = subIndicator == mode
                    Button {
                        subIndicator = mode
                    } label: {
                        Text(mode.rawValue)
                            .font(.caption2.weight(sel ? .bold : .medium))
                            .foregroundStyle(sel ? IcePalette.sky : IcePalette.inkSecondary)
                            .padding(.horizontal, 8)
                            .frame(minHeight: 28)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(sel ? IceHue.sky.pillFill : Color.clear)
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(sel ? IceHue.sky.pillBorder : Color.clear, lineWidth: 0.7)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(sel ? .isSelected : [])
                    .accessibilityIdentifier("sub_indicator_\(mode.rawValue)")
                }
            }

            Spacer(minLength: 4)

            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    switch subIndicator {
                    case .volume:
                        if bars.indices.contains(idx) {
                            legendTag("VOL", formatVolume(bars[idx].volume), IcePalette.inkSecondary)
                        }
                        if let m5 = safeAt(ind.volMa5, idx) {
                            legendTag("MA5", formatVolume(m5), IcePalette.amber)
                        }
                    case .macd:
                        if let d = safeAt(ind.macdDif, idx) { legendTag("DIF", String(format: "%.2f", d), IcePalette.sky) }
                        if let s = safeAt(ind.macdDea, idx) { legendTag("DEA", String(format: "%.2f", s), IcePalette.amber) }
                        if let h = safeAt(ind.macdHist, idx) { legendTag("MACD", String(format: "%+.2f", h), h >= 0 ? IcePalette.sage : IcePalette.coral) }
                    case .rsi:
                        if let r6 = safeAt(ind.rsi6, idx) { legendTag("RSI6", String(format: "%.1f", r6), IcePalette.amber) }
                        if let r12 = safeAt(ind.rsi12, idx) { legendTag("RSI12", String(format: "%.1f", r12), IcePalette.sky) }
                        if let r24 = safeAt(ind.rsi24, idx) { legendTag("RSI24", String(format: "%.1f", r24), IcePalette.wisteria) }
                    case .kdj:
                        if let k = safeAt(ind.kdjK, idx) { legendTag("K", String(format: "%.1f", k), IcePalette.sky) }
                        if let d = safeAt(ind.kdjD, idx) { legendTag("D", String(format: "%.1f", d), IcePalette.amber) }
                        if let j = safeAt(ind.kdjJ, idx) { legendTag("J", String(format: "%.1f", j), IcePalette.wisteria) }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 16)
        .padding(.top, 2)
        .sensoryFeedback(.selection, trigger: subIndicator)
    }

    // MARK: - 5. Sub-Chart Canvas (VOL / MACD / RSI / KDJ)

    @ViewBuilder
    private func subChartView(bars: [OHLCBar], ind: TechnicalIndicatorSeries) -> some View {
        let xDomain: ClosedRange<Double> = -0.6...(Double(max(bars.count, 1)) - 0.4)
        let barHalfW: Double = bars.count > 160 ? 0.32 : 0.36
        switch subIndicator {
        case .volume:
            let maxVol = max(bars.map(\.volume).max() ?? 1, 1)
            Chart {
                ForEach(bars.indices, id: \.self) { idx in
                    let bar = bars[idx]
                    let isSel = selectedBarIndex == idx
                    let c = bar.isGain ? IcePalette.gainMark : IcePalette.lossMark
                    RectangleMark(
                        xStart: .value("左", Double(idx) - barHalfW),
                        xEnd: .value("右", Double(idx) + barHalfW),
                        yStart: .value("底", 0.0),
                        yEnd: .value("量", bar.volume)
                    )
                    .foregroundStyle(isSel ? IcePalette.ink : c.opacity(0.65))
                    .cornerRadius(0.8)
                }
                lineOverlaySeries(ind.volMa5, name: "VMA5", color: IcePalette.amber, width: 1.0)
                lineOverlaySeries(ind.volMa10, name: "VMA10", color: IcePalette.sky, width: 1.0)
                if let sel = selectedBarIndex, bars.indices.contains(sel) {
                    RuleMark(x: .value("选中", Double(sel)))
                        .foregroundStyle(IcePalette.ink.opacity(0.4))
                        .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
                }
            }
            .chartXSelection(value: barSelectionBinding(count: bars.count))
            .chartXScale(domain: xDomain)
            .chartYScale(domain: 0...(maxVol * 1.15))
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing, values: [maxVol]) { _ in
                    AxisValueLabel {
                        Text(formatVolume(maxVol))
                            .font(.system(size: 9.5))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }
            .frame(height: 78)
            .padding(.horizontal, 8)

        case .macd:
            let allVals = (ind.macdDif + ind.macdDea + ind.macdHist).compactMap { $0 }
            let absMax = max(allVals.map(abs).max() ?? 1.0, 0.05) * 1.15
            Chart {
                RuleMark(y: .value("零轴", 0.0))
                    .foregroundStyle(IcePalette.inkTertiary.opacity(0.55))
                    .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                ForEach(bars.indices, id: \.self) { idx in
                    if let h = ind.macdHist[idx] {
                        RectangleMark(
                            xStart: .value("左", Double(idx) - barHalfW * 0.85),
                            xEnd: .value("右", Double(idx) + barHalfW * 0.85),
                            yStart: .value("零", min(0.0, h)),
                            yEnd: .value("柱", max(0.0, h))
                        )
                        .foregroundStyle(h >= 0 ? IcePalette.gainMark : IcePalette.lossMark)
                        .cornerRadius(0.6)
                    }
                }
                lineOverlaySeries(ind.macdDif, name: "DIF", color: IcePalette.sky, width: 1.2)
                lineOverlaySeries(ind.macdDea, name: "DEA", color: IcePalette.amber, width: 1.2)
                if let sel = selectedBarIndex, bars.indices.contains(sel) {
                    RuleMark(x: .value("选中", Double(sel)))
                        .foregroundStyle(IcePalette.ink.opacity(0.4))
                        .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
                }
            }
            .chartXSelection(value: barSelectionBinding(count: bars.count))
            .chartXScale(domain: xDomain)
            .chartYScale(domain: (-absMax)...absMax)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing, values: [-absMax * 0.7, 0, absMax * 0.7]) { val in
                    AxisValueLabel {
                        if let d = val.as(Double.self) {
                            Text(String(format: "%.1f", d))
                                .font(.system(size: 9.5))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                    }
                }
            }
            .frame(height: 82)
            .padding(.horizontal, 8)

        case .rsi:
            Chart {
                RuleMark(y: .value("超买", 70.0))
                    .foregroundStyle(IcePalette.coral.opacity(0.4))
                    .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                RuleMark(y: .value("超卖", 30.0))
                    .foregroundStyle(IcePalette.sage.opacity(0.4))
                    .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                lineOverlaySeries(ind.rsi6, name: "RSI6", color: IcePalette.amber, width: 1.2)
                lineOverlaySeries(ind.rsi12, name: "RSI12", color: IcePalette.sky, width: 1.2)
                lineOverlaySeries(ind.rsi24, name: "RSI24", color: IcePalette.wisteria, width: 1.1)
                if let sel = selectedBarIndex, bars.indices.contains(sel) {
                    RuleMark(x: .value("选中", Double(sel)))
                        .foregroundStyle(IcePalette.ink.opacity(0.4))
                        .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
                }
            }
            .chartXSelection(value: barSelectionBinding(count: bars.count))
            .chartXScale(domain: xDomain)
            .chartYScale(domain: 0...100)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing, values: [30, 50, 70]) { val in
                    AxisValueLabel {
                        if let d = val.as(Double.self) {
                            Text("\(Int(d))")
                                .font(.system(size: 9.5))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                    }
                }
            }
            .frame(height: 82)
            .padding(.horizontal, 8)

        case .kdj:
            let allKdj = (ind.kdjK + ind.kdjD + ind.kdjJ).compactMap { $0 }
            let lo = min(0, (allKdj.min() ?? 0) - 5)
            let hi = max(100, (allKdj.max() ?? 100) + 5)
            Chart {
                RuleMark(y: .value("80", 80.0))
                    .foregroundStyle(IcePalette.coral.opacity(0.38))
                    .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                RuleMark(y: .value("20", 20.0))
                    .foregroundStyle(IcePalette.sage.opacity(0.38))
                    .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                lineOverlaySeries(ind.kdjK, name: "K", color: IcePalette.sky, width: 1.2)
                lineOverlaySeries(ind.kdjD, name: "D", color: IcePalette.amber, width: 1.2)
                lineOverlaySeries(ind.kdjJ, name: "J", color: IcePalette.wisteria, width: 1.15)
                if let sel = selectedBarIndex, bars.indices.contains(sel) {
                    RuleMark(x: .value("选中", Double(sel)))
                        .foregroundStyle(IcePalette.ink.opacity(0.4))
                        .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
                }
            }
            .chartXSelection(value: barSelectionBinding(count: bars.count))
            .chartXScale(domain: xDomain)
            .chartYScale(domain: lo...hi)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing, values: [20, 50, 80]) { val in
                    AxisValueLabel {
                        if let d = val.as(Double.self) {
                            Text("\(Int(d))")
                                .font(.system(size: 9.5))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                    }
                }
            }
            .frame(height: 82)
            .padding(.horizontal, 8)
        }
    }

    // MARK: - Helpers

    private func safeAt(_ arr: [Double?], _ idx: Int) -> Double? {
        guard arr.indices.contains(idx) else { return nil }
        return arr[idx]
    }

    private func formatPrice(_ value: Double) -> String {
        let dec = (priceDecimals == 2 && abs(value) >= 1000) ? 0 : priceDecimals
        return "\(unitPrefix)\(String(format: "%.\(dec)f", value))\(unitSuffix)"
    }

    private func formatAxisPrice(_ value: Double) -> String {
        if abs(value) >= 1000 {
            return "\(unitPrefix)\(String(format: "%.0f", value))\(unitSuffix)"
        }
        let dec = unitSuffix == "%" ? 2 : (abs(value) >= 100 ? 0 : priceDecimals)
        return "\(unitPrefix)\(String(format: "%.\(dec)f", value))\(unitSuffix)"
    }

    private func formatVolume(_ vol: Double) -> String {
        if vol >= 1e9 { return String(format: "%.2fB", vol / 1e9) }
        if vol >= 1e6 { return String(format: "%.1fM", vol / 1e6) }
        if vol >= 1e3 { return String(format: "%.0fK", vol / 1e3) }
        return String(format: "%.0f", vol)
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

// MARK: - Analyst Target Floating Popover Card (投行目标价悬浮详情窗)

struct AnalystTargetPopoverCard: View {
    let cluster: AnalystTargetCluster
    @Binding var selectedIndex: Int
    var fixedWidth: CGFloat? = 292
    var onClose: (() -> Void)? = nil

    private var activePoint: AnalystTargetPoint? {
        guard !cluster.items.isEmpty else { return nil }
        let idx = min(max(0, selectedIndex), cluster.items.count - 1)
        return cluster.items[idx]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if cluster.items.count > 1 {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(Array(cluster.items.enumerated()), id: \.element.id) { idx, pt in
                            let sel = idx == min(max(0, selectedIndex), cluster.items.count - 1)
                            Button {
                                withAnimation(IceSpring.crisp) { selectedIndex = idx }
                            } label: {
                                Text("\(pt.org) \(IceFormat.currencyAmount(pt.tp, currency: pt.currency))")
                                    .font(.system(size: 11, weight: sel ? .bold : .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(sel ? .white : IcePalette.ink)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background {
                                        if sel {
                                            Capsule(style: .continuous)
                                                .fill(IceHue.indigo.solidPillGradient)
                                        } else {
                                            Capsule(style: .continuous)
                                                .fill(IcePalette.subSurface)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }

            if let pt = activePoint {
                HStack(alignment: .center, spacing: 6) {
                    Text(pt.org)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                    IcePillBadge(pt.displayRating, color: IcePalette.indigo)
                    Spacer(minLength: 4)
                    if !pt.date.isEmpty {
                        Text(pt.date)
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                    if let onClose {
                        Button(action: onClose) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.body)
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("关闭投行目标价详情")
                        .accessibilityIdentifier("analyst_target_close_button")
                    }
                }

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(IceFormat.currencyAmount(pt.tp, currency: pt.currency))
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.ink)
                    if let old = pt.tpOld, abs(old - pt.tp) >= 0.01 {
                        Text("原 \(IceFormat.currencyAmount(old, currency: pt.currency))")
                            .font(.caption)
                            .monospacedDigit()
                            .strikethrough()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                    if let delta = pt.impliedDeltaPct {
                        IcePillBadge(
                            "较现价 \(IceFormat.signedPercent(delta, digits: 1))",
                            color: delta >= 0 ? IcePalette.sage : IcePalette.coral
                        )
                    }
                }

                IceHairline()

                if let view = pt.view, !view.isEmpty {
                    Text(view)
                        .font(.footnote)
                        .foregroundStyle(IcePalette.ink)
                        .lineSpacing(3.5)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("公开披露最新目标价 \(IceFormat.currencyAmount(pt.tp, currency: pt.currency))（评级：\(pt.displayRating)），暂无额外摘要原文。")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(3)
                }

                if !pt.points.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(pt.points.prefix(3), id: \.self) { bullet in
                            HStack(alignment: .top, spacing: 6) {
                                Circle()
                                    .fill(IcePalette.indigo)
                                    .frame(width: 4, height: 4)
                                    .padding(.top, 6)
                                Text(bullet)
                                    .font(.caption)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .lineSpacing(2.5)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
        }
        .padding(14)
        .frame(width: fixedWidth, alignment: .leading)
        .frame(maxWidth: fixedWidth == nil ? .infinity : nil, alignment: .leading)
        .background(Color.white)
    }
}

// MARK: - K-Line Top Rotating Hot News Ticker Bar (个股 K 线上方热点资讯轮播条)

struct StockHotNewsTickerBar: View {
    let items: [StockNewsItemDTO]
    let mode: NewsLanguageMode
    let translations: [String: String]
    let onTapItem: (StockNewsItemDTO) -> Void

    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var currentIndex: Int = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let forceStaticMotion = ProcessInfo.processInfo.arguments.contains("-icebrief-static-motion")

    private var autoAdvance: Bool {
        items.count > 1 && phase == .active && !reduceMotion && !voiceOver && !Self.forceStaticMotion
    }

    private var safeIndex: Int {
        guard !items.isEmpty else { return 0 }
        return currentIndex % items.count
    }

    private func displayHeadline(for item: StockNewsItemDTO) -> String {
        let zh = item.headlineZh ?? translations[item.headline]
        if !item.isEnglishSource || mode == .original { return item.headline }
        return zh ?? item.headline
    }

    private func tagColor(for item: StockNewsItemDTO) -> Color {
        switch item.tag {
        case "盘前催化", "盘前要闻": return IcePalette.amber
        case "期权催化": return IcePalette.wisteria
        case "SEC 公告": return IcePalette.indigo
        case "BYOK 媒体": return IcePalette.aqua
        default: return IcePalette.sky
        }
    }

    private func compactTime(_ raw: String) -> String {
        if let range = raw.range(of: " · ") {
            return String(raw[..<range.lowerBound])
        }
        return raw
    }

    var body: some View {
        if !items.isEmpty {
            let item = items[safeIndex]
            let shortTime = compactTime(item.timeLabel)
            HStack(spacing: 8) {
                IceLivePulseDot(color: tagColor(for: item), size: 5.5)

                Text(item.tag)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(tagColor(for: item))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(tagColor(for: item).opacity(0.10), in: Capsule(style: .continuous))
                    .fixedSize()

                Button {
                    onTapItem(item)
                } label: {
                    HStack(spacing: 6) {
                        Text(displayHeadline(for: item))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.ink)
                            .lineLimit(1)
                            .id(item.id)
                            .transition(
                                reduceMotion || Self.forceStaticMotion
                                    ? .opacity
                                    : .asymmetric(
                                        insertion: .move(edge: .bottom).combined(with: .opacity),
                                        removal: .move(edge: .top).combined(with: .opacity)
                                    )
                            )
                        Spacer(minLength: 2)
                        if !shortTime.isEmpty {
                            Text(shortTime)
                                .font(.system(size: 10))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                                .fixedSize()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if items.count > 1 {
                    Button {
                        withAnimation(IceSpring.crisp) {
                            currentIndex = (safeIndex + 1) % items.count
                        }
                    } label: {
                        HStack(spacing: 2) {
                            Text("\(safeIndex + 1)/\(items.count)")
                                .font(.system(size: 10, weight: .semibold))
                                .monospacedDigit()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 8.5, weight: .bold))
                        }
                        .foregroundStyle(IcePalette.inkTertiary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(IcePalette.subSurface, in: Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("切换下一条热点资讯")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8.5)
            .background(Color.white)
            .clipped()
            .task(id: autoAdvance ? items.count : 0) {
                guard autoAdvance else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(6))
                    guard !Task.isCancelled else { break }
                    await MainActor.run {
                        withAnimation(IceSpring.crisp) {
                            currentIndex = (currentIndex + 1) % max(1, items.count)
                        }
                    }
                }
            }
            .accessibilityIdentifier("stock_hot_news_ticker")
        }
    }
}
