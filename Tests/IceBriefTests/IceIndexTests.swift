import XCTest
@testable import IceBrief

final class IceIndexTests: XCTestCase {
    func testDefaultWeightsSumToOne() {
        let sum = IceFacetKind.allCases.reduce(0.0) { $0 + $1.defaultWeight }
        XCTAssertEqual(sum, 1.0, accuracy: 0.0001)
    }

    func testCompositeTemperatureAndThermalBands() {
        let facets: [IceFacetReading] = [
            IceFacetReading(kind: .options, temperature: 18, baseline30d: 12, summary: ""),
            IceFacetReading(kind: .aiChain, temperature: 20, baseline30d: 13, summary: ""),
            IceFacetReading(kind: .premarket, temperature: 14, baseline30d: 11, summary: ""),
            IceFacetReading(kind: .ratings, temperature: 15, baseline30d: 12, summary: ""),
            IceFacetReading(kind: .crossAsset, temperature: 10, baseline30d: 11, summary: ""),
            IceFacetReading(kind: .macroOdds, temperature: 13, baseline30d: 12, summary: ""),
        ]

        let result = IceIndexCalculator.evaluate(facets: facets, percentile90d: 68)
        XCTAssertEqual(result.compositeTemperature, 15.7, accuracy: 0.05)
        XCTAssertEqual(result.band, .melting)
        XCTAssertEqual(result.percentile90d, 68)
        XCTAssertEqual(result.cracks.count, 1)
        XCTAssertEqual(result.cracks.first?.hotFacet, .aiChain)
        XCTAssertEqual(result.cracks.first?.coldFacet, .crossAsset)
        XCTAssertEqual(result.cracks.first?.deltaTemperature ?? 0, 10.0, accuracy: 0.05)
    }

    func testTemperatureClampingBounds() {
        let reading = IceFacetReading(kind: .options, temperature: 99, baseline30d: -10, summary: "")
        XCTAssertEqual(reading.temperature, IceIndexCalculator.maxTemperature)
        XCTAssertEqual(reading.baseline30d, IceIndexCalculator.minTemperature)
    }

    func testNeutralBaselineTriggersNoCracks() {
        let neutral = IceIndexCalculator.baselineNeutral
        XCTAssertEqual(neutral.compositeTemperature, 12.0, accuracy: 0.01)
        XCTAssertTrue(neutral.cracks.isEmpty)
    }

    func testDTOMappingAndRadarGeometry() {
        let dto = IceIndexDTO(
            day: "2026-12-12",
            compositeTemperature: 19.2,
            band: "偏热 · 升温",
            percentile90d: 77,
            dispersionStd: 4.1,
            dispersionLabel: "偏分化",
            hottestFacet: nil,
            coldestFacet: nil,
            facets: [
                IceFacetDTO(key: "options", label: "期权", temperature: 22.0, weight: 0.25, baseline30d: 14.0, summary: "活跃"),
                IceFacetDTO(key: "ai_chain", label: "AI 链", temperature: 24.0, weight: 0.20, baseline30d: 15.0, summary: "升温"),
                IceFacetDTO(key: "premarket", label: "盘前", temperature: 18.0, weight: 0.15, baseline30d: 12.0, summary: "波动"),
                IceFacetDTO(key: "ratings", label: "评级", temperature: 16.0, weight: 0.15, baseline30d: 12.0, summary: "上调"),
                IceFacetDTO(key: "cross_asset", label: "跨资产", temperature: 13.0, weight: 0.15, baseline30d: 12.0, summary: "平稳"),
                IceFacetDTO(key: "macro_odds", label: "宏观", temperature: 14.0, weight: 0.10, baseline30d: 11.0, summary: "温和"),
            ],
            cracks: [
                IceCrackDTO(
                    id: "facet:ai_chain-cross_asset",
                    kind: "facet_spread",
                    title: "AI 链升温 vs 跨资产偏冷",
                    hotLabel: "AI 链",
                    coldLabel: "跨资产",
                    hotFacet: "ai_chain",
                    coldFacet: "cross_asset",
                    deltaTemperature: 11.0,
                    description: "结构分化显著"
                )
            ],
            matrix: nil,
            anchorLabel: "CPI 落地"
        )

        let snap = IceIndexCalculator.from(dto: dto)
        XCTAssertEqual(snap.compositeTemperature, 19.2, accuracy: 0.05)
        XCTAssertEqual(snap.band, .warming)
        XCTAssertEqual(snap.facets.count, 6)
        XCTAssertEqual(snap.cracks.count, 1)

        // 验证雷达顶点 0 位于正上方 (x == center.x, y < center.y)
        let center = IceRadarGeometry.Point2D(x: 100, y: 100)
        let top = IceRadarGeometry.vertex(index: 0, count: 6, radius: 50, center: center)
        XCTAssertEqual(top.x, 100.0, accuracy: 0.01)
        XCTAssertEqual(top.y, 50.0, accuracy: 0.01)

        let verts = IceRadarGeometry.polygonVertices(temperatures: snap.facets.map(\.temperature), maxRadius: 80, center: center)
        XCTAssertEqual(verts.count, 6)
        XCTAssertEqual(IceRadarGeometry.normalizedRadius(for: 35.0), 1.0, accuracy: 0.001)
        XCTAssertEqual(IceRadarGeometry.normalizedRadius(for: -5.0), 0.0, accuracy: 0.001)
    }
}
