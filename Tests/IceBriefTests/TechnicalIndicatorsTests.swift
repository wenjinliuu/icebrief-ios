import XCTest
@testable import IceBrief

private struct TestCodingKey: CodingKey {
    var stringValue: String
    var intValue: Int?
    init(stringValue: String) { self.stringValue = stringValue; self.intValue = nil }
    init?(intValue: Int) { self.stringValue = "\(intValue)"; self.intValue = intValue }
}

final class TechnicalIndicatorsTests: XCTestCase {
    private func sampleBars(count: Int = 90) -> [OHLCBar] {
        var out: [OHLCBar] = []
        out.reserveCapacity(count)
        for i in 0..<count {
            let wave = sin(Double(i) * 0.25) * 6.0
            let base = 100.0 + Double(i) * 0.65 + wave
            let open = base - 0.8
            let close = base + (i % 3 == 0 ? -1.1 : 1.4)
            let high = max(open, close) + 2.2
            let low = min(open, close) - 1.9
            let month = (i / 28) + 1
            let dayNum = (i % 28) + 1
            let day = String(format: "2026-%02d-%02d", month, dayNum)
            let vol = Double(10_000_000 + (i % 7) * 1_500_000)
            out.append(OHLCBar(date: day, open: open, high: high, low: low, close: close, volume: vol))
        }
        return out
    }

    func testSwitchingRangesKeepsWarmupAndMatchesIndicatorIndices() {
        let bars = sampleBars(count: 317)
        let history = ChartHistory(bars)
        for range in ChartTimeRange.allCases {
            let window = history.window(count: range.tradingBarLimit)
            XCTAssertEqual(window.bars, Array(bars.suffix(range.tradingBarLimit)))
            XCTAssertEqual(window.indicators.ma60.count, window.bars.count)
            XCTAssertNotNil(window.indicators.ma60[0])
            XCTAssertEqual(window.indicators.macdDif.last, history.indicators.macdDif.last)
        }
        XCTAssertTrue(ChartHistory([]).window(count: 65).bars.isEmpty)
        XCTAssertEqual(ChartHistory(sampleBars(count: 4)).window(count: 65).bars.count, 4)
    }

    func testBollingerWarmupKeepsShortHistoryAligned() {
        for count in 0...21 {
            let bands = TechnicalIndicatorSeries.bollinger(Array(repeating: 10.0, count: count))
            for line in [bands.upper, bands.mid, bands.lower] {
                XCTAssertEqual(line.count, count)
                XCTAssertTrue(line.prefix(19).allSatisfy { $0 == nil })
                XCTAssertEqual(line.compactMap { $0 }, Array(repeating: 10.0, count: max(0, count - 19)))
            }
        }
    }

    func testComputeAllMainAndSubIndicatorsAndSlicing() throws {
        let bars = sampleBars(count: 90)
        let series = TechnicalIndicatorSeries.compute(bars: bars)

        XCTAssertEqual(series.ma5.count, 90)
        XCTAssertEqual(series.ma60.count, 90)
        XCTAssertNil(series.ma5[3])
        XCTAssertNotNil(series.ma5[4])
        XCTAssertNil(series.ma60[58])
        XCTAssertNotNil(series.ma60[59])

        // Verify exact SMA(5) math on index 4
        let expectedMa5 = (0...4).reduce(0.0) { $0 + bars[$1].close } / 5.0
        XCTAssertEqual(try XCTUnwrap(series.ma5[4]), expectedMa5, accuracy: 1e-6)

        // BOLL: upper > mid > lower for non-flat series
        let bUp = try XCTUnwrap(series.bollUpper.last ?? nil)
        let bMid = try XCTUnwrap(series.bollMid.last ?? nil)
        let bLo = try XCTUnwrap(series.bollLower.last ?? nil)
        XCTAssertGreaterThan(bUp, bMid)
        XCTAssertGreaterThan(bMid, bLo)

        // MACD: hist == (dif - dea) * 2
        let dif = try XCTUnwrap(series.macdDif.last ?? nil)
        let dea = try XCTUnwrap(series.macdDea.last ?? nil)
        let hist = try XCTUnwrap(series.macdHist.last ?? nil)
        XCTAssertEqual(hist, (dif - dea) * 2.0, accuracy: 1e-6)

        // RSI bounded [0, 100]
        let r6 = try XCTUnwrap(series.rsi6.last ?? nil)
        let r12 = try XCTUnwrap(series.rsi12.last ?? nil)
        let r24 = try XCTUnwrap(series.rsi24.last ?? nil)
        for v in [r6, r12, r24] {
            XCTAssertGreaterThanOrEqual(v, 0)
            XCTAssertLessThanOrEqual(v, 100)
        }

        // KDJ: J == 3K - 2D
        let k = try XCTUnwrap(series.kdjK.last ?? nil)
        let d = try XCTUnwrap(series.kdjD.last ?? nil)
        let j = try XCTUnwrap(series.kdjJ.last ?? nil)
        XCTAssertEqual(j, 3.0 * k - 2.0 * d, accuracy: 1e-6)

        // Warmup slicing keeps tail accurately
        let sliced = series.sliced(last: 30)
        XCTAssertEqual(sliced.ma60.count, 30)
        XCTAssertNotNil(sliced.ma60.first ?? nil, "含 60 根预热后再切末尾 30 根，首根 MA60 应非空")
        XCTAssertEqual(try XCTUnwrap(sliced.macdDif.last ?? nil), dif, accuracy: 1e-9)
    }

    func testIndicatorEdgeCasesFlatAndEmpty() throws {
        XCTAssertEqual(TechnicalIndicatorSeries.compute(bars: []), .empty)

        let flat = (0..<25).map { i in
            OHLCBar(date: "2026-01-\(String(format: "%02d", i + 1))", open: 50, high: 50, low: 50, close: 50, volume: 0)
        }
        let s = TechnicalIndicatorSeries.compute(bars: flat)
        XCTAssertEqual(try XCTUnwrap(s.rsi12.last ?? nil), 50.0, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(s.kdjK.last ?? nil), 50.0, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(s.bollUpper.last ?? nil), 50.0, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(s.bollLower.last ?? nil), 50.0, accuracy: 1e-6)
    }

    func testAnalystTargetBuildingMatchingAndRightEdgeClustering() throws {
        let targets = [
            StockTargetPriceDTO(org: "高盛", tp: 260, tpOld: 240, currency: "美元", rating: "上调", ratingText: "买入", date: "2026-12-15", view: "数据中心需求超预期", points: ["GB300 产能上修"]),
            StockTargetPriceDTO(org: "摩根士丹利", tp: 215, tpOld: 200, currency: "美元", rating: "维持", ratingText: "增持", date: "2026-12-14"),
            StockTargetPriceDTO(org: "花旗", tp: 210, tpOld: nil, currency: "美元", rating: "维持", ratingText: "买入", date: "2026-12-12"),
            StockTargetPriceDTO(org: "瑞银", tp: 170, tpOld: 185, currency: "美元", rating: "维持", ratingText: "中性", date: "2026-12-10"),
            StockTargetPriceDTO(org: "巴克莱", tp: 110, tpOld: 120, currency: "美元", rating: "下调", ratingText: "低配", date: "2026-12-09"),
            StockTargetPriceDTO(org: "某港股行", tp: 500, tpOld: nil, currency: "港元", rating: "维持", ratingText: "买入", date: "2026-12-08"),
        ]
        let views = [
            StockResearchViewDTO(org: "摩根士丹利", date: "2026-12-14", stance: "positive", rating: "维持", ratingText: "增持", tp: 215, tpOld: 200, currency: "美元", view: "机柜良率提升驱动毛利修复", points: ["液冷渗透率提升"]),
        ]

        let points = AnalystTargetPoint.buildPoints(targets: targets, recentViews: views, currentPrice: 180, primaryCurrency: "美元")
        XCTAssertEqual(points.count, 5, "异币种目标价应过滤")
        XCTAssertEqual(points.map(\.org), ["高盛", "摩根士丹利", "花旗", "瑞银", "巴克莱"])
        XCTAssertEqual(points[0].view, "数据中心需求超预期")
        XCTAssertEqual(points[1].view, "机柜良率提升驱动毛利修复", "无内嵌 view 时应从 recentViews 按机构名补齐")
        XCTAssertEqual(points[1].points, ["液冷渗透率提升"])
        XCTAssertEqual(try XCTUnwrap(points[0].impliedDeltaPct), (260.0 - 180.0) / 180.0 * 100.0, accuracy: 0.01)

        // Price domain [140, 230]: 260 is aboveCeiling; 215 & 210 cluster together; 170 separate inChart; 110 is belowFloor
        let clusters = AnalystTargetCluster.cluster(points: points, domain: 140...230, minGapFraction: 0.08)
        XCTAssertEqual(clusters.count, 4)
        XCTAssertEqual(clusters[0].placement, .aboveCeiling)
        XCTAssertEqual(clusters[0].items.map(\.org), ["高盛"])
        XCTAssertEqual(clusters[1].placement, .inChart)
        XCTAssertEqual(clusters[1].items.map(\.org), ["摩根士丹利", "花旗"])
        XCTAssertEqual(clusters[2].placement, .inChart)
        XCTAssertEqual(clusters[2].items.map(\.org), ["瑞银"])
        XCTAssertEqual(clusters[3].placement, .belowFloor)
        XCTAssertEqual(clusters[3].items.map(\.org), ["巴克莱"])
    }

    func testIceTrendRangeSlicingAndZeroAnchoredAxis() {
        var history: [IceHistoryPointDTO] = []
        history.reserveCapacity(260)
        for i in 0..<260 {
            let month = (i / 28) + 1
            let dayNum = (i % 28) + 1
            let dayStr = String(format: "2026-%02d-%02d", month, dayNum)
            let comp = Double((i % 40) - 20)
            history.append(
                IceHistoryPointDTO(
                    day: dayStr,
                    composite: comp,
                    band: "中性",
                    meltRate1d: 1.5,
                    iceDepth: 68,
                    crackIndex: 14.0,
                    macroBedTemp: -2.0
                )
            )
        }
        XCTAssertEqual(IceTrendRange.slice(history, range: .sevenDays).count, 7)
        XCTAssertEqual(IceTrendRange.slice(history, range: .thirtyDays).count, 30)
        XCTAssertEqual(IceTrendRange.slice(history, range: .ninetyDays).count, 90)
        XCTAssertEqual(IceTrendRange.slice(history, range: .oneYear).count, 260)

        // All-negative, all-positive, and crossing series must ALL contain 0° in domain & ticks
        let cases: [[Double]] = [
            [-44.2, -18.0, -1.5],
            [-32.0, -18.0, -11.2],
            [8.0, 14.5, 22.0],
            [-25.0, 3.0, 29.0],
        ]
        for series in cases {
            let spec = IceTrendRange.yAxisSpec(for: series)
            XCTAssertTrue(spec.domain.contains(0.0), "Y 轴域必须包含 0° 冰点基准线")
            XCTAssertTrue(spec.ticks.contains(where: { abs($0) < 0.01 }), "Y 轴刻度必须包含 0°")
            XCTAssertGreaterThanOrEqual(spec.domain.lowerBound, -50.0)
            XCTAssertLessThanOrEqual(spec.domain.upperBound, 50.0)
            // Verify every adjacent tick pair is evenly spaced (>= 10°) with zero crowding around 0°
            for idx in 1..<spec.ticks.count {
                XCTAssertGreaterThanOrEqual(spec.ticks[idx] - spec.ticks[idx - 1], 10.0, "相邻刻度间距不得小于 10° 导致挤压")
            }
        }
    }

    func testBYOKProviderGuidesAndHTTPSURLs() {
        for provider in BYOKProvider.allCases {
            XCTAssertEqual(provider.registerURL.scheme, "https", "\(provider.rawValue) registerURL 必须 HTTPS")
            XCTAssertEqual(provider.dashboardURL.scheme, "https", "\(provider.rawValue) dashboardURL 必须 HTTPS")
            XCTAssertFalse(provider.freeQuotaBadge.isEmpty)
            XCTAssertGreaterThanOrEqual(provider.freeTierSteps.count, 2)
        }
    }

    func testCrossAssetDetailDTODecodingWithCustomCamelCaseStrategy() throws {
        let json = """
        {
          "as_of": "2026-12-19T03:00:00Z",
          "key": "GOLD",
          "symbol": "GC=F",
          "name": "黄金",
          "unit": "usd",
          "range": "3m",
          "visible_count": 65,
          "quote": {
            "key": "GOLD",
            "name": "黄金",
            "price": 4420.6,
            "change": 15.2,
            "change_pct": 0.35,
            "display_value": "$4421",
            "delta_text": "+0.35%",
            "tone": "up",
            "source": "公开参考",
            "as_of": "2026-12-18",
            "is_delayed_reference": true
          },
          "stats": {
            "latest_price": 4420.6,
            "prev_close": 4405.4,
            "day_open": 4410.0,
            "day_high": 4440.0,
            "day_low": 4395.0,
            "high_period": 4520.0,
            "low_period": 4100.0,
            "high_52w": 4600.0,
            "low_52w": 3600.0
          },
          "macro_role": "避险与实际利率锚",
          "ice_link_hint": "与实际利率负相关",
          "bars": [
            {"date": "2026-12-18", "open": 4410.0, "high": 4440.0, "low": 4395.0, "close": 4420.6, "volume": 120000}
          ],
          "is_delayed_reference": true,
          "disclaimer": "公开统计参考"
        }
        """.data(using: .utf8)!

        let dec = JSONDecoder()
        dec.keyDecodingStrategy = .custom { codingPath in
            let raw = codingPath.last?.stringValue ?? ""
            return TestCodingKey(stringValue: APIClient.camelCaseKey(fromSnakeCase: raw))
        }

        let dto = try dec.decode(CrossAssetDetailResponseDTO.self, from: json)
        XCTAssertEqual(dto.key, "GOLD")
        XCTAssertEqual(dto.visibleCount, 65)
        XCTAssertEqual(dto.stats.high52w ?? 0, 4600.0, accuracy: 0.01)
        XCTAssertEqual(dto.stats.low52w ?? 0, 3600.0, accuracy: 0.01)
        XCTAssertEqual(dto.bars.count, 1)
        XCTAssertEqual(dto.bars[0].close, 4420.6, accuracy: 0.01)
    }

    func testOHLCAggregatorDailyWeeklyMonthlyYearlyInvariants() {
        // Multi-year daily bars spanning 2024-12-30 (ISO week 2025-W01) through 2026-02
        let bars: [OHLCBar] = [
            // Week 1 (2025-01-06 Mon..2025-01-08 Wed)
            OHLCBar(date: "2025-01-06", open: 100, high: 106, low: 98, close: 104, volume: 1000),
            OHLCBar(date: "2025-01-07", open: 104, high: 112, low: 103, close: 110, volume: 2000),
            OHLCBar(date: "2025-01-08", open: 110, high: 111, low: 105, close: 107, volume: 1500),
            // Week 2 (2025-01-13 Mon..2025-01-14 Tue)
            OHLCBar(date: "2025-01-13", open: 108, high: 115, low: 107, close: 114, volume: 1800),
            OHLCBar(date: "2025-01-14", open: 114, high: 120, low: 112, close: 118, volume: 2200),
            // Month 2 (2025-02-03 Mon)
            OHLCBar(date: "2025-02-03", open: 119, high: 125, low: 117, close: 123, volume: 3000),
            // Year 2026 (2026-01-05 Mon)
            OHLCBar(date: "2026-01-05", open: 130, high: 140, low: 128, close: 138, volume: 4000),
        ]

        // Unsorted input still aggregates deterministically
        let shuffled = [bars[3], bars[0], bars[6], bars[2], bars[5], bars[1], bars[4]]

        let daily = OHLCAggregator.aggregate(shuffled, interval: .daily)
        XCTAssertEqual(daily, bars)

        let weekly = OHLCAggregator.aggregate(shuffled, interval: .weekly)
        XCTAssertEqual(weekly.count, 4)
        XCTAssertEqual(weekly[0].date, "2025-01-08")
        XCTAssertEqual(weekly[0].open, 100)
        XCTAssertEqual(weekly[0].high, 112)
        XCTAssertEqual(weekly[0].low, 98)
        XCTAssertEqual(weekly[0].close, 107)
        XCTAssertEqual(weekly[0].volume, 4500)

        let monthly = OHLCAggregator.aggregate(shuffled, interval: .monthly)
        XCTAssertEqual(monthly.count, 3)
        XCTAssertEqual(monthly[0].date, "2025-01-14")
        XCTAssertEqual(monthly[0].open, 100)
        XCTAssertEqual(monthly[0].high, 120)
        XCTAssertEqual(monthly[0].low, 98)
        XCTAssertEqual(monthly[0].close, 118)
        XCTAssertEqual(monthly[0].volume, 8500)

        let yearly = OHLCAggregator.aggregate(shuffled, interval: .yearly)
        XCTAssertEqual(yearly.count, 2)
        XCTAssertEqual(yearly[0].date, "2025-02-03")
        XCTAssertEqual(yearly[0].open, 100)
        XCTAssertEqual(yearly[0].high, 125)
        XCTAssertEqual(yearly[0].low, 98)
        XCTAssertEqual(yearly[0].close, 123)
        XCTAssertEqual(yearly[0].volume, 11500)
        XCTAssertEqual(yearly[1].date, "2026-01-05")
        XCTAssertEqual(yearly[1].close, 138)

        XCTAssertTrue(OHLCAggregator.aggregate([], interval: .weekly).isEmpty)
        XCTAssertEqual(KLineInterval.daily.axisDateLabel(for: "2026-12-18"), "12-18")
        XCTAssertEqual(KLineInterval.monthly.axisDateLabel(for: "2026-12-18"), "26-12")
        XCTAssertEqual(KLineInterval.yearly.axisDateLabel(for: "2026-12-18"), "2026")
    }

    func testChartViewportZoomPanAndHistoricalIndicatorAlignment() throws {
        let bars = sampleBars(count: 200)
        let history = ChartHistory(bars)

        let initVP = ChartViewport.initial(totalCount: 200, interval: .daily)
        XCTAssertEqual(initVP.visibleCount, 60)
        XCTAssertEqual(initVP.rightOffset, 0)
        XCTAssertEqual(initVP.sliceRange, 140..<200)
        XCTAssertTrue(initVP.canPan)
        XCTAssertFalse(initVP.isModified(from: .daily))

        // Pinch out (scale = 2.0) -> zoom in to 30 bars, anchored to latest candle
        let zoomedIn = initVP.zoomed(scale: 2.0, interval: .daily)
        XCTAssertEqual(zoomedIn.visibleCount, 30)
        XCTAssertEqual(zoomedIn.rightOffset, 0)
        XCTAssertEqual(zoomedIn.sliceRange, 170..<200)
        XCTAssertTrue(zoomedIn.isModified(from: .daily))

        // Extreme zoom clamps to minVisibleBars (14 for daily)
        let minClamped = initVP.zoomed(scale: 20.0, interval: .daily)
        XCTAssertEqual(minClamped.visibleCount, KLineInterval.daily.minVisibleBars)

        // Pan backward 40 bars into history
        let panned = zoomedIn.panned(barDelta: 40)
        XCTAssertEqual(panned.rightOffset, 40)
        XCTAssertEqual(panned.sliceRange, 130..<160)

        // Historical window preserves warmed-up MA60 accurately
        let histWindow = history.window(range: panned.sliceRange)
        XCTAssertEqual(histWindow.bars.count, 30)
        XCTAssertEqual(histWindow.indicators.ma60.count, 30)
        XCTAssertEqual(
            try XCTUnwrap(histWindow.indicators.ma60.first ?? nil),
            try XCTUnwrap(history.indicators.ma60[130]),
            accuracy: 1e-9
        )

        // Scroll fraction boundaries
        XCTAssertEqual(zoomedIn.positioned(scrollFraction: 0.0).rightOffset, zoomedIn.maxRightOffset)
        XCTAssertEqual(zoomedIn.positioned(scrollFraction: 1.0).rightOffset, 0)

        // V10 Future right-side target projection slots & continuous panning across history <-> future boundary
        let withFuture = ChartViewport.initial(totalCount: 200, interval: .daily, futureSlots: 18)
        XCTAssertEqual(withFuture.rightOffset, 0)
        XCTAssertEqual(withFuture.futureSlots, 18)
        XCTAssertEqual(withFuture.sliceRange, 158..<200, "60 槽位预留 18 根右侧投影区后应显示最新 42 根 K 线")

        // Dragging finger left (barDelta = -12) pulls latest candle further toward center/left (more future slots)
        let pulledLeft = withFuture.panned(barDelta: -12, allowFutureProjection: true)
        XCTAssertEqual(pulledLeft.rightOffset, 0)
        XCTAssertEqual(pulledLeft.futureSlots, 30)
        XCTAssertEqual(pulledLeft.sliceRange, 170..<200)

        // Dragging finger right (barDelta = +40) smoothly crosses 0 from futureSlots=30 into history rightOffset=10
        let crossedToHistory = pulledLeft.panned(barDelta: 40, allowFutureProjection: true)
        XCTAssertEqual(crossedToHistory.futureSlots, 0)
        XCTAssertEqual(crossedToHistory.rightOffset, 10)
        XCTAssertEqual(crossedToHistory.sliceRange, 130..<190)

        // Crystal 3D continuous thermal profile invariants across -50° ... +50°
        let frozen = CrystalThermalProfile.forTemperature(-45)
        let neutral = CrystalThermalProfile.forTemperature(0)
        let boiling = CrystalThermalProfile.forTemperature(45)
        XCTAssertGreaterThan(frozen.frostStrength, 0.8)
        XCTAssertEqual(frozen.steamStrength, 0)
        XCTAssertEqual(neutral.frostStrength, 0)
        XCTAssertEqual(neutral.steamStrength, 0)
        XCTAssertGreaterThan(boiling.steamStrength, 0.8)
        XCTAssertGreaterThan(boiling.meltPoolStrength, 0.8)
        XCTAssertGreaterThan(boiling.bubbleSpeed, frozen.bubbleSpeed)
    }

    func testSubChartMultiSelectStackingCanonicalOrderAndCollapse() {
        let all = SubChartIndicator.allCases
        var selected: [SubChartIndicator] = [.volume]

        // Adding MACD stacks 2 sub-charts simultaneously
        selected = SubChartSelection.toggle(.macd, in: selected, available: all)
        XCTAssertEqual(selected, [.volume, .macd])

        // Adding KDJ then RSI preserves canonical VOL -> MACD -> RSI -> KDJ order
        selected = SubChartSelection.toggle(.kdj, in: selected, available: all)
        selected = SubChartSelection.toggle(.rsi, in: selected, available: all)
        XCTAssertEqual(selected, [.volume, .macd, .rsi, .kdj])

        // Toggling off VOL leaves 3
        selected = SubChartSelection.toggle(.volume, in: selected, available: all)
        XCTAssertEqual(selected, [.macd, .rsi, .kdj])

        // Toggling remaining off collapses cleanly to []
        selected = SubChartSelection.toggle(.macd, in: selected, available: all)
        selected = SubChartSelection.toggle(.rsi, in: selected, available: all)
        selected = SubChartSelection.toggle(.kdj, in: selected, available: all)
        XCTAssertTrue(selected.isEmpty)

        // Without volume data, VOL is filtered out cleanly
        let noVol = SubChartSelection.normalized([.volume, .macd], available: [.macd, .rsi, .kdj])
        XCTAssertEqual(noVol, [.macd])
    }

    func testDigestPosterHTMLPatcherStripsCDNScriptAndInjectsAutoFit() {
        let sample = """
        <!doctype html><html><head><title>Option</title>
        <link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Noto+Sans+SC">
        </head>
        <body><div class="wrap"><div class="bar">nav</div><div class="frame"><div class="poster">OK</div></div></div>
        <script src="https://cdnjs.cloudflare.com/ajax/libs/html2canvas/1.4.1/html2canvas.min.js"></script>
        </body></html>
        """
        let patched = DigestPosterWebView.patchHTMLForNativeReader(sample)
        XCTAssertFalse(patched.contains("html2canvas.min.js"), "External html2canvas script must be stripped")
        XCTAssertFalse(patched.contains("fonts.googleapis.com"), "External Google Fonts link must be stripped for instant native PingFang rendering")
        XCTAssertTrue(patched.contains("transform: none !important"), "CSS transform scale must be disabled so WKWebView.pageZoom tiles cleanly")
        XCTAssertTrue(patched.contains("icebrief-native-reader-v10"), "Native edge-to-edge style must be injected")
        XCTAssertTrue(patched.contains("window.__icebriefFit"), "Transform cleanup hook must be injected")
        XCTAssertTrue(patched.contains(".frame[hidden] { display: none !important; }"), "Hidden frames must stay hidden")
    }
}
