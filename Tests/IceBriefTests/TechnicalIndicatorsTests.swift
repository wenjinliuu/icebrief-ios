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
}
