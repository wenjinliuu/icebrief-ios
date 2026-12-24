import Foundation

// MARK: - Main & Sub Chart Technical Indicator Modes

public enum MainOverlayIndicator: String, CaseIterable, Identifiable, Sendable {
    case none = "主图"
    case ma = "MA"
    case ema = "EMA"
    case boll = "BOLL"

    public var id: String { rawValue }

    /// Selectable overlay chips shown above the chart (tapping an active chip toggles back to `.none`).
    public static var toggleableCases: [MainOverlayIndicator] {
        [.ma, .ema, .boll]
    }
}

public enum SubChartIndicator: String, CaseIterable, Identifiable, Sendable {
    case volume = "VOL"
    case macd = "MACD"
    case rsi = "RSI"
    case kdj = "KDJ"

    public var id: String { rawValue }
}

/// Brokerage-standard K-line aggregation intervals (`日K / 周K / 月K / 年K`).
public enum KLineInterval: String, CaseIterable, Identifiable, Sendable {
    case daily = "daily"
    case weekly = "weekly"
    case monthly = "monthly"
    case yearly = "yearly"

    public var id: String { rawValue }

    public var localizationKey: String {
        switch self {
        case .daily: return "kline.daily"
        case .weekly: return "kline.weekly"
        case .monthly: return "kline.monthly"
        case .yearly: return "kline.yearly"
        }
    }

    public var shortTitle: String {
        switch self {
        case .daily: return "日K"
        case .weekly: return "周K"
        case .monthly: return "月K"
        case .yearly: return "年K"
        }
    }

    public var defaultVisibleBars: Int {
        switch self {
        case .daily: return 60
        case .weekly: return 52
        case .monthly: return 36
        case .yearly: return 12
        }
    }

    public var minVisibleBars: Int {
        switch self {
        case .daily: return 14
        case .weekly: return 10
        case .monthly: return 6
        case .yearly: return 2
        }
    }

    public var maxVisibleBars: Int {
        switch self {
        case .daily: return 220
        case .weekly: return 160
        case .monthly: return 120
        case .yearly: return 30
        }
    }

    public func axisDateLabel(for isoDate: String) -> String {
        switch self {
        case .daily, .weekly:
            return isoDate.count >= 5 ? String(isoDate.suffix(5)) : isoDate
        case .monthly:
            guard isoDate.count >= 7 else { return isoDate }
            let start = isoDate.index(isoDate.startIndex, offsetBy: 2)
            let end = isoDate.index(isoDate.startIndex, offsetBy: 7)
            return String(isoDate[start..<end])
        case .yearly:
            return isoDate.count >= 4 ? String(isoDate.prefix(4)) : isoDate
        }
    }
}

/// Pure, deterministic aggregator converting daily OHLCV bars into Daily / Weekly / Monthly / Yearly candles.
public enum OHLCAggregator {
    private static let utcCalendar: Calendar = {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return cal
    }()

    public static func aggregate(_ dailyBars: [OHLCBar], interval: KLineInterval) -> [OHLCBar] {
        guard !dailyBars.isEmpty else { return [] }
        let sorted: [OHLCBar]
        if zip(dailyBars, dailyBars.dropFirst()).allSatisfy({ $0.date <= $1.date }) {
            sorted = dailyBars
        } else {
            sorted = dailyBars.sorted { $0.date < $1.date }
        }
        if interval == .daily { return sorted }

        var buckets: [OHLCBar] = []
        var currentKey: String?
        var open = 0.0
        var high = -Double.greatestFiniteMagnitude
        var low = Double.greatestFiniteMagnitude
        var close = 0.0
        var volume = 0.0
        var lastDate = ""

        func flush() {
            guard currentKey != nil else { return }
            buckets.append(OHLCBar(date: lastDate, open: open, high: high, low: low, close: close, volume: volume))
        }

        for bar in sorted {
            let key = bucketKey(for: bar.date, interval: interval)
            if key != currentKey {
                flush()
                currentKey = key
                open = bar.open
                high = bar.high
                low = bar.low
                close = bar.close
                volume = bar.volume
                lastDate = bar.date
            } else {
                high = max(high, bar.high)
                low = min(low, bar.low)
                close = bar.close
                volume += bar.volume
                lastDate = bar.date
            }
        }
        flush()
        return buckets
    }

    private static func bucketKey(for isoDate: String, interval: KLineInterval) -> String {
        switch interval {
        case .daily:
            return isoDate
        case .monthly:
            return String(isoDate.prefix(7))
        case .yearly:
            return String(isoDate.prefix(4))
        case .weekly:
            let parts = isoDate.prefix(10).split(separator: "-")
            guard parts.count == 3,
                  let y = Int(parts[0]),
                  let m = Int(parts[1]),
                  let d = Int(parts[2]) else {
                return isoDate
            }
            var comps = DateComponents()
            comps.year = y
            comps.month = m
            comps.day = d
            comps.hour = 12
            guard let dt = utcCalendar.date(from: comps) else { return isoDate }
            let isoYear = utcCalendar.component(.yearForWeekOfYear, from: dt)
            let isoWeek = utcCalendar.component(.weekOfYear, from: dt)
            return String(format: "%04d-W%02d", isoYear, isoWeek)
        }
    }
}

/// Interactive K-line viewport state supporting two-finger pinch-to-zoom, direct horizontal panning across history,
/// and right-side future projection space (`futureSlots`) so the latest candle can rest in the center/left with
/// room on the right for institutional target price projections.
public struct ChartViewport: Equatable, Sendable {
    public let totalCount: Int
    public let visibleCount: Int
    /// Number of bars hidden to the right of the viewport (`0` = anchored to latest bar).
    public let rightOffset: Int
    /// Number of open future slots to the right of the latest bar when `rightOffset == 0`.
    public let futureSlots: Int

    public init(totalCount: Int, visibleCount: Int, rightOffset: Int = 0, futureSlots: Int = 0) {
        let safeTotal = max(0, totalCount)
        self.totalCount = safeTotal
        if safeTotal == 0 {
            self.visibleCount = 0
            self.rightOffset = 0
            self.futureSlots = 0
        } else {
            let clampedVisible = min(max(1, visibleCount), safeTotal)
            self.visibleCount = clampedVisible
            let maxOff = max(0, safeTotal - clampedVisible)
            let clampedRight = min(max(0, rightOffset), maxOff)
            self.rightOffset = clampedRight
            if clampedRight > 0 {
                self.futureSlots = 0
            } else {
                let maxFuture = ChartViewport.maxFutureSlots(for: clampedVisible)
                self.futureSlots = min(max(0, futureSlots), maxFuture)
            }
        }
    }

    public static func maxFutureSlots(for visibleCount: Int) -> Int {
        guard visibleCount > 2 else { return 0 }
        // Up to ~62% right-side future whitespace so latest candle can slide cleanly to left/center
        return max(3, min(visibleCount - 2, Int((Double(visibleCount) * 0.62).rounded())))
    }

    public static func defaultFutureSlots(for visibleCount: Int, hasAnalystTargets: Bool) -> Int {
        guard visibleCount >= 6 else { return hasAnalystTargets ? 2 : 1 }
        let ratio = hasAnalystTargets ? 0.30 : 0.16
        return min(maxFutureSlots(for: visibleCount), max(2, Int((Double(visibleCount) * ratio).rounded())))
    }

    public static func initial(totalCount: Int, interval: KLineInterval, futureSlots: Int = 0) -> ChartViewport {
        guard totalCount > 0 else { return ChartViewport(totalCount: 0, visibleCount: 0, rightOffset: 0, futureSlots: 0) }
        let vis = min(totalCount, max(min(totalCount, interval.minVisibleBars), interval.defaultVisibleBars))
        return ChartViewport(totalCount: totalCount, visibleCount: vis, rightOffset: 0, futureSlots: futureSlots)
    }

    public var sliceRange: Range<Int> {
        guard totalCount > 0, visibleCount > 0 else { return 0..<0 }
        if rightOffset == 0 && futureSlots > 0 {
            let barsToShow = max(2, min(totalCount, visibleCount - futureSlots))
            let start = max(0, totalCount - barsToShow)
            return start..<totalCount
        }
        let end = max(visibleCount, totalCount - rightOffset)
        let clampedEnd = min(totalCount, end)
        let start = max(0, clampedEnd - visibleCount)
        return start..<clampedEnd
    }

    public var maxRightOffset: Int {
        max(0, totalCount - visibleCount)
    }

    public var canPan: Bool {
        totalCount > visibleCount
    }

    /// True whenever user can drag horizontally (either into history or sliding latest candle left into future zone).
    public var canPanHorizontally: Bool {
        totalCount > 2
    }

    public var canZoom: Bool {
        totalCount > 2
    }

    public var thumbFraction: Double {
        guard totalCount > 0 else { return 1.0 }
        return min(1.0, max(0.08, Double(visibleCount) / Double(totalCount)))
    }

    /// `0.0` at oldest history, `1.0` at latest bar.
    public var scrollFraction: Double {
        guard maxRightOffset > 0 else { return 1.0 }
        return 1.0 - (Double(rightOffset) / Double(maxRightOffset))
    }

    public func isModified(from interval: KLineInterval, defaultFutureSlots: Int = 0) -> Bool {
        let def = ChartViewport.initial(totalCount: totalCount, interval: interval, futureSlots: defaultFutureSlots)
        return visibleCount != def.visibleCount || rightOffset != def.rightOffset || futureSlots != def.futureSlots
    }

    /// Pinch magnification: `scale > 1` zooms IN (fewer, wider candles); `scale < 1` zooms OUT (more candles).
    public func zoomed(scale: Double, interval: KLineInterval) -> ChartViewport {
        guard totalCount > 0, scale.isFinite, scale > 0.05 else { return self }
        let minVis = min(totalCount, interval.minVisibleBars)
        let maxVis = min(totalCount, max(minVis, interval.maxVisibleBars))
        let targetVisible = Int((Double(visibleCount) / scale).rounded())
        let clampedVisible = min(max(minVis, targetVisible), maxVis)

        if rightOffset == 0 {
            let scaledFuture: Int = {
                guard futureSlots > 0, visibleCount > 0 else { return 0 }
                let ratio = Double(futureSlots) / Double(visibleCount)
                return Int((Double(clampedVisible) * ratio).rounded())
            }()
            return ChartViewport(totalCount: totalCount, visibleCount: clampedVisible, rightOffset: 0, futureSlots: scaledFuture)
        }
        let oldCenterFromRight = Double(rightOffset) + Double(visibleCount) * 0.5
        let newOffset = Int((oldCenterFromRight - Double(clampedVisible) * 0.5).rounded())
        return ChartViewport(totalCount: totalCount, visibleCount: clampedVisible, rightOffset: newOffset, futureSlots: 0)
    }

    /// Continuous horizontal pan across history AND future projection space:
    /// - Positive `barDelta` (finger drags RIGHT): shrinks `futureSlots` then pans backward into older history.
    /// - Negative `barDelta` (finger drags LEFT): advances to latest bar then slides latest candle toward center/left.
    public func panned(barDelta: Int, allowFutureProjection: Bool = false) -> ChartViewport {
        guard allowFutureProjection ? canPanHorizontally : canPan else { return self }
        let effective = rightOffset - futureSlots
        let minEffective = allowFutureProjection ? -ChartViewport.maxFutureSlots(for: visibleCount) : 0
        let maxEffective = maxRightOffset
        let next = min(max(minEffective, effective + barDelta), maxEffective)
        if next >= 0 {
            return ChartViewport(totalCount: totalCount, visibleCount: visibleCount, rightOffset: next, futureSlots: 0)
        }
        return ChartViewport(totalCount: totalCount, visibleCount: visibleCount, rightOffset: 0, futureSlots: -next)
    }

    public func positioned(scrollFraction: Double) -> ChartViewport {
        guard maxRightOffset > 0, scrollFraction.isFinite else { return self }
        let clamped = min(max(scrollFraction, 0.0), 1.0)
        let offset = Int((Double(maxRightOffset) * (1.0 - clamped)).rounded())
        return ChartViewport(totalCount: totalCount, visibleCount: visibleCount, rightOffset: offset, futureSlots: 0)
    }
}

/// Multi-select stackable sub-chart indicator controller (preserves canonical VOL -> MACD -> RSI -> KDJ order).
public enum SubChartSelection {
    public static func toggle(
        _ indicator: SubChartIndicator,
        in current: [SubChartIndicator],
        available: [SubChartIndicator] = SubChartIndicator.allCases
    ) -> [SubChartIndicator] {
        var set = Set(current).intersection(available)
        if set.contains(indicator) {
            set.remove(indicator)
        } else if available.contains(indicator) {
            set.insert(indicator)
        }
        return available.filter { set.contains($0) }
    }

    public static func normalized(
        _ current: [SubChartIndicator],
        available: [SubChartIndicator]
    ) -> [SubChartIndicator] {
        let valid = available.filter { current.contains($0) }
        return valid
    }
}

// MARK: - Technical Indicators Pure-Logic Engine (MA / EMA / BOLL / MACD / RSI / KDJ)

/// Compute once per history update. Scrubbing, zooming, panning and switching overlays reuse the same series.
struct ChartHistory {
    let bars: [OHLCBar]
    let indicators: TechnicalIndicatorSeries

    init(_ bars: [OHLCBar]) {
        self.bars = bars
        indicators = TechnicalIndicatorSeries.compute(bars: bars)
    }

    func window(count: Int) -> ChartWindow {
        let visible = min(max(1, count), bars.count)
        return ChartWindow(bars: Array(bars.suffix(visible)), indicators: indicators.sliced(last: visible))
    }

    func window(range: Range<Int>) -> ChartWindow {
        guard !bars.isEmpty, !range.isEmpty else {
            return ChartWindow(bars: [], indicators: .empty)
        }
        let lower = max(0, min(range.lowerBound, bars.count))
        let upper = max(lower, min(range.upperBound, bars.count))
        guard lower < upper else {
            return ChartWindow(bars: [], indicators: .empty)
        }
        let safeRange = lower..<upper
        return ChartWindow(bars: Array(bars[safeRange]), indicators: indicators.sliced(range: safeRange))
    }
}

struct ChartWindow {
    let bars: [OHLCBar]
    let indicators: TechnicalIndicatorSeries
}

public struct TechnicalIndicatorSeries: Equatable, Sendable {
    public let ma5: [Double?]
    public let ma10: [Double?]
    public let ma20: [Double?]
    public let ma60: [Double?]

    public let ema12: [Double?]
    public let ema26: [Double?]

    public let bollUpper: [Double?]
    public let bollMid: [Double?]
    public let bollLower: [Double?]

    public let macdDif: [Double?]
    public let macdDea: [Double?]
    public let macdHist: [Double?]

    public let rsi6: [Double?]
    public let rsi12: [Double?]
    public let rsi24: [Double?]

    public let kdjK: [Double?]
    public let kdjD: [Double?]
    public let kdjJ: [Double?]

    public let volMa5: [Double?]
    public let volMa10: [Double?]

    public static let empty = TechnicalIndicatorSeries(
        ma5: [], ma10: [], ma20: [], ma60: [],
        ema12: [], ema26: [],
        bollUpper: [], bollMid: [], bollLower: [],
        macdDif: [], macdDea: [], macdHist: [],
        rsi6: [], rsi12: [], rsi24: [],
        kdjK: [], kdjD: [], kdjJ: [],
        volMa5: [], volMa10: []
    )

    public static func compute(bars: [OHLCBar]) -> TechnicalIndicatorSeries {
        guard !bars.isEmpty else { return .empty }
        let closes = bars.map(\.close)
        let volumes = bars.map(\.volume)

        let ma5 = sma(closes, period: 5)
        let ma10 = sma(closes, period: 10)
        let ma20 = sma(closes, period: 20)
        let ma60 = sma(closes, period: 60)

        let ema12 = ema(closes, period: 12)
        let ema26 = ema(closes, period: 26)

        let (bollUpper, bollMid, bollLower) = bollinger(closes, period: 20, k: 2.0)
        let (macdDif, macdDea, macdHist) = macd(ema12: ema12, ema26: ema26, signalPeriod: 9)

        let rsi6 = rsi(closes, period: 6)
        let rsi12 = rsi(closes, period: 12)
        let rsi24 = rsi(closes, period: 24)

        let (kdjK, kdjD, kdjJ) = kdj(bars: bars, period: 9)

        let volMa5 = sma(volumes, period: 5)
        let volMa10 = sma(volumes, period: 10)

        return TechnicalIndicatorSeries(
            ma5: ma5, ma10: ma10, ma20: ma20, ma60: ma60,
            ema12: ema12, ema26: ema26,
            bollUpper: bollUpper, bollMid: bollMid, bollLower: bollLower,
            macdDif: macdDif, macdDea: macdDea, macdHist: macdHist,
            rsi6: rsi6, rsi12: rsi12, rsi24: rsi24,
            kdjK: kdjK, kdjD: kdjD, kdjJ: kdjJ,
            volMa5: volMa5, volMa10: volMa10
        )
    }

    public func sliced(last count: Int) -> TechnicalIndicatorSeries {
        func tail(_ arr: [Double?]) -> [Double?] {
            guard count > 0, arr.count > count else { return arr }
            return Array(arr.suffix(count))
        }
        return TechnicalIndicatorSeries(
            ma5: tail(ma5), ma10: tail(ma10), ma20: tail(ma20), ma60: tail(ma60),
            ema12: tail(ema12), ema26: tail(ema26),
            bollUpper: tail(bollUpper), bollMid: tail(bollMid), bollLower: tail(bollLower),
            macdDif: tail(macdDif), macdDea: tail(macdDea), macdHist: tail(macdHist),
            rsi6: tail(rsi6), rsi12: tail(rsi12), rsi24: tail(rsi24),
            kdjK: tail(kdjK), kdjD: tail(kdjD), kdjJ: tail(kdjJ),
            volMa5: tail(volMa5), volMa10: tail(volMa10)
        )
    }

    public func sliced(range: Range<Int>) -> TechnicalIndicatorSeries {
        func slice(_ arr: [Double?]) -> [Double?] {
            guard !arr.isEmpty else { return [] }
            let lower = max(0, min(range.lowerBound, arr.count))
            let upper = max(lower, min(range.upperBound, arr.count))
            return Array(arr[lower..<upper])
        }
        return TechnicalIndicatorSeries(
            ma5: slice(ma5), ma10: slice(ma10), ma20: slice(ma20), ma60: slice(ma60),
            ema12: slice(ema12), ema26: slice(ema26),
            bollUpper: slice(bollUpper), bollMid: slice(bollMid), bollLower: slice(bollLower),
            macdDif: slice(macdDif), macdDea: slice(macdDea), macdHist: slice(macdHist),
            rsi6: slice(rsi6), rsi12: slice(rsi12), rsi24: slice(rsi24),
            kdjK: slice(kdjK), kdjD: slice(kdjD), kdjJ: slice(kdjJ),
            volMa5: slice(volMa5), volMa10: slice(volMa10)
        )
    }

    // MARK: - Math Primitives

    public static func sma(_ values: [Double], period: Int) -> [Double?] {
        guard period > 0, !values.isEmpty else { return [] }
        var out = Array<Double?>(repeating: nil, count: values.count)
        var sum = 0.0
        for i in values.indices {
            sum += values[i]
            if i >= period {
                sum -= values[i - period]
            }
            if i >= period - 1 {
                let v = sum / Double(period)
                out[i] = v.isFinite ? v : nil
            }
        }
        return out
    }

    public static func ema(_ values: [Double], period: Int) -> [Double?] {
        guard period > 0, !values.isEmpty else { return [] }
        var out = Array<Double?>(repeating: nil, count: values.count)
        let alpha = 2.0 / Double(period + 1)
        var prev = values[0]
        out[0] = prev.isFinite ? prev : nil
        for i in 1..<values.count {
            let next = values[i] * alpha + prev * (1.0 - alpha)
            prev = next
            out[i] = next.isFinite ? next : nil
        }
        return out
    }

    public static func bollinger(_ values: [Double], period: Int = 20, k: Double = 2.0) -> (upper: [Double?], mid: [Double?], lower: [Double?]) {
        guard period > 1, !values.isEmpty else { return ([], [], []) }
        let mid = sma(values, period: period)
        var upper = Array<Double?>(repeating: nil, count: values.count)
        var lower = Array<Double?>(repeating: nil, count: values.count)
        for i in values.indices.dropFirst(period - 1) {
            guard let m = mid[i] else { continue }
            var sqSum = 0.0
            for j in (i - period + 1)...i {
                let diff = values[j] - m
                sqSum += diff * diff
            }
            let sd = sqrt(sqSum / Double(period))
            upper[i] = (m + k * sd).isFinite ? (m + k * sd) : nil
            lower[i] = (m - k * sd).isFinite ? (m - k * sd) : nil
        }
        return (upper, mid, lower)
    }

    public static func macd(
        ema12: [Double?],
        ema26: [Double?],
        signalPeriod: Int = 9
    ) -> (dif: [Double?], dea: [Double?], hist: [Double?]) {
        let count = min(ema12.count, ema26.count)
        guard count > 0 else { return ([], [], []) }
        var dif = Array<Double?>(repeating: nil, count: count)
        var rawDif = Array<Double>(repeating: 0, count: count)
        for i in 0..<count {
            if let a = ema12[i], let b = ema26[i] {
                let d = a - b
                dif[i] = d
                rawDif[i] = d
            }
        }
        let dea = ema(rawDif, period: signalPeriod)
        var hist = Array<Double?>(repeating: nil, count: count)
        for i in 0..<count {
            if let d = dif[i], let s = dea[i] {
                hist[i] = (d - s) * 2.0
            }
        }
        return (dif, dea, hist)
    }

    public static func rsi(_ values: [Double], period: Int) -> [Double?] {
        guard period > 0, values.count > 1 else {
            return Array(repeating: nil, count: values.count)
        }
        var out = Array<Double?>(repeating: nil, count: values.count)
        var avgGain = 0.0
        var avgLoss = 0.0
        for i in 1..<values.count {
            let change = values[i] - values[i - 1]
            let gain = max(change, 0.0)
            let loss = max(-change, 0.0)
            if i <= period {
                avgGain += gain
                avgLoss += loss
                if i == period {
                    avgGain /= Double(period)
                    avgLoss /= Double(period)
                    out[i] = computeRsiValue(avgGain: avgGain, avgLoss: avgLoss)
                }
            } else {
                avgGain = (avgGain * Double(period - 1) + gain) / Double(period)
                avgLoss = (avgLoss * Double(period - 1) + loss) / Double(period)
                out[i] = computeRsiValue(avgGain: avgGain, avgLoss: avgLoss)
            }
        }
        return out
    }

    private static func computeRsiValue(avgGain: Double, avgLoss: Double) -> Double {
        if avgLoss == 0 {
            return avgGain == 0 ? 50.0 : 100.0
        }
        let rs = avgGain / avgLoss
        return min(100.0, max(0.0, 100.0 - (100.0 / (1.0 + rs))))
    }

    public static func kdj(bars: [OHLCBar], period: Int = 9) -> (k: [Double?], d: [Double?], j: [Double?]) {
        guard period > 0, !bars.isEmpty else { return ([], [], []) }
        var kArr = Array<Double?>(repeating: nil, count: bars.count)
        var dArr = Array<Double?>(repeating: nil, count: bars.count)
        var jArr = Array<Double?>(repeating: nil, count: bars.count)
        var prevK = 50.0
        var prevD = 50.0
        for i in bars.indices {
            let start = max(0, i - period + 1)
            var lowN = Double.greatestFiniteMagnitude
            var highN = -Double.greatestFiniteMagnitude
            for idx in start...i {
                lowN = min(lowN, bars[idx].low)
                highN = max(highN, bars[idx].high)
            }
            let rsv: Double
            if highN > lowN {
                rsv = ((bars[i].close - lowN) / (highN - lowN)) * 100.0
            } else {
                rsv = 50.0
            }
            let kVal = (2.0 / 3.0) * prevK + (1.0 / 3.0) * rsv
            let dVal = (2.0 / 3.0) * prevD + (1.0 / 3.0) * kVal
            let jVal = 3.0 * kVal - 2.0 * dVal
            prevK = kVal
            prevD = dVal
            if i >= min(period - 1, bars.count - 1) {
                kArr[i] = kVal
                dArr[i] = dVal
                jArr[i] = jVal
            }
        }
        return (kArr, dArr, jArr)
    }
}

// MARK: - Right-Edge Analyst Target Price Clustering & Thesis Matching

public struct AnalystTargetPoint: Identifiable, Equatable, Sendable {
    public let id: String
    public let org: String
    public let tp: Double
    public let tpOld: Double?
    public let currency: String
    public let rating: String
    public let ratingText: String
    public let date: String
    public let view: String?
    public let points: [String]
    public let impliedDeltaPct: Double?

    public var displayRating: String {
        if !ratingText.isEmpty && !rating.isEmpty && ratingText != rating {
            return "\(rating) · \(ratingText)"
        }
        if !ratingText.isEmpty { return ratingText }
        if !rating.isEmpty { return rating }
        return "公开评级"
    }

    public static func buildPoints(
        targets: [StockTargetPriceDTO],
        recentViews: [StockResearchViewDTO],
        currentPrice: Double?,
        primaryCurrency: String = "美元"
    ) -> [AnalystTargetPoint] {
        var viewByOrg: [String: StockResearchViewDTO] = [:]
        for v in recentViews where !v.org.isEmpty && viewByOrg[v.org] == nil {
            viewByOrg[v.org] = v
        }

        return targets
            .filter { $0.tp > 0 && $0.currency == primaryCurrency }
            .sorted { $0.tp > $1.tp }
            .map { t in
                let matched = viewByOrg[t.org]
                let resolvedView = (t.view?.isEmpty == false ? t.view : nil)
                    ?? (matched?.view.isEmpty == false ? matched?.view : nil)
                let resolvedPoints = (t.points?.isEmpty == false ? t.points : nil) ?? (matched?.points ?? [])
                let delta = currentPrice.flatMap { TargetPriceGeometry.impliedDeltaPct(target: t.tp, current: $0) }
                return AnalystTargetPoint(
                    id: t.id,
                    org: t.org,
                    tp: t.tp,
                    tpOld: t.tpOld,
                    currency: t.currency,
                    rating: t.rating.isEmpty ? (matched?.rating ?? "") : t.rating,
                    ratingText: t.ratingText.isEmpty ? (matched?.ratingText ?? "") : t.ratingText,
                    date: t.date.isEmpty ? (matched?.date ?? "") : t.date,
                    view: resolvedView,
                    points: resolvedPoints,
                    impliedDeltaPct: delta
                )
            }
    }
}

public struct AnalystTargetCluster: Identifiable, Equatable, Sendable {
    public enum Placement: Equatable, Sendable {
        case inChart
        case aboveCeiling
        case belowFloor
    }

    public let id: String
    public let placement: Placement
    public let anchorPrice: Double
    public let items: [AnalystTargetPoint]

    public var representativePrice: Double {
        guard !items.isEmpty else { return anchorPrice }
        let sorted = items.map(\.tp).sorted()
        let mid = sorted.count / 2
        if sorted.count % 2 == 1 { return sorted[mid] }
        return (sorted[mid - 1] + sorted[mid]) / 2.0
    }

    public static func cluster(
        points: [AnalystTargetPoint],
        domain: ClosedRange<Double>,
        minGapFraction: Double = 0.08
    ) -> [AnalystTargetCluster] {
        guard !points.isEmpty else { return [] }
        let span = max(domain.upperBound - domain.lowerBound, 0.01)
        let minGap = span * minGapFraction

        var above: [AnalystTargetPoint] = []
        var below: [AnalystTargetPoint] = []
        var inside: [AnalystTargetPoint] = []

        for pt in points {
            if pt.tp > domain.upperBound {
                above.append(pt)
            } else if pt.tp < domain.lowerBound {
                below.append(pt)
            } else {
                inside.append(pt)
            }
        }

        var result: [AnalystTargetCluster] = []
        if !above.isEmpty {
            result.append(
                AnalystTargetCluster(
                    id: "above-\(above.count)-\(Int(above[0].tp))",
                    placement: .aboveCeiling,
                    anchorPrice: domain.upperBound,
                    items: above.sorted { $0.tp > $1.tp }
                )
            )
        }

        let sortedInside = inside.sorted { $0.tp > $1.tp }
        var buckets: [[AnalystTargetPoint]] = []
        for pt in sortedInside {
            if var last = buckets.last, let ref = last.last, abs(ref.tp - pt.tp) < minGap {
                last.append(pt)
                buckets[buckets.count - 1] = last
            } else {
                buckets.append([pt])
            }
        }
        for bucket in buckets {
            let avg = bucket.reduce(0.0) { $0 + $1.tp } / Double(bucket.count)
            result.append(
                AnalystTargetCluster(
                    id: "in-\(bucket.map(\.org).joined(separator: "-"))-\(Int(avg.rounded()))",
                    placement: .inChart,
                    anchorPrice: avg,
                    items: bucket
                )
            )
        }

        if !below.isEmpty {
            result.append(
                AnalystTargetCluster(
                    id: "below-\(below.count)-\(Int(below[0].tp))",
                    placement: .belowFloor,
                    anchorPrice: domain.lowerBound,
                    items: below.sorted { $0.tp > $1.tp }
                )
            )
        }
        return result
    }
}

// MARK: - Ice Trend Multi-Window & Zero-Anchored Axis Specification

public enum IceTrendRange: String, CaseIterable, Identifiable, Sendable {
    case sevenDays = "7日"
    case thirtyDays = "30日"
    case ninetyDays = "90日"
    case oneYear = "1年"

    public var id: String { rawValue }

    public var tradingDays: Int {
        switch self {
        case .sevenDays: return 7
        case .thirtyDays: return 30
        case .ninetyDays: return 90
        case .oneYear: return 260
        }
    }

    public static func slice(_ history: [IceHistoryPointDTO], range: IceTrendRange) -> [IceHistoryPointDTO] {
        guard history.count > range.tradingDays else { return history }
        return Array(history.suffix(range.tradingDays))
    }

    /// Computes a crisp Y-axis domain and evenly-spaced ticks strictly stepped outward from `0°`
    /// so the `0°` freezing anchor is always naturally on the grid with zero label crowding.
    public static func yAxisSpec(for values: [Double]) -> (domain: ClosedRange<Double>, ticks: [Double]) {
        let dataMin = values.min() ?? -10.0
        let dataMax = values.max() ?? 5.0
        let rawSpan = max(dataMax, 0.0) - min(dataMin, 0.0)

        let step: Double
        if rawSpan <= 28 {
            step = 10.0
        } else if rawSpan <= 52 {
            step = 15.0
        } else if rawSpan <= 78 {
            step = 20.0
        } else {
            step = 25.0
        }

        let negNeed = max(step, ceil(max(0.0, -(dataMin - 2.5)) / step) * step)
        let posNeed = max(step, ceil(max(0.0, dataMax + 2.5) / step) * step)
        let safeLower = max(-50.0, -negNeed)
        let safeUpper = min(50.0, posNeed)

        var ticks: [Double] = [0.0]
        var k = 1
        while Double(k) * step <= safeUpper + 0.001 {
            ticks.append(Double(k) * step)
            k += 1
        }
        k = 1
        while -Double(k) * step >= safeLower - 0.001 {
            ticks.append(-Double(k) * step)
            k += 1
        }
        ticks.sort()
        return (safeLower...safeUpper, ticks)
    }
}
