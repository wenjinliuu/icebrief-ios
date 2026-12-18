import XCTest
@testable import IceBrief

final class MarketChartTests: XCTestCase {
    func testGradientUsesFixedHueStopsAndNeutralBand() {
        for t in [-5.0, 0, 5, .nan] { XCTAssertEqual(HeatScale.endpoints(t), HeatScale.neutral) }
        XCTAssertEqual(HeatScale.endpoints(9.6), [0xff9c7d, 0xff6934])
        XCTAssertEqual(HeatScale.endpoints(-24.2), [0x25a4ff, 0x008be1])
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
