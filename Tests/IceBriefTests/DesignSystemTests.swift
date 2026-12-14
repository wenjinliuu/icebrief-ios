import SwiftUI
import XCTest
@testable import IceBrief

final class DesignSystemTests: XCTestCase {
    func testThermalPaletteAndAtmosphereBoundaries() {
        _ = IcePalette.thermalColor(for: 0.0)
        _ = IcePalette.thermalColor(for: 8.9)
        _ = IcePalette.thermalColor(for: 12.0)
        _ = IcePalette.thermalColor(for: 20.5)
        _ = IcePalette.thermalColor(for: 32.0)

        _ = IcePalette.atmosphereTint(for: 5.0)
        _ = IcePalette.atmosphereTint(for: 13.0)
        _ = IcePalette.atmosphereTint(for: 21.0)
        _ = IcePalette.atmosphereTint(for: 29.0)

        XCTAssertEqual(IceFrostBackground(temperature: 12.1), IceFrostBackground(temperature: 12.4))
        XCTAssertNotEqual(IceFrostBackground(temperature: 6.0), IceFrostBackground(temperature: 26.0))
        XCTAssertEqual(IceFrostBackground(temperature: nil), IceFrostBackground(temperature: nil))
    }

    func testGaugeAndTrackClampingSafety() {
        let trackLow = IceThermalTrackView(progress: -0.5, thumbColor: IcePalette.sky)
        let trackHigh = IceThermalTrackView(progress: 2.5, thumbColor: IcePalette.coral)
        XCTAssertGreaterThanOrEqual(trackLow.progress, 0.0)
        XCTAssertLessThanOrEqual(trackHigh.progress, 1.0)

        let gauge = IceRangeGaugeView(medianPosition: 1.5, currentPosition: -0.3)
        XCTAssertLessThanOrEqual(gauge.medianPosition, 1.0)
        XCTAssertGreaterThanOrEqual(gauge.currentPosition ?? 0, 0.0)
    }

    func testLivingIceCoreStateInitialization() {
        let calm = LivingIceCoreView(temperature: 11.2, iceDepth: 82, crackCount: 0, crackIndex: 3.1, size: 108)
        let cracked = LivingIceCoreView(temperature: 26.4, iceDepth: 34, crackCount: 2, crackIndex: 13.5, size: 108)
        XCTAssertEqual(calm.size, 108)
        XCTAssertEqual(cracked.crackCount, 2)
    }

    func testTargetPriceChartOverlayMathProtectsCandleReadability() {
        // 1. 合理区间目标价（+15%）直接纳入 K 线 Y 轴
        let delta = TargetPriceGeometry.impliedDeltaPct(target: 230.0, current: 200.0)
        XCTAssertEqual(delta ?? 0, 15.0, accuracy: 0.01)

        let inRange = TargetPriceGeometry.chartYDomain(
            candleLow: 170.0,
            candleHigh: 205.0,
            targetMedian: 230.0,
            includeTargetOverlay: true
        )
        XCTAssertTrue(inRange.targetFitsInChart)
        XCTAssertGreaterThanOrEqual(inRange.domain.upperBound, 230.0)

        // 2. 极端偏离目标价（> 155% 上限）不压扁蜡烛，返回 targetFitsInChart == false
        let extreme = TargetPriceGeometry.chartYDomain(
            candleLow: 100.0,
            candleHigh: 120.0,
            targetMedian: 260.0,
            includeTargetOverlay: true
        )
        XCTAssertFalse(extreme.targetFitsInChart)
        XCTAssertLessThan(extreme.domain.upperBound, 150.0)

        // 3. 关闭叠加时不包含目标价
        let disabled = TargetPriceGeometry.chartYDomain(
            candleLow: 170.0,
            candleHigh: 205.0,
            targetMedian: 230.0,
            includeTargetOverlay: false
        )
        XCTAssertFalse(disabled.targetFitsInChart)
    }
}
