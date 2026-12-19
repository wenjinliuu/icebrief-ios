import XCTest
@testable import IceBrief

private final class InMemorySecretStore: SecretStoring, @unchecked Sendable {
    private var dict: [String: String] = [:]

    func get(_ account: String) -> String? { dict[account] }
    func set(_ value: String, for account: String) -> Bool { dict[account] = value; return true }
    func remove(_ account: String) -> Bool { dict.removeValue(forKey: account); return true }
}

private final class DiskCacheCounterURLProtocol: URLProtocol {
    nonisolated(unsafe) static var requestCount = 0
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.requestCount += 1
        let json = #"{"values":[{"datetime":"2026-12-11","open":"180.0","high":"189.0","low":"179.0","close":"188.5","volume":"50000000"}]}"#.data(using: .utf8)!
        let resp = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: json)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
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

    func testMultiBYOKDualCoreRoutingAndLegacyMigration() async {
        let store = InMemorySecretStore()
        // 模拟老用户单 Key（Massive）平滑迁移
        _ = store.set("massive", for: KeychainKeys.byokProvider)
        _ = store.set("legacy_ms_key", for: KeychainKeys.byokAPIKey)

        let client = BYOKMarketClient(session: .shared, secrets: store)
        let migrated = await client.multiConfig()
        XCTAssertEqual(migrated.massiveKey, "legacy_ms_key")
        XCTAssertEqual(migrated.primaryChartProvider, .massive)
        XCTAssertEqual(migrated.newsProvider?.provider, .massive)
        XCTAssertNil(migrated.quoteProvider)

        // 升级到推荐双核（Finnhub + Twelve Data），校验各能力零浪费分工
        await client.saveMultiConfig(BYOKMultiConfig(
            finnhubKey: "fh_key_1",
            twelveDataKey: "td_key_1",
            massiveKey: "ms_key_1"
        ))
        let dual = await client.multiConfig()
        XCTAssertEqual(dual.primaryChartProvider, .twelveData, "日 K 线应优先走 Twelve Data（800/天）")
        XCTAssertEqual(dual.chartProvidersOrdered.map(\.provider), [.twelveData, .massive], "Twelve Data 失败时应回退 Massive")
        XCTAssertEqual(dual.quoteProvider?.provider, .finnhub, "实时价应优先走 Finnhub（60/分），节省 Twelve Data 额度")
        XCTAssertEqual(dual.newsProvider?.provider, .finnhub, "公司新闻应优先走 Finnhub")
        XCTAssertEqual(dual.statusSummary, "Finnhub + Twelve Data 双核")

        // 仅配 Twelve Data 时，实时价应兜底切到 Twelve Data
        await client.saveMultiConfig(BYOKMultiConfig(twelveDataKey: "td_only"))
        let tdOnly = await client.multiConfig()
        XCTAssertEqual(tdOnly.quoteProvider?.provider, .twelveData)
        XCTAssertNil(tdOnly.newsProvider)
    }

    func testFinnhubFreeEndpointsParsers() throws {
        // 1. Live Quote
        let qData = #"{"c":188.63,"d":3.21,"dp":1.73,"h":190.1,"l":184.5,"o":185.0,"pc":185.42}"#.data(using: .utf8)!
        let q = try XCTUnwrap(BYOKMarketClient.parseFinnhubQuote(qData))
        XCTAssertEqual(q.price, 188.63, accuracy: 0.01)
        XCTAssertEqual(q.changePct ?? 0, 1.73, accuracy: 0.01)
        XCTAssertEqual(q.source, "Finnhub 实时")

        // 2. Company Profile 2
        let pData = #"{"name":"NVIDIA Corp","exchange":"NASDAQ NMS - GLOBAL MARKET","finnhubIndustry":"Semiconductors","ipo":"1999-01-22","marketCapitalization":3450000,"shareOutstanding":24500,"weburl":"https://www.nvidia.com/","country":"US"}"#.data(using: .utf8)!
        let prof = try XCTUnwrap(BYOKMarketClient.parseFinnhubProfile(pData))
        XCTAssertEqual(prof.marketCapM ?? 0, 3450000, accuracy: 1)
        XCTAssertEqual(prof.webUrl, "https://www.nvidia.com/")

        // 3. Key Metrics
        let mData = #"{"metric":{"peTTM":42.5,"forwardPE":31.2,"psTTM":24.8,"pbQuarterly":48.1,"grossMarginTTM":75.2,"netProfitMarginTTM":55.6,"roeTTM":118.4,"revenueGrowthTTMYoy":94.3,"52WeekHigh":212.0,"52WeekLow":96.4,"beta":1.65}}"#.data(using: .utf8)!
        let met = try XCTUnwrap(BYOKMarketClient.parseFinnhubMetrics(mData))
        XCTAssertEqual(met.peTTM ?? 0, 42.5, accuracy: 0.01)
        XCTAssertEqual(met.week52High ?? 0, 212.0, accuracy: 0.01)
        XCTAssertEqual(met.roeTTM ?? 0, 118.4, accuracy: 0.01)

        // 4. Recommendation Trends
        let rData = #"[{"period":"2026-11-01","strongBuy":20,"buy":25,"hold":5,"sell":1,"strongSell":0},{"period":"2026-12-01","strongBuy":24,"buy":26,"hold":4,"sell":0,"strongSell":0}]"#.data(using: .utf8)!
        let rec = try XCTUnwrap(BYOKMarketClient.parseFinnhubRecommendation(rData))
        XCTAssertEqual(rec.period, "2026-12-01")
        XCTAssertEqual(rec.bullishCount, 50)
        XCTAssertEqual(rec.total, 54)

        // 5. Insider Sentiment
        let insData = #"{"data":[{"year":2026,"month":10,"change":-12000,"mspr":-18.5},{"year":2026,"month":11,"change":30000,"mspr":42.5}]}"#.data(using: .utf8)!
        let ins = try XCTUnwrap(BYOKMarketClient.parseFinnhubInsiderSentiment(insData))
        XCTAssertEqual(ins.latestPeriod, "2026-11")
        XCTAssertEqual(ins.netChangeShares, 18000, accuracy: 1)
        XCTAssertEqual(ins.avgMspr, 12.0, accuracy: 0.01)

        // 6. Earnings Calendar
        let earnData = #"{"earningsCalendar":[{"date":"2027-02-24","hour":"amc","epsEstimate":2.85,"revenueEstimate":122000000000,"quarter":4,"year":2027}]}"#.data(using: .utf8)!
        let earn = try XCTUnwrap(BYOKMarketClient.parseFinnhubUpcomingEarnings(earnData))
        XCTAssertEqual(earn.date, "2027-02-24")
        XCTAssertEqual(earn.sessionLabel, "盘后发布")
        XCTAssertEqual(earn.epsEstimate ?? 0, 2.85, accuracy: 0.01)
    }

    func testTwelveDataDailyBarsTradingDayDiskCachePreventsDuplicateFetch() async throws {
        DiskCacheCounterURLProtocol.requestCount = 0
        let cfg = URLSessionConfiguration.ephemeral
        cfg.protocolClasses = [DiskCacheCounterURLProtocol.self]
        let session = URLSession(configuration: cfg)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("BYOKDiskCache-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let secrets = InMemorySecretStore()
        let fixedNow = Date(timeIntervalSince1970: 1797254400) // 2026-12-14

        // 第一个实例拉取并落盘
        let c1 = BYOKMarketClient(session: session, secrets: secrets, cacheDirectory: dir)
        await c1.saveMultiConfig(BYOKMultiConfig(twelveDataKey: "td_demo_key"))
        let bars1 = try await c1.fetchBars(symbol: "NVDA", range: .threeMonths, now: fixedNow)
        XCTAssertEqual(bars1.count, 1)
        XCTAssertEqual(DiskCacheCounterURLProtocol.requestCount, 1)

        // 模拟 App 重启：全新实例无内存缓存，应直接命中当日磁盘缓存，0 次网络请求
        let c2 = BYOKMarketClient(session: session, secrets: secrets, cacheDirectory: dir)
        let bars2 = try await c2.fetchBars(symbol: "NVDA", range: .threeMonths, now: fixedNow.addingTimeInterval(3600))
        XCTAssertEqual(bars2.first?.close ?? 0, 188.5, accuracy: 0.01)
        XCTAssertEqual(DiskCacheCounterURLProtocol.requestCount, 1, "同交易日重启后必须命中磁盘缓存，不再消耗 Twelve Data 额度")
    }
}
