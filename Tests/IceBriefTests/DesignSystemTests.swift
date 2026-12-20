import SwiftUI
import XCTest
@testable import IceBrief

final class DesignSystemTests: XCTestCase {
    func testDialFollowsTheSameSevenBandsAsTheIce() {
        XCTAssertEqual(IceDialScale.boundaries.count, IceThermalBand.allCases.count + 1)
        XCTAssertEqual(IceDialScale.degrees(-60), 150)
        XCTAssertEqual(IceDialScale.degrees(0), 270)
        XCTAssertEqual(IceDialScale.degrees(60), 390)
        XCTAssertEqual(IceDialScale.degrees(.nan), 270)
        for (i, band) in IceThermalBand.allCases.enumerated() {
            let lower = IceDialScale.boundaries[i]
            let upper = IceDialScale.boundaries[i + 1]
            XCTAssertEqual(IceThermalBand.from(temperature: lower + 0.01), band)
            XCTAssertEqual(IceThermalBand.from(temperature: upper - 0.01), band)
            XCTAssertEqual(IceDialScale.degrees(upper) - IceDialScale.degrees(lower),
                           (upper - lower) * 2.4, accuracy: 1e-8)
        }
    }

    func testWatchlistBreadthExcludesMissingAndInvalidQuotes() {
        let counts = WatchlistBreadth(changes: [nil, .nan, .infinity, -.infinity, -2.1, 0, 1.2, 3.4])
        XCTAssertEqual(counts.up, 2)
        XCTAssertEqual(counts.flat, 1)
        XCTAssertEqual(counts.down, 1)
        XCTAssertEqual(counts.total, 4)
        XCTAssertEqual(WatchlistBreadth(changes: [nil]).total, 0)
    }

    func testWhiteCanvasTextAndHeatMapContrast() {
        func luminance(_ color: Color) -> Double {
            let rgb = color.resolve(in: EnvironmentValues())
            return 0.2126 * Double(rgb.linearRed) + 0.7152 * Double(rgb.linearGreen) + 0.0722 * Double(rgb.linearBlue)
        }
        for ink in [IcePalette.sky, IcePalette.deepFrost, IcePalette.inkTertiary, IcePalette.aqua,
                    IcePalette.sage, IcePalette.coral, IcePalette.indigo, IcePalette.amber] {
            XCTAssertGreaterThanOrEqual(1.05 / (luminance(ink) + 0.05), 4.5)
        }
        let dark = luminance(IcePalette.ink)
        for degree in -50...50 {
            for rgb in HeatScale.endpoints(Double(degree)) {
                XCTAssertGreaterThanOrEqual((luminance(HeatScale.color(rgb)) + 0.05) / (dark + 0.05), 4.5)
            }
        }
    }

    func testThermalPaletteAndAtmosphereBoundaries() {
        _ = IcePalette.thermalColor(for: -45.0)
        _ = IcePalette.thermalColor(for: -22.0)
        _ = IcePalette.thermalColor(for: -9.0)
        _ = IcePalette.thermalColor(for: 0.0)
        _ = IcePalette.thermalColor(for: 9.0)
        _ = IcePalette.thermalColor(for: 22.0)
        _ = IcePalette.thermalColor(for: 42.0)

        _ = IcePalette.atmosphereTint(for: -25.0)
        _ = IcePalette.atmosphereTint(for: 0.0)
        _ = IcePalette.atmosphereTint(for: 20.0)
        _ = IcePalette.atmosphereTint(for: 40.0)

        XCTAssertEqual(IceFrostBackground(temperature: 0.1), IceFrostBackground(temperature: 0.4))
        XCTAssertNotEqual(IceFrostBackground(temperature: -30.0), IceFrostBackground(temperature: 30.0))
        XCTAssertEqual(IceFrostBackground(temperature: nil), IceFrostBackground(temperature: nil))
    }

    func testGaugeAndTrackClampingSafety() {
        let trackLow = IceThermalTrackView(progress: -0.5, thumbColor: IcePalette.deepFrost)
        let trackHigh = IceThermalTrackView(progress: 2.5, thumbColor: IcePalette.coral)
        XCTAssertGreaterThanOrEqual(trackLow.progress, 0.0)
        XCTAssertLessThanOrEqual(trackHigh.progress, 1.0)

        let divCold = IceDivergingBar(temperature: -80.0, color: IcePalette.deepFrost, baselineTemperature: -10.0)
        let divHot = IceDivergingBar(temperature: 80.0, color: IcePalette.coral, baselineTemperature: 10.0)
        XCTAssertEqual(divCold.temperature, -50.0)
        XCTAssertEqual(divHot.temperature, 50.0)

        let gauge = IceRangeGaugeView(medianPosition: 1.5, currentPosition: -0.3)
        XCTAssertLessThanOrEqual(gauge.medianPosition, 1.0)
        XCTAssertGreaterThanOrEqual(gauge.currentPosition ?? 0, 0.0)
    }

    func testLivingIceCoreUsesSameBandAtBothDisplaySizes() {
        let hero = LivingIceCoreView(band: .deepFreeze, size: 108)
        let thumbnail = LivingIceCoreView(band: .deepFreeze, size: 48, animated: false)
        XCTAssertEqual(hero.size, 108)
        XCTAssertTrue(hero.animated)
        XCTAssertFalse(thumbnail.animated)
        XCTAssertEqual(hero.band, thumbnail.band)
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
