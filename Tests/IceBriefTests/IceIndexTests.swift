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
}
