import XCTest
@testable import IceBrief

private final class InMemorySecretStore: SecretStoring, @unchecked Sendable {
    private var dict: [String: String] = [:]

    func get(_ account: String) -> String? { dict[account] }
    func set(_ value: String, for account: String) -> Bool { dict[account] = value; return true }
    func remove(_ account: String) -> Bool { dict.removeValue(forKey: account); return true }
}

final class StockAndBYOKTests: XCTestCase {
    func testDualListingAndChineseAliasResolution() {
        XCTAssertEqual(LocalSymbolResolver.resolve("2330"), "TSM")
        XCTAssertEqual(LocalSymbolResolver.resolve("2330.TW"), "TSM")
        XCTAssertEqual(LocalSymbolResolver.resolve("台积电"), "TSM")
        XCTAssertEqual(LocalSymbolResolver.resolve("000660"), "SKHY")
        XCTAssertEqual(LocalSymbolResolver.resolve("9988"), "BABA")
        XCTAssertEqual(LocalSymbolResolver.resolve("英伟达"), "NVDA")
        XCTAssertEqual(LocalSymbolResolver.resolve(" $nvda "), "NVDA")
        XCTAssertNil(LocalSymbolResolver.resolve("   "))
    }

    func testTargetPriceNormalizedGeometry() {
        XCTAssertEqual(TargetPriceGeometry.normalizedPosition(value: 250, low: 200, high: 300), 0.5, accuracy: 0.001)
        XCTAssertEqual(TargetPriceGeometry.normalizedPosition(value: 150, low: 200, high: 300), 0.0, accuracy: 0.001)
        XCTAssertEqual(TargetPriceGeometry.normalizedPosition(value: 400, low: 200, high: 300), 1.0, accuracy: 0.001)
        XCTAssertEqual(TargetPriceGeometry.normalizedPosition(value: 200, low: 200, high: 200), 0.5, accuracy: 0.001)
    }

    func testBYOKProviderParsers() throws {
        // Massive / Polygon
        let massiveData = """
        {"results":[{"t":1765411200000,"o":180.0,"h":189.5,"l":179.0,"c":188.6,"v":52000000}]}
        """.data(using: .utf8)!
        let mBars = try BYOKMarketClient.parseBars(provider: .massive, data: massiveData)
        XCTAssertEqual(mBars.count, 1)
        XCTAssertEqual(mBars[0].open, 180.0)
        XCTAssertEqual(mBars[0].close, 188.6)
        XCTAssertTrue(mBars[0].isGain)

        // Finnhub
        let finnhubData = """
        {"s":"ok","t":[1765411200],"o":[190.0],"h":[192.0],"l":[184.0],"c":[185.0],"v":[41000000]}
        """.data(using: .utf8)!
        let fBars = try BYOKMarketClient.parseBars(provider: .finnhub, data: finnhubData)
        XCTAssertEqual(fBars.count, 1)
        XCTAssertFalse(fBars[0].isGain)

        // Twelve Data
        let twelveData = """
        {"values":[{"datetime":"2026-12-11","open":"210.5","high":"216.0","low":"209.0","close":"215.2","volume":"12000000"}]}
        """.data(using: .utf8)!
        let tBars = try BYOKMarketClient.parseBars(provider: .twelveData, data: twelveData)
        XCTAssertEqual(tBars.count, 1)
        XCTAssertEqual(tBars[0].date, "2026-12-11")
        XCTAssertEqual(tBars[0].close, 215.2, accuracy: 0.01)
    }

    func testBYOKChartOverlayAttachesOptionSurgeAndTargetPricePins() {
        let bars = [
            OHLCBar(date: "2026-12-10", open: 180, high: 184, low: 178, close: 183, volume: 100),
            OHLCBar(date: "2026-12-11", open: 183, high: 190, low: 182, close: 188, volume: 220),
        ]
        let opts = [
            StockOptionDayDTO(date: "2026-12-10", present: true, vol: 1000, volX: 1.1, callShare: 0.52, cp: 1.08, leapVol: 100, hotSummary: nil),
            StockOptionDayDTO(date: "2026-12-11", present: true, vol: 4000, volX: 4.2, callShare: 0.74, cp: 2.85, leapVol: 500, hotSummary: "Call $200"),
        ]
        let tps = [
            StockTargetPriceDTO(org: "高盛", tp: 285, tpOld: 250, currency: "美元", rating: "维持", ratingText: "买入", date: "2026-12-11"),
        ]

        let markers = BYOKChartOverlay.annotate(bars: bars, options: opts, targets: tps)
        XCTAssertEqual(markers.count, 2)
        XCTAssertTrue(markers.contains { $0.kind == .optionSurge && $0.date == "2026-12-11" })
        XCTAssertTrue(markers.contains { $0.kind == .ratingUpdate && $0.label.contains("高盛") })
    }

    func testBYOKConfigPersistenceViaSecretStore() async {
        let store = InMemorySecretStore()
        let client = BYOKMarketClient(session: .shared, secrets: store)
        let empty = await client.currentConfig()
        XCTAssertNil(empty)

        await client.saveConfig(provider: .finnhub, apiKey: "fh_test_key_123")
        let saved = await client.currentConfig()
        XCTAssertEqual(saved?.provider, .finnhub)
        XCTAssertEqual(saved?.apiKey, "fh_test_key_123")

        await client.clearConfig()
        let cleared = await client.currentConfig()
        XCTAssertNil(cleared)
    }
}
