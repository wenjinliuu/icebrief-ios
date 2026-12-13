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

    func testBYOKCompanyNewsParsersAndSecurity() throws {
        // Finnhub company-news（主流权威媒体应排在前面，非 HTTPS 链接置空）
        let fhData = """
        [
          {"id":1,"headline":"Small blog talks about NVDA rumors","summary":"Blog post","source":"RandomBlog","datetime":1797163200,"url":"http://insecure.example/blog"},
          {"id":2,"headline":"NVIDIA secures next-gen datacenter supply","summary":"Multi-year capacity deal.","source":"Reuters","datetime":1797160000,"url":"https://www.reuters.com/tech/nvda"}
        ]
        """.data(using: .utf8)!
        let fhNews = try BYOKMarketClient.parseNews(provider: .finnhub, data: fhData)
        XCTAssertEqual(fhNews.count, 2)
        XCTAssertEqual(fhNews[0].source, "Reuters")
        XCTAssertEqual(fhNews[0].url, "https://www.reuters.com/tech/nvda")
        XCTAssertTrue(fhNews[0].isBYOK)
        XCTAssertTrue(fhNews[0].isEnglishSource)
        XCTAssertNil(fhNews[1].url, "非 HTTPS 外链应被过滤")

        // Massive /v2/reference/news
        let msData = """
        {
          "results": [
            {
              "id": "ms-1",
              "title": "TSMC ramps 2nm wafer output ahead of schedule",
              "description": "Leading-edge demand remains strong.",
              "publisher": {"name": "CNBC"},
              "published_utc": "2026-12-13T10:30:00Z",
              "article_url": "https://www.cnbc.com/tsmc-2nm"
            }
          ]
        }
        """.data(using: .utf8)!
        let msNews = try BYOKMarketClient.parseNews(provider: .massive, data: msData)
        XCTAssertEqual(msNews.count, 1)
        XCTAssertEqual(msNews[0].source, "CNBC")
        XCTAssertEqual(msNews[0].timeLabel, "12-13")
        XCTAssertTrue(msNews[0].isBYOK)

        // Twelve Data 无新闻端点，温和返回空数组
        let tdNews = try BYOKMarketClient.parseNews(provider: .twelveData, data: Data("{}".utf8))
        XCTAssertTrue(tdNews.isEmpty)
    }

    func testBYOKStockNewsMergerDeduplicatesByHeadlineAndURL() {
        let official = [
            StockNewsItemDTO(
                id: "sec-1",
                headline: "NVIDIA files Form 8-K announcing datacenter expansion",
                source: "SEC EDGAR",
                tag: "SEC 公告",
                url: "https://www.sec.gov/nvda-8k"
            ),
        ]
        let byok = [
            StockNewsItemDTO(
                id: "byok-dup-url",
                headline: "Duplicate URL story should drop",
                source: "Reuters",
                tag: "BYOK 媒体",
                url: "https://www.sec.gov/nvda-8k"
            ),
            StockNewsItemDTO(
                id: "byok-dup-head",
                headline: "NVIDIA files Form 8-K announcing datacenter expansion!",
                source: "CNBC",
                tag: "BYOK 媒体",
                url: "https://www.cnbc.com/dup"
            ),
            StockNewsItemDTO(
                id: "byok-unique",
                headline: "Hyperscalers raise 2027 AI capex outlook",
                source: "Bloomberg",
                tag: "BYOK 媒体",
                url: "https://www.bloomberg.com/ai-capex"
            ),
        ]

        let merged = BYOKStockNewsMerger.merge(official: official, byok: byok, limit: 8)
        XCTAssertEqual(merged.count, 2)
        XCTAssertEqual(merged[0].id, "sec-1")
        XCTAssertEqual(merged[1].id, "byok-unique")
    }
}
