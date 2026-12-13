import SwiftUI
import XCTest
@testable import IceBrief

final class DesignSystemTests: XCTestCase {
    func testThermalPaletteAndAtmosphereBoundaries() {
        // 确认 4 个温标区间均能稳定映射颜色与背景等价性分桶
        _ = IcePalette.thermalColor(for: 0.0)
        _ = IcePalette.thermalColor(for: 8.9)
        _ = IcePalette.thermalColor(for: 12.0)
        _ = IcePalette.thermalColor(for: 20.5)
        _ = IcePalette.thermalColor(for: 32.0)

        _ = IcePalette.atmosphereTint(for: 5.0)
        _ = IcePalette.atmosphereTint(for: 13.0)
        _ = IcePalette.atmosphereTint(for: 21.0)
        _ = IcePalette.atmosphereTint(for: 29.0)

        // 同温标桶内的 IceFrostBackground 应判定相等，避免滚动/微小抖动重绘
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
}
