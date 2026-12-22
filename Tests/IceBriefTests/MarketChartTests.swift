import XCTest
@testable import IceBrief

final class MarketChartTests: XCTestCase {
    func testGradientPreservesTemperatureOrderAndNeutralBand() {
        for t in [-5.0, 0, 5, .nan] { XCTAssertEqual(HeatScale.endpoints(t), HeatScale.neutral) }
        XCTAssertEqual(HeatScale.endpoints(10), [0xffeadf, 0xffd2bc])
        XCTAssertEqual(HeatScale.endpoints(-20), [0xc2e6ff, 0x94d3ff])
        for t in 6...49 {
            let value = Double(t)
            for i in 0...1 {
                let warm = HeatScale.endpoints(value)[i]
                let cold = HeatScale.endpoints(-value)[i]
                XCTAssertGreaterThan(warm >> 16, warm & 255)
                XCTAssertGreaterThan(cold & 255, cold >> 16)
                XCTAssertLessThanOrEqual(HeatScale.endpoints(value + 1)[i] & 255, warm & 255)
                XCTAssertLessThanOrEqual(HeatScale.endpoints(-value - 1)[i] >> 16, cold >> 16)
            }
        }
        XCTAssertEqual(HeatScale.endpoints(-51), HeatScale.endpoints(-50))
        XCTAssertEqual(HeatScale.endpoints(80), HeatScale.endpoints(50))
    }

    func testWeightsAreAreasAndHealthcareIsSeparate() {
        let weights = [0.24, 0.14, 0.12, 0.07, 0.18, 0.10, 0.12, 0.03]
        let layers = weights.enumerated().map { index, weight in
            ExploreLayerDTO(layer: String(index), temperature: 0, band: "", segmentCount: 0,
                            tickerCount: 0, segments: [], weight: weight)
        }
        let health = ExploreLayerDTO(layer: "医疗健康", temperature: 0, band: "", segmentCount: 1,
                                     tickerCount: 0, segments: [healthSegment(nil)])
        let tiles = ChainLayout.tiles(layers + [health], size: CGSize(width: 340, height: 300))
        XCTAssertEqual(tiles.count, 8)
        XCTAssertEqual(Set(tiles.map(\.id)), Set(layers.map(\.id)))
        for tile in tiles {
            let fraction = Double(tile.frame.width * tile.frame.height) / (340 * 300)
            XCTAssertEqual(fraction, tile.layer.weight ?? 0, accuracy: 1e-8)
        }
        XCTAssertEqual(health.plotted.count, 1)
        XCTAssertEqual(health.heatLabel, "—")
        XCTAssertEqual(healthSegment(nil).heatLabel, "—")
        XCTAssertEqual(healthSegment(0).heatLabel, "0.0°")
        XCTAssertTrue(ChainLayout.tiles([health], size: .zero).isEmpty)
    }

    private func healthSegment(_ median: Double?) -> ExploreSegmentDTO {
        ExploreSegmentDTO(id: "health", layer: "医疗健康", segment: "AI制药", temperature: 0, band: "",
                          optionHeatX: nil, optionCp: nil, optionCpDev: nil, optionLeanLabel: nil,
                          premarketMedPct: median, researchStance: nil, researchView: nil,
                          coreCount: 0, edgeCount: 0, crossCount: 0, members: [], heatSource: "snapshot_fallback")
    }
}
