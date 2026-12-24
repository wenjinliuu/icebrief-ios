import Charts
import SwiftUI
import UIKit

public enum ProChartStyle: String, CaseIterable, Identifiable, Sendable {
    case candle = "K线"
    case line = "走势"

    public var id: String { rawValue }
}

/// 专业券商级全宽多周期图表引擎（供个股 StockHubView 与跨资产 CrossAssetDetailView 共用）
/// - 顶部直选 日K / 周K / 月K / 年K（客户端无损聚合，零额外请求）+ K线 / 走势切换
/// - 主图：双指捏合缩放 + 横向平移历史 + 双击复原 + 精修蜡烛/分时 + MA/EMA/BOLL 可点击关闭叠加 + 投行目标价右侧锚点
/// - 副图：VOL / MACD / RSI / KDJ 自由多选叠展（选 1 个展 1 个、选 2 个同步上下叠展，X 轴与十字准星实时锁定）
struct ProFinancialChartView: View {
    let dailyBars: [OHLCBar]
    var unitPrefix: String = "$"
    var unitSuffix: String = ""
    var priceDecimals: Int = 2
    var currentPrice: Double? = nil
    var eventMarkers: [ChartEventMarker] = []
    var analystTargets: [AnalystTargetPoint] = []
    @Binding var selectedInterval: KLineInterval
    @Binding var selectedBar: OHLCBar?
    var onVisibleRangeStatsChange: ((_ high: Double, _ low: Double, _ count: Int) -> Void)? = nil

    @State private var history = ChartHistory([])
    @State private var viewport = ChartViewport.initial(totalCount: 0, interval: .daily)
    @State private var selectedVisibleIndex: Int?
    @State private var chartStyle: ProChartStyle = .candle
    @State private var mainOverlay: MainOverlayIndicator = .ma
    @State private var activeSubIndicators: [SubChartIndicator] = [.volume]
    @State private var showTargetMarkers: Bool = true
    @State private var fitTargetsInYAxis: Bool = true
    @State private var activeCluster: AnalystTargetCluster?
    @State private var activeBankIndexInPopover: Int = 0
    @State private var didInitSubIndicators = false

    // Gesture states for smooth pinch-to-zoom, direct horizontal pan, and crosshair scrub
    @State private var pinchAnchorViewport: ChartViewport?
    @State private var panAnchorViewport: ChartViewport?
    @State private var plotWidth: CGFloat = 320
    @State private var zoomHapticToken = 0

    @Namespace private var intervalNS
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var currentWindow: ChartWindow {
        history.window(range: viewport.sliceRange)
    }

    private var visibleBars: [OHLCBar] { currentWindow.bars }
    private var indicators: TechnicalIndicatorSeries { currentWindow.indicators }

    private var hasVolumeData: Bool {
        history.bars.contains { $0.volume > 0 }
    }

    private var availableSubIndicators: [SubChartIndicator] {
        hasVolumeData ? SubChartIndicator.allCases : [.macd, .rsi, .kdj]
    }

    private var activeIndex: Int? {
        guard !visibleBars.isEmpty else { return nil }
        if let sel = selectedVisibleIndex, visibleBars.indices.contains(sel) {
            return sel
        }
        return visibleBars.count - 1
    }

    private var targetSummary: (low: Double, median: Double, high: Double)? {
        let sorted = analystTargets.map(\.tp).filter { $0.isFinite && $0 > 0 }.sorted()
        guard let lo = sorted.first, let hi = sorted.last else { return nil }
        let midIdx = sorted.count / 2
        let med = sorted.count % 2 == 1 ? sorted[midIdx] : (sorted[midIdx - 1] + sorted[midIdx]) / 2.0
        return (lo, med, hi)
    }

    private var defaultFutureSlotsForCurrentData: Int {
        let total = history.bars.count
        let vis = min(total, max(min(total, selectedInterval.minVisibleBars), selectedInterval.defaultVisibleBars))
        return ChartViewport.defaultFutureSlots(for: vis, hasAnalystTargets: !analystTargets.isEmpty)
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

        // When showing the right-side target projection cone, smoothly accommodate institutional targets
        // if they stay within a healthy readability envelope (never squashing candles flat).
        if showTargetMarkers, fitTargetsInYAxis, viewport.rightOffset == 0, viewport.futureSlots >= 3,
           let tp = targetSummary {
            let candleSpan = max(highVal - lowVal, max(highVal, 1) * 0.12)
            let mergedLow = min(lowVal, tp.low)
            let mergedHigh = max(highVal, tp.high)
            if (mergedHigh - mergedLow) <= candleSpan * 2.6 {
                lowVal = mergedLow
                highVal = mergedHigh
            } else {
                let medLow = min(lowVal, tp.median)
                let medHigh = max(highVal, tp.median)
                if (medHigh - medLow) <= candleSpan * 2.4 {
                    lowVal = medLow
                    highVal = medHigh
                }
            }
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

    /// Total X-axis slots = rendered candles + open right-side future projection slots (`viewport.futureSlots`).
    private func totalXSlots(for barCount: Int) -> Int {
        let withFuture = barCount + (viewport.rightOffset == 0 ? viewport.futureSlots : 0)
        return max(withFuture, selectedInterval == .yearly ? 5 : 6)
    }

    /// Adaptive X-domain keeps candles aligned with sub-charts while reserving right-side future space when `futureSlots > 0`.
    private func xDomain(for count: Int) -> ClosedRange<Double> {
        let slots = totalXSlots(for: count)
        if viewport.rightOffset == 0 && viewport.futureSlots > 0 {
            return -0.65...(Double(max(slots, 1)) - 0.35)
        }
        let trailingPad = Double(max(0, slots - count)) * 0.5
        let leadingPad = Double(max(0, slots - count)) * 0.5
        return (-0.65 - leadingPad)...(Double(max(count, 1)) - 0.35 + trailingPad)
    }

    private func candleHalfWidth(for count: Int) -> Double {
        let slots = totalXSlots(for: count)
        if slots <= 6 { return 0.26 }
        if slots <= 25 { return 0.34 }
        if slots <= 110 { return 0.38 }
        return 0.33
    }

    var body: some View {
        let bars = visibleBars
        let ind = indicators
        let domain = priceDomain
        let clusters = showTargetMarkers ? AnalystTargetCluster.cluster(points: analystTargets, domain: domain) : []
        let resolvedSubs = SubChartSelection.normalized(activeSubIndicators, available: availableSubIndicators)

        VStack(alignment: .leading, spacing: 7) {
            // 1. 顶部券商周期条（日K / 周K / 月K / 年K）+ K线/走势 切换
            intervalAndStyleHeader

            // 2. 主图指标开关（MA / EMA / BOLL 点击切换/关闭）+ 投行目标 + 缩放复原
            overlayToolbarRow

            // 3. 实时指标数值 HUD（等宽单行，随十字准星/缩放瞬时同步）
            if let idx = activeIndex {
                mainIndicatorLegendRow(index: idx, bars: bars, ind: ind)
            }

            // 4. 全宽主图（支持双指捏合缩放、横向平移、点击/长按十字准星、双击复原）
            mainChartView(bars: bars, ind: ind, domain: domain, clusters: clusters)

            // 5. 紧凑历史进度微轨（当总历史多于当前视野时显现，可拖动快速回溯历史）
            if viewport.canPan, let firstBar = bars.first, let lastBar = bars.last {
                historyScrubRail(firstDate: firstBar.date, lastDate: lastBar.date)
            }

            IceHairline()
                .padding(.top, 2)

            // 6. 多选副图切换栏（VOL / MACD / RSI / KDJ 自由叠加）
            subIndicatorSelectorStrip(resolvedSubs: resolvedSubs)

            // 7. 动态叠展副图栈（选 1 个展 1 个，选 2 个同步叠展 2 个，全关则收起）
            ForEach(Array(resolvedSubs.enumerated()), id: \.element) { paneIdx, mode in
                if paneIdx > 0 {
                    IceHairline(insetLeading: 16)
                        .padding(.top, 2)
                }
                VStack(alignment: .leading, spacing: 3) {
                    subIndicatorLegendLine(mode: mode, bars: bars, ind: ind)
                    subChartCanvas(
                        mode: mode,
                        bars: bars,
                        ind: ind,
                        paneHeight: resolvedSubs.count >= 2 ? 72 : 82
                    )
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("sub_chart_pane_\(mode.rawValue)")
            }
        }
        .onAppear {
            rebuildSeries(resetViewport: true)
            if !didInitSubIndicators {
                didInitSubIndicators = true
                activeSubIndicators = hasVolumeData ? [.volume] : [.macd]
            }
        }
        .onChange(of: dailyBars) {
            rebuildSeries(resetViewport: true)
            if !hasVolumeData {
                let cleaned = SubChartSelection.normalized(activeSubIndicators, available: availableSubIndicators)
                activeSubIndicators = cleaned.isEmpty ? [.macd] : cleaned
            }
        }
        .onChange(of: selectedInterval) {
            rebuildSeries(resetViewport: true)
        }
        .onChange(of: analystTargets.count) { _, newCount in
            if newCount > 0, viewport.rightOffset == 0, !history.bars.isEmpty {
                let defFuture = defaultFutureSlotsForCurrentData
                if viewport.futureSlots < defFuture {
                    viewport = ChartViewport(
                        totalCount: viewport.totalCount,
                        visibleCount: viewport.visibleCount,
                        rightOffset: 0,
                        futureSlots: defFuture
                    )
                }
            }
        }
        .onChange(of: viewport) {
            notifyRangeStats()
        }
        .onChange(of: selectedVisibleIndex) { _, newIdx in
            if let i = newIdx, visibleBars.indices.contains(i) {
                selectedBar = visibleBars[i]
            } else {
                selectedBar = nil
            }
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.45), trigger: zoomHapticToken)
    }

    private func rebuildSeries(resetViewport: Bool) {
        let aggregated = OHLCAggregator.aggregate(dailyBars, interval: selectedInterval)
        history = ChartHistory(aggregated)
        if resetViewport || viewport.totalCount != aggregated.count {
            let vis = min(aggregated.count, max(min(aggregated.count, selectedInterval.minVisibleBars), selectedInterval.defaultVisibleBars))
            let defFuture = ChartViewport.defaultFutureSlots(for: vis, hasAnalystTargets: !analystTargets.isEmpty)
            viewport = ChartViewport.initial(totalCount: aggregated.count, interval: selectedInterval, futureSlots: defFuture)
        }
        selectedVisibleIndex = nil
        selectedBar = nil
        activeCluster = nil
        activeBankIndexInPopover = 0
        notifyRangeStats()
    }

    private func notifyRangeStats() {
        let bars = visibleBars
        guard !bars.isEmpty,
              let hi = bars.map(\.high).max(),
              let lo = bars.map(\.low).min() else { return }
        onVisibleRangeStatsChange?(hi, lo, bars.count)
    }

    // MARK: - 1. Interval Bar (日K / 周K / 月K / 年K) + Style Switch

    private var intervalAndStyleHeader: some View {
        let animate = !reduceMotion && !IceSpring.forceStaticMotion
        return HStack(spacing: 10) {
            HStack(spacing: 2) {
                ForEach(KLineInterval.allCases) { interval in
                    let sel = selectedInterval == interval
                    Button {
                        guard selectedInterval != interval else { return }
                        if animate {
                            withAnimation(IceSpring.crisp) { selectedInterval = interval }
                        } else {
                            selectedInterval = interval
                        }
                    } label: {
                        Text(LocalizedStringKey(interval.localizationKey))
                            .font(.system(size: 12.5, weight: sel ? .bold : .medium))
                            .foregroundStyle(sel ? IcePalette.sky : IcePalette.inkSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 32)
                            .background {
                                if sel {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(Color.white)
                                        .shadow(color: IcePalette.cardShadow, radius: 3, x: 0, y: 1)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .strokeBorder(IceHue.sky.pillBorder.opacity(0.85), lineWidth: 0.75)
                                        )
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(sel ? .isSelected : [])
                    .accessibilityIdentifier("kline_interval_\(interval.rawValue)")
                }
            }
            .padding(2.5)
            .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 10.5, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10.5, style: .continuous)
                    .strokeBorder(IcePalette.hairline, lineWidth: 0.6)
            )
            .sensoryFeedback(.selection, trigger: selectedInterval)

            HStack(spacing: 2) {
                ForEach(ProChartStyle.allCases) { style in
                    let sel = chartStyle == style
                    Button {
                        chartStyle = style
                    } label: {
                        Text(style.rawValue)
                            .font(.system(size: 11.5, weight: sel ? .bold : .medium))
                            .foregroundStyle(sel ? IcePalette.ink : IcePalette.inkTertiary)
                            .padding(.horizontal, 8)
                            .frame(minHeight: 32)
                            .background {
                                if sel {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(Color.white)
                                        .shadow(color: IcePalette.cardShadow, radius: 2.5, x: 0, y: 1)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(sel ? .isSelected : [])
                }
            }
            .padding(2.5)
            .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 10.5, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10.5, style: .continuous)
                    .strokeBorder(IcePalette.hairline, lineWidth: 0.6)
            )
            .fixedSize()
            .sensoryFeedback(.selection, trigger: chartStyle)
        }
        .padding(.horizontal, 16)
    }

    // MARK: - 2. Overlay Pills (MA / EMA / BOLL) + Targets + Zoom Reset

    private var overlayToolbarRow: some View {
        HStack(spacing: 6) {
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(MainOverlayIndicator.toggleableCases) { mode in
                        let sel = mainOverlay == mode
                        Button {
                            mainOverlay = sel ? .none : mode
                        } label: {
                            Text(mode.rawValue)
                                .font(.caption2.weight(sel ? .bold : .medium))
                                .foregroundStyle(sel ? IcePalette.sky : IcePalette.inkSecondary)
                                .padding(.horizontal, 10)
                                .frame(minHeight: 27)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(sel ? IceHue.sky.pillFill : IcePalette.subSurface)
                                )
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder(sel ? IceHue.sky.pillBorder : IcePalette.hairline, lineWidth: 0.7)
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
                                    .frame(width: 5, height: 5)
                                Text("投行目标 \(analystTargets.count)")
                                    .font(.caption2.weight(.semibold))
                                    .monospacedDigit()
                            }
                            .foregroundStyle(showTargetMarkers ? IcePalette.indigo : IcePalette.inkTertiary)
                            .padding(.horizontal, 9)
                            .frame(minHeight: 27)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(showTargetMarkers ? IceHue.indigo.pillFill : IcePalette.subSurface)
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(showTargetMarkers ? IceHue.indigo.pillBorder : IcePalette.hairline, lineWidth: 0.7)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("chart_target_toggle")
                    }
                    if !analystTargets.isEmpty && showTargetMarkers {
                        Button {
                            withAnimation(IceSpring.crisp) {
                                fitTargetsInYAxis.toggle()
                            }
                        } label: {
                            Text(fitTargetsInYAxis ? "含目标视野" : "仅K线视野")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(fitTargetsInYAxis ? IcePalette.sky : IcePalette.inkSecondary)
                                .padding(.horizontal, 8.5)
                                .frame(minHeight: 27)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(fitTargetsInYAxis ? IceHue.sky.pillFill : IcePalette.subSurface)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollIndicators(.hidden)

            if viewport.isModified(from: selectedInterval, defaultFutureSlots: defaultFutureSlotsForCurrentData) {
                Button {
                    withAnimation(IceSpring.crisp) {
                        viewport = ChartViewport.initial(
                            totalCount: history.bars.count,
                            interval: selectedInterval,
                            futureSlots: defaultFutureSlotsForCurrentData
                        )
                        selectedVisibleIndex = nil
                    }
                    zoomHapticToken += 1
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 9.5, weight: .bold))
                        Text("复原")
                            .font(.caption2.weight(.bold))
                    }
                    .foregroundStyle(IcePalette.sky)
                    .padding(.horizontal, 8.5)
                    .frame(minHeight: 27)
                    .background(IceHue.sky.pillFill, in: Capsule(style: .continuous))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(IceHue.sky.pillBorder, lineWidth: 0.7)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chart_zoom_reset")
            } else if viewport.canPanHorizontally {
                Text("拖移 · 缩放")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(IcePalette.inkTertiary)
                    .fixedSize()
            }
        }
        .padding(.horizontal, 16)
    }

    // MARK: - 3. Main Indicator Live Legend HUD

    private func mainIndicatorLegendRow(index: Int, bars: [OHLCBar], ind: TechnicalIndicatorSeries) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                if selectedVisibleIndex != nil, bars.indices.contains(index) {
                    let b = bars[index]
                    legendTag("日期", selectedInterval.axisDateLabel(for: b.date), IcePalette.inkSecondary)
                    legendTag("开", formatPrice(b.open), IcePalette.ink)
                    legendTag("高", formatPrice(b.high), IcePalette.sage)
                    legendTag("低", formatPrice(b.low), IcePalette.coral)
                    legendTag("收", formatPrice(b.close), b.isGain ? IcePalette.sage : IcePalette.coral)
                }

                switch mainOverlay {
                case .none:
                    if selectedVisibleIndex == nil, let last = bars.last {
                        legendTag("最新", formatPrice(last.close), IcePalette.ink)
                        if let hiIdx = periodHighIndex {
                            legendTag("高", formatPrice(bars[hiIdx].high), IcePalette.sage)
                        }
                        if let loIdx = periodLowIndex {
                            legendTag("低", formatPrice(bars[loIdx].low), IcePalette.coral)
                        }
                    }
                case .ma:
                    let hasMA = safeAt(ind.ma5, index) != nil || safeAt(ind.ma10, index) != nil
                    if let v = safeAt(ind.ma5, index) { legendTag("MA5", formatPrice(v), IcePalette.amber) }
                    if let v = safeAt(ind.ma10, index) { legendTag("MA10", formatPrice(v), IcePalette.sky) }
                    if let v = safeAt(ind.ma20, index) { legendTag("MA20", formatPrice(v), IcePalette.indigo) }
                    if let v = safeAt(ind.ma60, index) { legendTag("MA60", formatPrice(v), IcePalette.wisteria) }
                    if !hasMA && selectedVisibleIndex == nil {
                        Text("\(selectedInterval.shortTitle)样本较少，均线需 ≥5 根")
                            .font(.system(size: 10))
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                case .ema:
                    if let v = safeAt(ind.ema12, index) { legendTag("EMA12", formatPrice(v), IcePalette.sky) }
                    if let v = safeAt(ind.ema26, index) { legendTag("EMA26", formatPrice(v), IcePalette.amber) }
                case .boll:
                    if let v = safeAt(ind.bollUpper, index) { legendTag("UP", formatPrice(v), IcePalette.amber) }
                    if let v = safeAt(ind.bollMid, index) { legendTag("MID", formatPrice(v), IcePalette.sky) }
                    if let v = safeAt(ind.bollLower, index) { legendTag("DN", formatPrice(v), IcePalette.wisteria) }
                    if safeAt(ind.bollMid, index) == nil && selectedVisibleIndex == nil {
                        Text("\(selectedInterval.shortTitle)样本不足 20 根，暂不绘制布林带")
                            .font(.system(size: 10))
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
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

    // MARK: - 4. Main Candlestick / Line Chart + Pinch-to-Zoom + Pan + Crosshair

    private func mainChartView(
        bars: [OHLCBar],
        ind: TechnicalIndicatorSeries,
        domain: ClosedRange<Double>,
        clusters: [AnalystTargetCluster]
    ) -> some View {
        let indexByDate = Dictionary(bars.enumerated().map { ($0.element.date, $0.offset) }, uniquingKeysWith: { _, last in last })
        let span = max(domain.upperBound - domain.lowerBound, 0.01)
        let dojiHalfBody = span * 0.0032
        let halfW = candleHalfWidth(for: bars.count)
        let xDom = xDomain(for: bars.count)
        let latestPrice = currentPrice ?? history.bars.last?.close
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
                        .foregroundStyle(IceHue.sky.mark.opacity(0.085))
                    }
                }
                lineOverlaySeries(ind.bollUpper, name: "BOLL-UP", color: IceHue.amber.mark, width: 1.1)
                lineOverlaySeries(ind.bollMid, name: "BOLL-MID", color: IceHue.sky.mark, width: 1.1, dashed: true)
                lineOverlaySeries(ind.bollLower, name: "BOLL-DN", color: IceHue.wisteria.mark, width: 1.1)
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
                    .lineStyle(StrokeStyle(lineWidth: bars.count > 130 ? 0.85 : 1.15))

                    RectangleMark(
                        xStart: .value("左", xVal - halfW),
                        xEnd: .value("右", xVal + halfW),
                        yStart: .value("体底", drawLow),
                        yEnd: .value("体顶", drawHigh)
                    )
                    .foregroundStyle(color)
                    .cornerRadius(bars.count > 120 ? 0.5 : 1.2)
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

            // MA / EMA 均线叠加（高明度鲜亮图表描边）
            if mainOverlay == .ma {
                lineOverlaySeries(ind.ma5, name: "MA5", color: IceHue.amber.mark, width: 1.25)
                lineOverlaySeries(ind.ma10, name: "MA10", color: IceHue.sky.mark, width: 1.25)
                lineOverlaySeries(ind.ma20, name: "MA20", color: IceHue.indigo.mark, width: 1.25)
                lineOverlaySeries(ind.ma60, name: "MA60", color: IceHue.wisteria.mark, width: 1.2)
            } else if mainOverlay == .ema {
                lineOverlaySeries(ind.ema12, name: "EMA12", color: IceHue.sky.mark, width: 1.35)
                lineOverlaySeries(ind.ema26, name: "EMA26", color: IceHue.amber.mark, width: 1.35)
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
                            .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 3))
                    }
            }
            if let loIdx, bars.indices.contains(loIdx) {
                PointMark(x: .value("日", Double(loIdx)), y: .value("低点", bars[loIdx].low))
                    .symbolSize(0)
                    .annotation(position: .bottom, alignment: loIdx > bars.count / 2 ? .trailing : .leading, spacing: 3) {
                        Text("低 \(formatPrice(bars[loIdx].low))")
                            .font(.system(size: 9.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkSecondary)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 3))
                    }
            }

            // 右侧投行目标价 12M 预测光锥与虚线射影（位于最新 K 线右侧空白投影区）
            if showTargetMarkers,
               viewport.rightOffset == 0,
               viewport.futureSlots >= 3,
               let tp = targetSummary,
               let latestClose = latestPrice ?? bars.last?.close,
               !bars.isEmpty {
                let startX = Double(bars.count - 1)
                let endX = Double(totalXSlots(for: bars.count) - 1)
                let clampedLow = min(max(tp.low, domain.lowerBound), domain.upperBound)
                let clampedHigh = min(max(tp.high, domain.lowerBound), domain.upperBound)
                let clampedMed = min(max(tp.median, domain.lowerBound), domain.upperBound)
                let clampedClose = min(max(latestClose, domain.lowerBound), domain.upperBound)

                // Soft translucent institutional target fan from latest close out to [low...high]
                AreaMark(
                    x: .value("投影", startX),
                    yStart: .value("下沿", clampedClose),
                    yEnd: .value("上沿", clampedClose)
                )
                .foregroundStyle(
                    LinearGradient(
                        colors: [IceHue.indigo.mark.opacity(0.06), IceHue.indigo.mark.opacity(0.18)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                AreaMark(
                    x: .value("投影", endX),
                    yStart: .value("下沿", clampedLow),
                    yEnd: .value("上沿", clampedHigh)
                )
                .foregroundStyle(
                    LinearGradient(
                        colors: [IceHue.indigo.mark.opacity(0.06), IceHue.indigo.mark.opacity(0.18)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

                // Dotted median projection ray (latest close -> median target)
                LineMark(
                    x: .value("投影", startX),
                    y: .value("中位射影", clampedClose),
                    series: .value("线", "TP-MED")
                )
                .foregroundStyle(IceHue.indigo.mark.opacity(0.85))
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                LineMark(
                    x: .value("投影", endX),
                    y: .value("中位射影", clampedMed),
                    series: .value("线", "TP-MED")
                )
                .foregroundStyle(IceHue.indigo.mark.opacity(0.85))
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))

                // Subtle ceiling & floor projection dashes
                if tp.high > tp.low + 0.01 {
                    LineMark(x: .value("投影", startX), y: .value("高射影", clampedClose), series: .value("线", "TP-HI"))
                        .foregroundStyle(IceHue.jade.mark.opacity(0.45))
                        .lineStyle(StrokeStyle(lineWidth: 1.0, dash: [3, 3]))
                    LineMark(x: .value("投影", endX), y: .value("高射影", clampedHigh), series: .value("线", "TP-HI"))
                        .foregroundStyle(IceHue.jade.mark.opacity(0.45))
                        .lineStyle(StrokeStyle(lineWidth: 1.0, dash: [3, 3]))

                    LineMark(x: .value("投影", startX), y: .value("低射影", clampedClose), series: .value("线", "TP-LO"))
                        .foregroundStyle(IcePalette.inkTertiary.opacity(0.42))
                        .lineStyle(StrokeStyle(lineWidth: 1.0, dash: [3, 3]))
                    LineMark(x: .value("投影", endX), y: .value("低射影", clampedLow), series: .value("线", "TP-LO"))
                        .foregroundStyle(IcePalette.inkTertiary.opacity(0.42))
                        .lineStyle(StrokeStyle(lineWidth: 1.0, dash: [3, 3]))
                }

                // Vertical subtle divider marking "今日" boundary between candles and right target zone
                RuleMark(x: .value("今日界", startX + 0.5))
                    .foregroundStyle(IceHue.indigo.mark.opacity(0.22))
                    .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
            }

            // 当前价虚线 + 右侧实时价签（仅在视野包含最新价时显现）
            if viewport.rightOffset == 0, let latestPrice, domain.contains(latestPrice) {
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

            // 当前选中的投行目标价水平虚线
            if let cluster = activeCluster, cluster.placement == .inChart {
                let targetPrice = cluster.items.indices.contains(activeBankIndexInPopover)
                    ? cluster.items[activeBankIndexInPopover].tp
                    : cluster.representativePrice
                if domain.contains(targetPrice) {
                    RuleMark(y: .value("投行目标", targetPrice))
                        .foregroundStyle(IceHue.indigo.mark.opacity(0.75))
                        .lineStyle(StrokeStyle(lineWidth: 1.1, dash: [4, 3]))
                }
            }

            // 期权异动打点
            ForEach(eventMarkers.filter { $0.kind == .optionSurge }) { m in
                if let idx = indexByDate[m.date] {
                    PointMark(x: .value("日", Double(idx)), y: .value("事件", m.price))
                        .foregroundStyle(IceHue.sky.mark)
                        .symbolSize(26)
                }
            }

            // 十字准星（点击定位或长按拖动）
            if let sel = selectedVisibleIndex, bars.indices.contains(sel) {
                RuleMark(x: .value("选中日", Double(sel)))
                    .foregroundStyle(IcePalette.ink.opacity(0.42))
                    .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
                RuleMark(y: .value("选中价", bars[sel].close))
                    .foregroundStyle(IcePalette.ink.opacity(0.30))
                    .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                PointMark(x: .value("选中日", Double(sel)), y: .value("选中价", bars[sel].close))
                    .foregroundStyle(IcePalette.ink)
                    .symbolSize(34)
            }
        }
        .chartXScale(domain: xDom)
        .chartYScale(domain: domain)
        .chartXAxis {
            AxisMarks(values: xTicks) { mark in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
                    .foregroundStyle(IcePalette.hairline.opacity(0.75))
                AxisValueLabel {
                    if let d = mark.as(Double.self) {
                        let i = Int(d.rounded())
                        if bars.indices.contains(i) {
                            Text(selectedInterval.axisDateLabel(for: bars[i].date))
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
            GeometryReader { geo in
                ZStack {
                    if let plotAnchor = proxy.plotFrame {
                        let plotRect = geo[plotAnchor]

                        // 原生 UIKit 120Hz 手势层（严格锁定横向拖拽不抢外层 ScrollView，支持直拖平移至未来留白区、双指缩放、长按查价、双击复原）
                        KLineGestureOverlay(
                            onPanBegan: {
                                panAnchorViewport = viewport
                                selectedVisibleIndex = nil
                            },
                            onPanChanged: { dx in
                                guard let base = panAnchorViewport else { return }
                                let slots = max(totalXSlots(for: bars.count), 1)
                                let pxPerSlot = max(4.0, plotRect.width / CGFloat(slots))
                                let barDelta = Int((dx / pxPerSlot).rounded())
                                let next = base.panned(barDelta: barDelta, allowFutureProjection: true)
                                if next != viewport {
                                    viewport = next
                                }
                            },
                            onPanEnded: {
                                panAnchorViewport = nil
                            },
                            onPinchBegan: {
                                pinchAnchorViewport = viewport
                                selectedVisibleIndex = nil
                            },
                            onPinchChanged: { scale in
                                guard viewport.canZoom, let base = pinchAnchorViewport else { return }
                                let next = base.zoomed(scale: Double(scale), interval: selectedInterval)
                                if next != viewport {
                                    viewport = next
                                }
                            },
                            onPinchEnded: {
                                pinchAnchorViewport = nil
                                zoomHapticToken += 1
                            },
                            onTapAtX: { locX in
                                guard !bars.isEmpty else { return }
                                guard let xVal: Double = proxy.value(atX: locX) else { return }
                                let idx = min(max(0, Int(xVal.rounded())), bars.count - 1)
                                selectedVisibleIndex = (selectedVisibleIndex == idx) ? nil : idx
                            },
                            onDoubleTap: {
                                withAnimation(IceSpring.crisp) {
                                    viewport = ChartViewport.initial(
                                        totalCount: history.bars.count,
                                        interval: selectedInterval,
                                        futureSlots: defaultFutureSlotsForCurrentData
                                    )
                                    selectedVisibleIndex = nil
                                }
                                zoomHapticToken += 1
                            },
                            onLongPressAtX: { locX in
                                guard !bars.isEmpty else { return }
                                if let xVal: Double = proxy.value(atX: locX) {
                                    selectedVisibleIndex = min(max(0, Int(xVal.rounded())), bars.count - 1)
                                }
                            }
                        )
                        .frame(width: plotRect.width, height: plotRect.height)
                        .position(x: plotRect.midX, y: plotRect.midY)
                        .onAppear {
                            if plotRect.width > 40 { plotWidth = plotRect.width }
                        }
                        .onChange(of: plotRect.width) { _, w in
                            if w > 40 { plotWidth = w }
                        }

                        // 右侧投影区中位目标价光徽（当处于右侧投影留白区且存在目标价时显示）
                        if showTargetMarkers,
                           viewport.rightOffset == 0,
                           viewport.futureSlots >= 5,
                           let tp = targetSummary,
                           let latestClose = latestPrice ?? bars.last?.close,
                           let deltaPct = TargetPriceGeometry.impliedDeltaPct(target: tp.median, current: latestClose),
                           let medY = proxy.position(forY: min(max(tp.median, domain.lowerBound), domain.upperBound)),
                           let firstCluster = clusters.first(where: { $0.placement == .inChart }) ?? clusters.first {
                            let badgeY = min(max(plotRect.minY + 18, plotRect.minY + medY), plotRect.maxY - 18)
                            let futureStartX = proxy.position(forX: Double(max(0, bars.count - 1))) ?? (plotRect.width * 0.72)
                            let badgeX = plotRect.minX + min(plotRect.width - 54, max(futureStartX + 48, (futureStartX + plotRect.width) * 0.5))
                            Button {
                                activeBankIndexInPopover = 0
                                activeCluster = firstCluster
                            } label: {
                                VStack(spacing: 1) {
                                    Text("中位 \(formatPrice(tp.median))")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .monospacedDigit()
                                    Text(IceFormat.signedPercent(deltaPct, digits: 1))
                                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7.5)
                                .padding(.vertical, 4)
                                .background(IceHue.indigo.solidPillGradient, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .shadow(color: IceHue.indigo.mark.opacity(0.28), radius: 5, x: 0, y: 2)
                            }
                            .buttonStyle(.plain)
                            .position(x: badgeX, y: badgeY)
                        }

                        // 右侧投行目标价锚点（置于交互层之上，保证点击必弹详情）
                        if !clusters.isEmpty {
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
        }
        .transaction { $0.animation = nil }
        .frame(height: 242)
        .padding(.horizontal, 8)
        .sensoryFeedback(.selection, trigger: selectedVisibleIndex)
    }

    // MARK: - 5. Interactive History Scroll Rail

    private func historyScrubRail(firstDate: String, lastDate: String) -> some View {
        VStack(spacing: 4) {
            GeometryReader { geo in
                let totalW = max(geo.size.width, 1)
                let thumbW = max(28, totalW * CGFloat(viewport.thumbFraction))
                let travel = max(0, totalW - thumbW)
                let offsetX = travel * CGFloat(viewport.scrollFraction)

                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(IcePalette.subSurface)
                        .frame(height: 4.5)
                    Capsule(style: .continuous)
                        .fill(IceHue.sky.toneGradient)
                        .frame(width: thumbW, height: 4.5)
                        .offset(x: offsetX)
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { val in
                            let frac = travel > 0 ? Double((val.location.x - thumbW / 2) / travel) : 1.0
                            let next = viewport.positioned(scrollFraction: frac)
                            if next != viewport {
                                selectedVisibleIndex = nil
                                viewport = next
                            }
                        }
                )
            }
            .frame(height: 16)

            HStack {
                Text("\(firstDate) — \(lastDate)")
                    .font(.system(size: 10, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.inkTertiary)
                Spacer()
                Text("\(viewport.visibleCount)/\(viewport.totalCount) 根")
                    .font(.system(size: 10, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.inkTertiary)
            }
        }
        .padding(.horizontal, 16)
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
                        .fill(isSelected ? IceHue.indigo.solidDeep : IceHue.indigo.mark)
                        .frame(width: cluster.items.count > 1 ? 18 : 13, height: cluster.items.count > 1 ? 18 : 13)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white, lineWidth: 2)
                        )
                        .shadow(color: IceHue.indigo.mark.opacity(0.32), radius: 3, y: 1)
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
                        .fill(isSelected ? IcePalette.ink : IceHue.indigo.solidDeep)
                        .shadow(color: IceHue.indigo.mark.opacity(0.24), radius: 3, y: 1)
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

    // MARK: - 6. Multi-Select Sub-Indicator Toggle Strip (自由多选叠展)

    private func subIndicatorSelectorStrip(resolvedSubs: [SubChartIndicator]) -> some View {
        HStack(spacing: 6) {
            HStack(spacing: 5) {
                ForEach(availableSubIndicators) { mode in
                    let sel = resolvedSubs.contains(mode)
                    Button {
                        withAnimation(reduceMotion || IceSpring.forceStaticMotion ? nil : IceSpring.crisp) {
                            activeSubIndicators = SubChartSelection.toggle(
                                mode,
                                in: activeSubIndicators,
                                available: availableSubIndicators
                            )
                        }
                    } label: {
                        HStack(spacing: 4) {
                            if sel {
                                Circle()
                                    .fill(IceHue.sky.mark)
                                    .frame(width: 5, height: 5)
                            }
                            Text(mode.rawValue)
                                .font(.caption2.weight(sel ? .bold : .medium))
                        }
                        .foregroundStyle(sel ? IcePalette.sky : IcePalette.inkSecondary)
                        .padding(.horizontal, 9.5)
                        .frame(minHeight: 28)
                        .background(
                            Capsule(style: .continuous)
                                .fill(sel ? IceHue.sky.pillFill : IcePalette.subSurface)
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(sel ? IceHue.sky.pillBorder : IcePalette.hairline, lineWidth: 0.7)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(sel ? .isSelected : [])
                    .accessibilityIdentifier("sub_indicator_\(mode.rawValue)")
                }
            }

            Spacer(minLength: 4)

            Text(
                resolvedSubs.isEmpty
                    ? "点选副图"
                    : (resolvedSubs.count == 1 ? "可多选叠加" : "已叠 \(resolvedSubs.count) 副图")
            )
            .font(.system(size: 10.5, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(resolvedSubs.count >= 2 ? IcePalette.sky : IcePalette.inkTertiary)
            .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.top, 2)
        .sensoryFeedback(.selection, trigger: resolvedSubs)
    }

    // MARK: - 7. Individual Stacked Sub-Chart HUD & Synchronized Canvas

    private func subIndicatorLegendLine(mode: SubChartIndicator, bars: [OHLCBar], ind: TechnicalIndicatorSeries) -> some View {
        let idx = activeIndex ?? max(0, bars.count - 1)
        return ScrollView(.horizontal) {
            HStack(spacing: 9) {
                Text(mode.rawValue)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(IcePalette.ink)

                switch mode {
                case .volume:
                    if bars.indices.contains(idx) {
                        legendTag("量", formatVolume(bars[idx].volume), IcePalette.inkSecondary)
                    }
                    if let m5 = safeAt(ind.volMa5, idx) {
                        legendTag("MA5", formatVolume(m5), IcePalette.amber)
                    }
                    if let m10 = safeAt(ind.volMa10, idx) {
                        legendTag("MA10", formatVolume(m10), IcePalette.sky)
                    }
                case .macd:
                    if let d = safeAt(ind.macdDif, idx) { legendTag("DIF", String(format: "%.2f", d), IcePalette.sky) }
                    if let s = safeAt(ind.macdDea, idx) { legendTag("DEA", String(format: "%.2f", s), IcePalette.amber) }
                    if let h = safeAt(ind.macdHist, idx) { legendTag("柱", String(format: "%+.2f", h), h >= 0 ? IcePalette.sage : IcePalette.coral) }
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
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        .frame(height: 15)
    }

    private func subSeriesHasEnoughPoints(mode: SubChartIndicator, ind: TechnicalIndicatorSeries, barCount: Int) -> Bool {
        switch mode {
        case .volume: return barCount >= 1
        case .macd: return ind.macdDif.compactMap { $0 }.count >= 2
        case .rsi: return ind.rsi6.compactMap { $0 }.count >= 2
        case .kdj: return ind.kdjK.compactMap { $0 }.count >= 2
        }
    }

    @ViewBuilder
    private func subChartCanvas(
        mode: SubChartIndicator,
        bars: [OHLCBar],
        ind: TechnicalIndicatorSeries,
        paneHeight: CGFloat
    ) -> some View {
        let xDom = xDomain(for: bars.count)
        let barHalfW = candleHalfWidth(for: bars.count) * 0.92
        let hasPoints = subSeriesHasEnoughPoints(mode: mode, ind: ind, barCount: bars.count)

        Group {
            if !hasPoints {
                Text("\(selectedInterval.shortTitle)仅 \(bars.count) 根，切至日K / 周K 查看 \(mode.rawValue) 曲线")
                    .font(.caption2)
                    .foregroundStyle(IcePalette.inkTertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
            switch mode {
            case .volume:
                let maxVol = max(bars.map(\.volume).max() ?? 1, 1)
                Chart {
                    ForEach(bars.indices, id: \.self) { idx in
                        let bar = bars[idx]
                        let isSel = selectedVisibleIndex == idx
                        let c = bar.isGain ? IcePalette.gainMark : IcePalette.lossMark
                        RectangleMark(
                            xStart: .value("左", Double(idx) - barHalfW),
                            xEnd: .value("右", Double(idx) + barHalfW),
                            yStart: .value("底", 0.0),
                            yEnd: .value("量", bar.volume)
                        )
                        .foregroundStyle(isSel ? IcePalette.ink : c.opacity(0.68))
                        .cornerRadius(0.9)
                    }
                    lineOverlaySeries(ind.volMa5, name: "VMA5", color: IceHue.amber.mark, width: 1.05)
                    lineOverlaySeries(ind.volMa10, name: "VMA10", color: IceHue.sky.mark, width: 1.05)
                    if let sel = selectedVisibleIndex, bars.indices.contains(sel) {
                        RuleMark(x: .value("选中", Double(sel)))
                            .foregroundStyle(IcePalette.ink.opacity(0.4))
                            .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
                    }
                }
                .chartXScale(domain: xDom)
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
                    lineOverlaySeries(ind.macdDif, name: "DIF", color: IceHue.sky.mark, width: 1.25)
                    lineOverlaySeries(ind.macdDea, name: "DEA", color: IceHue.amber.mark, width: 1.25)
                    if let sel = selectedVisibleIndex, bars.indices.contains(sel) {
                        RuleMark(x: .value("选中", Double(sel)))
                            .foregroundStyle(IcePalette.ink.opacity(0.4))
                            .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
                    }
                }
                .chartXScale(domain: xDom)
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

            case .rsi:
                Chart {
                    RuleMark(y: .value("超买", 70.0))
                        .foregroundStyle(IceHue.crimson.mark.opacity(0.38))
                        .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                    RuleMark(y: .value("超卖", 30.0))
                        .foregroundStyle(IceHue.jade.mark.opacity(0.38))
                        .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                    lineOverlaySeries(ind.rsi6, name: "RSI6", color: IceHue.amber.mark, width: 1.25)
                    lineOverlaySeries(ind.rsi12, name: "RSI12", color: IceHue.sky.mark, width: 1.25)
                    lineOverlaySeries(ind.rsi24, name: "RSI24", color: IceHue.wisteria.mark, width: 1.15)
                    if let sel = selectedVisibleIndex, bars.indices.contains(sel) {
                        RuleMark(x: .value("选中", Double(sel)))
                            .foregroundStyle(IcePalette.ink.opacity(0.4))
                            .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
                    }
                }
                .chartXScale(domain: xDom)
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

            case .kdj:
                let allKdj = (ind.kdjK + ind.kdjD + ind.kdjJ).compactMap { $0 }
                let lo = min(0, (allKdj.min() ?? 0) - 5)
                let hi = max(100, (allKdj.max() ?? 100) + 5)
                Chart {
                    RuleMark(y: .value("80", 80.0))
                        .foregroundStyle(IceHue.crimson.mark.opacity(0.38))
                        .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                    RuleMark(y: .value("20", 20.0))
                        .foregroundStyle(IceHue.jade.mark.opacity(0.38))
                        .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
                    lineOverlaySeries(ind.kdjK, name: "K", color: IceHue.sky.mark, width: 1.25)
                    lineOverlaySeries(ind.kdjD, name: "D", color: IceHue.amber.mark, width: 1.25)
                    lineOverlaySeries(ind.kdjJ, name: "J", color: IceHue.wisteria.mark, width: 1.2)
                    if let sel = selectedVisibleIndex, bars.indices.contains(sel) {
                        RuleMark(x: .value("选中", Double(sel)))
                            .foregroundStyle(IcePalette.ink.opacity(0.4))
                            .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
                    }
                }
                .chartXScale(domain: xDom)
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
            }
            }
        }
        .transaction { $0.animation = nil }
        .frame(height: paneHeight)
        .padding(.horizontal, 8)
        .simultaneousGesture(
            MagnifyGesture()
                .onChanged { value in
                    guard viewport.canZoom else { return }
                    if pinchAnchorViewport == nil {
                        pinchAnchorViewport = viewport
                        selectedVisibleIndex = nil
                    }
                    guard let base = pinchAnchorViewport else { return }
                    let next = base.zoomed(scale: Double(value.magnification), interval: selectedInterval)
                    if next != viewport { viewport = next }
                }
                .onEnded { _ in
                    pinchAnchorViewport = nil
                    zoomHapticToken += 1
                }
        )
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
        .padding(16)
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

// MARK: - Native UIKit 120Hz K-Line Gesture Overlay (Zero Conflict with Vertical ScrollView)

private struct KLineGestureOverlay: UIViewRepresentable {
    let onPanBegan: () -> Void
    let onPanChanged: (CGFloat) -> Void
    let onPanEnded: () -> Void
    let onPinchBegan: () -> Void
    let onPinchChanged: (CGFloat) -> Void
    let onPinchEnded: () -> Void
    let onTapAtX: (CGFloat) -> Void
    let onDoubleTap: () -> Void
    let onLongPressAtX: (CGFloat) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isMultipleTouchEnabled = true

        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        view.addGestureRecognizer(pan)

        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePinch(_:)))
        pinch.delegate = context.coordinator
        view.addGestureRecognizer(pinch)

        let longPress = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleLongPress(_:)))
        longPress.minimumPressDuration = 0.22
        longPress.delegate = context.coordinator
        view.addGestureRecognizer(longPress)

        let doubleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        view.addGestureRecognizer(doubleTap)

        let singleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleSingleTap(_:)))
        singleTap.numberOfTapsRequired = 1
        singleTap.require(toFail: doubleTap)
        view.addGestureRecognizer(singleTap)

        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: KLineGestureOverlay

        init(parent: KLineGestureOverlay) {
            self.parent = parent
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            if let pan = gestureRecognizer as? UIPanGestureRecognizer, let view = pan.view {
                let vel = pan.velocity(in: view)
                // Claim horizontal pan exclusively; yield vertical swipes seamlessly to outer ScrollView
                return abs(vel.x) > abs(vel.y) * 1.05
            }
            return true
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            false
        }

        @objc func handlePan(_ gr: UIPanGestureRecognizer) {
            guard let view = gr.view else { return }
            switch gr.state {
            case .began:
                parent.onPanBegan()
            case .changed:
                parent.onPanChanged(gr.translation(in: view).x)
            case .ended, .cancelled, .failed:
                parent.onPanEnded()
            default:
                break
            }
        }

        @objc func handlePinch(_ gr: UIPinchGestureRecognizer) {
            switch gr.state {
            case .began:
                parent.onPinchBegan()
            case .changed:
                parent.onPinchChanged(gr.scale)
            case .ended, .cancelled, .failed:
                parent.onPinchEnded()
            default:
                break
            }
        }

        @objc func handleLongPress(_ gr: UILongPressGestureRecognizer) {
            guard let view = gr.view else { return }
            switch gr.state {
            case .began, .changed:
                parent.onLongPressAtX(gr.location(in: view).x)
            default:
                break
            }
        }

        @objc func handleSingleTap(_ gr: UITapGestureRecognizer) {
            guard let view = gr.view else { return }
            parent.onTapAtX(gr.location(in: view).x)
        }

        @objc func handleDoubleTap(_ gr: UITapGestureRecognizer) {
            parent.onDoubleTap()
        }
    }
}
