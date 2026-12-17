import XCTest
@testable import IceBrief

final class IceIndexTests: XCTestCase {
    func testDefaultWeightsSumToOneAndMetadataPresent() {
        let sum = IceFacetKind.allCases.reduce(0.0) { $0 + $1.defaultWeight }
        XCTAssertEqual(sum, 1.0, accuracy: 0.0001)
        XCTAssertEqual(IceFacetKind.allCases.count, 6)
        XCTAssertEqual(
            IceFacetKind.allCases.map(\.apiKey),
            ["momentum", "breadth", "volatility", "credit", "cyclical", "speculation"]
        )
        for kind in IceFacetKind.allCases {
            XCTAssertFalse(kind.plainTitle.isEmpty)
            XCTAssertFalse(kind.plainExplanation.isEmpty)
        }
        XCTAssertGreaterThanOrEqual(IceGlossaryEntry.defaultEntries.count, 7)
    }

    func testSevenSymmetricThermalBandsAndFormattingWithoutCelsius() {
        XCTAssertEqual(IceThermalBand.from(temperature: -42.0), .deepFreeze)
        XCTAssertEqual(IceThermalBand.from(temperature: -22.0), .hardFrost)
        XCTAssertEqual(IceThermalBand.from(temperature: -9.0), .lightChill)
        XCTAssertEqual(IceThermalBand.from(temperature: 0.0), .icePoint)
        XCTAssertEqual(IceThermalBand.from(temperature: 9.0), .earlyThaw)
        XCTAssertEqual(IceThermalBand.from(temperature: 22.0), .warming)
        XCTAssertEqual(IceThermalBand.from(temperature: 42.0), .boiling)

        for band in IceThermalBand.allCases {
            XCTAssertFalse(band.rawValue.contains("清明"), "状态词不得残留“清明”")
            XCTAssertFalse(band.plainSummary.isEmpty)
        }
        XCTAssertEqual(IceThermalBand.warming.rawValue, "偏暖 · 走强")
        XCTAssertEqual(IceThermalBand.boiling.rawValue, "高热 · 沸腾")

        XCTAssertEqual(IceFormat.temperature(-41.7, decimals: 1), "-41.7°")
        XCTAssertEqual(IceFormat.temperature(12.4, decimals: 1), "+12.4°")
        XCTAssertEqual(IceFormat.temperature(0.0, decimals: 1), "0.0°")
        XCTAssertEqual(IceFormat.temperature(-41.7, decimals: 0), "-42°")
        XCTAssertEqual(IceFormat.temperature(12.4, decimals: 0), "+12°")
        XCTAssertEqual(IceFormat.temperature(0.0, decimals: 0), "0°")
        XCTAssertFalse(IceFormat.temperature(25.0, decimals: 1).contains("C"))
    }

    func testCompositeTemperatureAndCrossMarketCrackDetection() {
        let facets: [IceFacetReading] = [
            IceFacetReading(kind: .momentum, temperature: -40, baseline30d: -10, summary: "SPY 跌破 125 日线"),
            IceFacetReading(kind: .breadth, temperature: -36, baseline30d: -8, summary: "2/11 行业站上 50 日线"),
            IceFacetReading(kind: .volatility, temperature: -32, baseline30d: -5, summary: "VIX 25.3"),
            IceFacetReading(kind: .credit, temperature: -38, baseline30d: -6, summary: "HYG/IEI 全收益走弱"),
            IceFacetReading(kind: .cyclical, temperature: -34, baseline30d: -4, summary: "XLY/XLP 与 IWM 走弱"),
            IceFacetReading(kind: .speculation, temperature: -2, baseline30d: 0, summary: "SPHB/SPLV 相对抗跌"),
        ]

        let result = IceIndexCalculator.evaluate(facets: facets, percentile90d: 8)
        // -40*0.15 -36*0.20 -32*0.20 -38*0.15 -34*0.15 -2*0.15 = -30.7
        XCTAssertEqual(result.compositeTemperature, -30.7, accuracy: 0.1)
        XCTAssertEqual(result.band, .deepFreeze)
        XCTAssertEqual(result.percentile90d, 8)
        XCTAssertEqual(result.cracks.count, 1)
        XCTAssertEqual(result.cracks.first?.hotFacet, .speculation)
        XCTAssertEqual(result.cracks.first?.coldFacet, .momentum)
        XCTAssertEqual(result.cracks.first?.deltaTemperature ?? 0, 38.0, accuracy: 0.1)

        // 六维全员强势同向（≥ +14°）不得误报冰裂
        let broadBull: [IceFacetReading] = [
            IceFacetReading(kind: .momentum, temperature: 38, baseline30d: 20, summary: ""),
            IceFacetReading(kind: .breadth, temperature: 32, baseline30d: 18, summary: ""),
            IceFacetReading(kind: .volatility, temperature: 20, baseline30d: 14, summary: ""),
            IceFacetReading(kind: .credit, temperature: 14, baseline30d: 10, summary: ""),
            IceFacetReading(kind: .cyclical, temperature: 42, baseline30d: 22, summary: ""),
            IceFacetReading(kind: .speculation, temperature: 30, baseline30d: 16, summary: ""),
        ]
        XCTAssertTrue(IceIndexCalculator.evaluate(facets: broadBull, percentile90d: 92).cracks.isEmpty)
    }

    func testTemperatureClampingBounds() {
        let reading = IceFacetReading(kind: .momentum, temperature: 99, baseline30d: -99, summary: "")
        XCTAssertEqual(reading.temperature, IceIndexCalculator.maxTemperature)
        XCTAssertEqual(reading.baseline30d, IceIndexCalculator.minTemperature)
    }

    func testNeutralBaselineCentersAtZeroIcePointWithNoCracks() {
        let neutral = IceIndexCalculator.baselineNeutral
        XCTAssertEqual(neutral.compositeTemperature, 0.0, accuracy: 0.01)
        XCTAssertEqual(neutral.band, .icePoint)
        XCTAssertTrue(neutral.cracks.isEmpty)
    }

    func testDTOMappingLegacySafetyAndRadarGeometry() {
        let dto = IceIndexDTO(
            day: "2026-12-17",
            compositeTemperature: -24.5,
            band: "严寒 · 结冰",
            percentile90d: 14,
            dispersionStd: 14.2,
            dispersionLabel: "显著分化",
            hottestFacet: nil,
            coldestFacet: nil,
            facets: [
                IceFacetDTO(key: "momentum", label: "趋势动量", temperature: -38.0, weight: 0.15, baseline30d: -12.0, summary: "偏弱"),
                IceFacetDTO(key: "breadth", label: "市场广度", temperature: -28.0, weight: 0.20, baseline30d: -8.0, summary: "偏窄"),
                IceFacetDTO(key: "volatility", label: "波动结构", temperature: -24.0, weight: 0.20, baseline30d: -6.0, summary: "偏紧"),
                IceFacetDTO(key: "credit", label: "信用偏好", temperature: -30.0, weight: 0.15, baseline30d: -4.0, summary: "走弱"),
                IceFacetDTO(key: "cyclical", label: "周期轮动", temperature: 1.0, weight: 0.15, baseline30d: -2.0, summary: "均衡"),
                IceFacetDTO(key: "speculation", label: "投机拥挤", temperature: -4.0, weight: 0.15, baseline30d: 1.0, summary: "平稳"),
            ],
            cracks: [
                IceCrackDTO(
                    id: "named:narrow_leadership:cyclical-momentum",
                    kind: "facet_spread",
                    title: "周期轮动偏平 vs 趋势动量偏冷",
                    hotLabel: "周期轮动",
                    coldLabel: "趋势动量",
                    hotFacet: "cyclical",
                    coldFacet: "momentum",
                    deltaTemperature: 39.0,
                    description: "跨市场结构分歧显著"
                )
            ],
            matrix: nil,
            anchorLabel: "FOMC 利率决议",
            macroIceBed: MacroIceBedDTO(
                temperature: 8.5,
                statusLabel: "中性稳态",
                nfci: -0.43,
                dfii10: 2.10,
                netLiquidity4wB: 42.0,
                spreadVsMarket: 33.0,
                summary: "联储 NFCI -0.43（中性稳态）",
                regimeNote: "海面结冰但宏观冰床稳固"
            )
        )

        let snap = IceIndexCalculator.from(dto: dto)
        XCTAssertEqual(snap.compositeTemperature, -24.5, accuracy: 0.05)
        XCTAssertEqual(snap.band, .hardFrost)
        XCTAssertEqual(snap.facets.count, 6)
        XCTAssertEqual(snap.cracks.count, 1)

        // 验证旧版 V2 缓存（含 safehaven/financial_conditions）能安全补齐 6 面雷达不崩图
        let legacyV2DTO = IceIndexDTO(
            day: "2026-12-16",
            compositeTemperature: -10.0,
            band: "微寒 · 凝霜",
            percentile90d: 35,
            dispersionStd: 8.0,
            dispersionLabel: "温和分化",
            hottestFacet: nil,
            coldestFacet: nil,
            facets: [
                IceFacetDTO(key: "momentum", label: "趋势动量", temperature: -15.0, weight: 0.20, baseline30d: -5.0, summary: ""),
                IceFacetDTO(key: "breadth", label: "市场广度", temperature: -10.0, weight: 0.20, baseline30d: -4.0, summary: ""),
                IceFacetDTO(key: "volatility", label: "波动结构", temperature: -8.0, weight: 0.20, baseline30d: -3.0, summary: ""),
                IceFacetDTO(key: "credit", label: "信用偏好", temperature: -9.0, weight: 0.15, baseline30d: -2.0, summary: ""),
                IceFacetDTO(key: "safehaven", label: "避险轮动", temperature: -6.0, weight: 0.15, baseline30d: -1.0, summary: ""),
                IceFacetDTO(key: "financial_conditions", label: "金融条件", temperature: 2.0, weight: 0.10, baseline30d: 0.0, summary: ""),
            ],
            cracks: [],
            matrix: nil,
            anchorLabel: nil,
            scaleVersion: 2
        )
        let migratedSnap = IceIndexCalculator.from(dto: legacyV2DTO)
        XCTAssertEqual(migratedSnap.facets.count, 6, "旧版 V2 缓存应自动补齐 6 面雷达")

        // 验证雷达顶点 0 位于正上方 (x == center.x, y < center.y)
        let center = IceRadarGeometry.Point2D(x: 100, y: 100)
        let top = IceRadarGeometry.vertex(index: 0, count: 6, radius: 50, center: center)
        XCTAssertEqual(top.x, 100.0, accuracy: 0.01)
        XCTAssertEqual(top.y, 50.0, accuracy: 0.01)

        let verts = IceRadarGeometry.polygonVertices(temperatures: snap.facets.map(\.temperature), maxRadius: 80, center: center)
        XCTAssertEqual(verts.count, 6)
        XCTAssertEqual(IceRadarGeometry.normalizedRadius(for: 50.0), 1.0, accuracy: 0.001)
        XCTAssertEqual(IceRadarGeometry.normalizedRadius(for: 0.0), 0.5, accuracy: 0.001)
        XCTAssertEqual(IceRadarGeometry.normalizedRadius(for: -50.0), 0.0, accuracy: 0.001)
    }
}
