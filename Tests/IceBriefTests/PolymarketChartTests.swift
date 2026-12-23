import XCTest
@testable import IceBrief

final class PolymarketChartTests: XCTestCase {
    func testClassifyMutuallyExclusiveFedAndTariffOutcomes() {
        let fed = [
            PolymarketOutcomeDTO(label: "25 bps increase", labelZh: "加息 25bp", prob: 84.5, chg24h: nil),
            PolymarketOutcomeDTO(label: "No change", labelZh: "维持不变", prob: 14.5, chg24h: nil),
        ]
        XCTAssertEqual(PolymarketChartMode.classify(outcomes: fed), .mutuallyExclusive)

        let tariff = [
            PolymarketOutcomeDTO(label: ">40-50%", labelZh: ">40-50%", prob: 50.5, chg24h: nil),
            PolymarketOutcomeDTO(label: ">20-40%", labelZh: ">20-40%", prob: 30.5, chg24h: -2.0),
        ]
        XCTAssertEqual(PolymarketChartMode.classify(outcomes: tariff), .mutuallyExclusive)
    }

    func testClassifyThresholdLadderForNonExclusiveCapexSteps() {
        let tsmc = [
            PolymarketOutcomeDTO(label: "$73 billion", labelZh: "730 亿美元", prob: 91.0, chg24h: 0.5),
            PolymarketOutcomeDTO(label: "$77 billion", labelZh: "770 亿美元", prob: 72.0, chg24h: -0.5),
            PolymarketOutcomeDTO(label: "$81 billion", labelZh: "810 亿美元", prob: 59.0, chg24h: -1.5),
        ]
        XCTAssertEqual(PolymarketChartMode.classify(outcomes: tsmc), .thresholdLadder)
    }

    func testClassifyBinaryForSingleOrEmptyOutcomes() {
        XCTAssertEqual(PolymarketChartMode.classify(outcomes: []), .binary)
        let single = [PolymarketOutcomeDTO(label: "Yes", labelZh: "是", prob: 64.0, chg24h: 1.2)]
        XCTAssertEqual(PolymarketChartMode.classify(outcomes: single), .binary)
    }

    func testMicroChartsClampExtremeAndInvalidInputs() {
        let gaugeLow = OpticalOddsArcGauge(probability: -20)
        let gaugeHigh = OpticalOddsArcGauge(probability: 180)
        let gaugeNaN = OpticalOddsArcGauge(probability: .nan)
        XCTAssertEqual(gaugeLow.probability, 0)
        XCTAssertEqual(gaugeHigh.probability, 100)
        XCTAssertEqual(gaugeNaN.probability, 0)

        let optFromPct = OptionTugOfWarBar(callSharePct: 140, cp: nil, volumeX: 3.5)
        XCTAssertLessThanOrEqual(optFromPct.callPct, 96)
        let optFromCp = OptionTugOfWarBar(callSharePct: nil, cp: 3.0, volumeX: 2.0)
        XCTAssertEqual(optFromCp.callPct, 75.0, accuracy: 0.01)

        let crack = IceCrackDivergenceBar(hotLabel: "芯片", coldLabel: "信用", spread: .nan)
        XCTAssertEqual(crack.spread, 0)
    }
}
