import XCTest
@testable import IceBrief

private final class StubURLProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.unknown))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

final class APIClientTests: XCTestCase {
    private var tempCacheDir: URL!
    private var session: URLSession!
    private var client: APIClient!

    override func setUpWithError() throws {
        tempCacheDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("IceBriefTests-\(UUID().uuidString)", isDirectory: true)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        session = URLSession(configuration: config)
        client = APIClient(
            baseURL: URL(string: "https://test.icebrief.local/app/v1")!,
            session: session,
            cacheDirectory: tempCacheDir
        )
    }

    override func tearDownWithError() throws {
        StubURLProtocol.handler = nil
        try? FileManager.default.removeItem(at: tempCacheDir)
    }

    private var sampleTodayJSON: Data {
        """
        {
          "as_of": "2026-12-12T13:00:00Z",
          "date": "2026-12-12",
          "session_label": "12月12日 · 美股盘前雷达",
          "entitlement": { "is_pro": false, "status": "free", "product_id": null, "expires_at": null, "source": "none" },
          "cross_assets": [
            { "key": "GOLD", "name": "现货黄金", "price": 2684.5, "change": 24.5, "change_pct": 0.92, "display_value": "$2,685", "delta_text": "+0.92%", "tone": "up", "source": "COMEX", "as_of": "2026-12-12T12:00:00Z", "is_delayed_reference": true }
          ],
          "ice_index": {
            "scale_version": 3,
            "min_temperature": -50.0,
            "max_temperature": 50.0,
            "day": "2026-12-12",
            "composite_temperature": 15.7,
            "band": "偏暖 · 走强",
            "plain_summary": "风险偏好强劲，多头趋势主导",
            "percentile_90d": 68,
            "dispersion_std": 8.4,
            "dispersion_label": "温和分化",
            "macro_ice_bed": {
              "temperature": 14.2,
              "status_label": "宽松托底",
              "nfci": -0.42,
              "dfii10": 1.85,
              "net_liquidity_4w_b": 65.0,
              "spread_vs_market": -1.5,
              "summary": "联储 NFCI -0.42 · 净流动性4周 +65B（宽松托底）",
              "regime_note": "底层流动性宽松托底，支撑风险偏好稳步扩张"
            },
            "ai_chain_overlay": {
              "temperature": 21.4,
              "band": "偏暖 · 走强",
              "spread_vs_market": 5.7,
              "spread_label": "与大盘步调一致",
              "regime_label": "全链景气主升",
              "breadth_label": "20/27 环节偏暖 · 6/8 层共振",
              "warm_segments": 20,
              "active_segments": 27,
              "warm_layers": 6,
              "active_layers": 8,
              "active_tickers": 108,
              "pulse_temperature": 9.0,
              "pulse_label": "今日盘前脉冲 +9°",
              "scale_mode": "bottom_up_us_ai_chain",
              "hottest_layer": "应用与端侧",
              "coldest_layer": "原材料",
              "hottest_segment": "网络安全",
              "coldest_segment": "铜/稀土",
              "summary": "AI 8 层全链 +21.4°（全链景气主升），较大盘 +5.7°（与大盘步调一致）"
            },
            "facets": [
              { "key": "momentum", "label": "趋势动量", "temperature": 20.0, "weight": 0.15, "baseline_30d": 12.0, "summary": "SPY 站上 125 日线" },
              { "key": "breadth", "label": "市场广度", "temperature": 18.0, "weight": 0.20, "baseline_30d": 10.0, "summary": "8/11 行业站上 50 日线" },
              { "key": "volatility", "label": "波动结构", "temperature": 14.0, "weight": 0.20, "baseline_30d": 8.0, "summary": "VIX 14.8" },
              { "key": "credit", "label": "信用偏好", "temperature": 16.0, "weight": 0.15, "baseline_30d": 10.0, "summary": "HYG/IEI 全收益走强" },
              { "key": "cyclical", "label": "周期轮动", "temperature": 15.0, "weight": 0.15, "baseline_30d": 9.0, "summary": "XLY/XLP 与 IWM 偏强" },
              { "key": "speculation", "label": "投机拥挤", "temperature": 11.0, "weight": 0.15, "baseline_30d": 6.0, "summary": "SPHB/SPLV 温和升温" }
            ],
            "cracks": []
          },
          "watchlist_count": 2,
          "watchlist_radar": [
            { "symbol": "NVDA", "name": "英伟达", "segment": "GPU/加速器", "headline": "NVDA · 异动 4.2x", "detail": "期权 Call 偏向 74%", "category": "option", "badge": "Call 偏向", "delta_text": "4.2x", "tone": "bull", "timestamp_label": "2026-12-12" }
          ],
          "premarket_focus": {
            "date": "2026-12-12",
            "headline": "算力链走强",
            "mood": "偏分化",
            "summary": "芯片与存储延续活跃",
            "move_count": 1,
            "highlights": [
              { "symbol": "NVDA", "name": "英伟达", "segment": "GPU/加速器", "price": 188.63, "change_pct": 1.91, "reason": "机柜租赁讨论", "source": "CNBC", "url": "https://www.cnbc.com/nvda" }
            ],
            "news": []
          },
          "option_radar": {
            "date": "2026-12-11",
            "market_cp": 1.48,
            "market_cp_base": 1.20,
            "market_vol_x": 1.35,
            "strong_count": 4,
            "ai_strong_count": 3,
            "top": []
          },
          "ratings_brief": { "day": "2026-12-12", "items": [] },
          "macro_pulse_preview": [],
          "featured_digests": [],
          "disclaimer": "仅提供公开市场统计、产业链结构与公开摘要，不构成任何个性化投资建议。"
        }
        """.data(using: .utf8)!
    }

    func testETag304UsesCachedResponseAndOfflineDegradesToStaleCache() async throws {
        var callCount = 0
        let payload = sampleTodayJSON
        StubURLProtocol.handler = { req in
            callCount += 1
            if callCount == 1 {
                XCTAssertEqual(req.url?.query, "watch=NVDA,TSM")
                XCTAssertNil(req.value(forHTTPHeaderField: "If-None-Match"))
                let resp = HTTPURLResponse(
                    url: req.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: ["ETag": "W/\"etag-v1\"", "Content-Type": "application/json"]
                )!
                return (resp, payload)
            } else if callCount == 2 {
                XCTAssertEqual(req.value(forHTTPHeaderField: "If-None-Match"), "W/\"etag-v1\"")
                let resp = HTTPURLResponse(
                    url: req.url!,
                    statusCode: 304,
                    httpVersion: nil,
                    headerFields: ["ETag": "W/\"etag-v1\""]
                )!
                return (resp, Data())
            } else {
                throw URLError(.notConnectedToInternet)
            }
        }

        // 1. 首次 200 拉取并写入磁盘缓存
        let first = try await client.fetchToday(watch: ["nvda", "tsm"])
        XCTAssertFalse(first.isStale)
        XCTAssertEqual(first.etag, "W/\"etag-v1\"")
        XCTAssertEqual(first.value.iceIndex.compositeTemperature, 15.7, accuracy: 0.05)
        XCTAssertEqual(first.value.iceIndex.macroIceBed?.statusLabel, "宽松托底")
        XCTAssertEqual(first.value.iceIndex.macroIceBed?.netLiquidity4wB ?? 0, 65.0, accuracy: 0.01)
        XCTAssertEqual(first.value.iceIndex.aiChainOverlay?.scaleMode, "bottom_up_us_ai_chain")
        XCTAssertEqual(first.value.iceIndex.aiChainOverlay?.regimeLabel, "全链景气主升")
        XCTAssertEqual(first.value.iceIndex.aiChainOverlay?.activeTickers, 108)
        XCTAssertEqual(first.value.watchlistRadar.first?.symbol, "NVDA")

        // 2. 二次请求携带 If-None-Match，命中 304 返回非陈旧缓存
        let second = try await client.fetchToday(watch: ["NVDA", "TSM"])
        XCTAssertFalse(second.isStale)
        XCTAssertEqual(second.value.date, "2026-12-12")

        // 3. 第三次断网，自动降级到磁盘缓存并标记 isStale = true
        let offline = try await client.fetchToday(watch: ["NVDA", "TSM"])
        XCTAssertTrue(offline.isStale)
        XCTAssertEqual(offline.value.crossAssets.first?.key, "GOLD")
    }

    func testOfflineWithoutCacheThrowsOfflineError() async {
        StubURLProtocol.handler = { _ in
            throw URLError(.notConnectedToInternet)
        }
        do {
            _ = try await client.fetchIceLab()
            XCTFail("无缓存断网应当抛出 APIError.offline")
        } catch let err as APIError {
            XCTAssertEqual(err, .offline)
        } catch {
            XCTFail("异常类型不符合预期: \(error)")
        }
    }

    func testBearerAndStoreKitHeadersAreAttached() async throws {
        await client.configureAuth(
            bearerToken: { "test-jwt-token" },
            transactionJWS: { "apple-jws-sample" }
        )
        let payload = sampleTodayJSON
        StubURLProtocol.handler = { req in
            XCTAssertEqual(req.value(forHTTPHeaderField: "Authorization"), "Bearer test-jwt-token")
            XCTAssertEqual(req.value(forHTTPHeaderField: "X-Apple-Transaction-JWS"), "apple-jws-sample")
            let resp = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (resp, payload)
        }
        let res = try await client.fetchToday()
        XCTAssertEqual(res.value.watchlistCount, 2)
    }

    func testSnakeCaseKeyConversionPreservesNumericSuffixes() {
        XCTAssertEqual(APIClient.camelCaseKey(fromSnakeCase: "baseline_30d"), "baseline30d")
        XCTAssertEqual(APIClient.camelCaseKey(fromSnakeCase: "percentile_90d"), "percentile90d")
        XCTAssertEqual(APIClient.camelCaseKey(fromSnakeCase: "history_30d"), "history30d")
        XCTAssertEqual(APIClient.camelCaseKey(fromSnakeCase: "series_30d"), "series30d")
        XCTAssertEqual(APIClient.camelCaseKey(fromSnakeCase: "chg_24h"), "chg24h")
        XCTAssertEqual(APIClient.camelCaseKey(fromSnakeCase: "vol_24h"), "vol24h")
        XCTAssertEqual(APIClient.camelCaseKey(fromSnakeCase: "spread_2s10s"), "spread2s10s")
        XCTAssertEqual(APIClient.camelCaseKey(fromSnakeCase: "is_delayed_reference"), "isDelayedReference")
        XCTAssertEqual(APIClient.camelCaseKey(fromSnakeCase: "us10y"), "us10y")
        XCTAssertEqual(APIClient.camelCaseKey(fromSnakeCase: "melt_rate_1d"), "meltRate1d")
        XCTAssertEqual(APIClient.camelCaseKey(fromSnakeCase: "melt_rate_5d"), "meltRate5d")
    }

    func testStockLogoURLAndInstantDiskCacheHit() async throws {
        XCTAssertEqual(
            AppConfig.stockLogoURL(for: " nvda ")?.absoluteString,
            "https://ima-research-options.wenjinuu.workers.dev/app/v1/logo/NVDA"
        )
        XCTAssertEqual(
            AppConfig.stockLogoURL(for: "688981.SH")?.absoluteString,
            "https://ima-research-options.wenjinuu.workers.dev/app/v1/logo/688981.SH"
        )
        XCTAssertNil(AppConfig.stockLogoURL(for: "   "))

        let payload = sampleTodayJSON
        StubURLProtocol.handler = { req in
            (HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, payload)
        }
        let miss = await client.cachedToday(watch: ["NVDA"])
        XCTAssertNil(miss)
        _ = try await client.fetchToday(watch: ["NVDA"])
        let hit = await client.cachedToday(watch: ["NVDA"])
        XCTAssertEqual(hit?.date, "2026-12-12")
    }

    func testStockLogoSVGRasterizationWithGradient() {
        let svg = """
        <svg width="56" height="56" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 56 56">
          <defs>
            <linearGradient id="g0" x1="0" y1="0" x2="56" y2="56" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#1694EE"/>
              <stop offset="100%" stop-color="#0EBAB0"/>
            </linearGradient>
          </defs>
          <path fill="url(#g0)" d="M0 0h56v56H0z"/>
          <path fill="#FFFFFF" d="M16 16h24v24H16z"/>
        </svg>
        """
        let img = StockLogoStore.renderSVGImage(data: Data(svg.utf8), pointSize: 48, scale: 3.0)
        XCTAssertNotNil(img)
        XCTAssertEqual(img?.cgImage?.width, 144)
        XCTAssertEqual(img?.cgImage?.height, 144)
    }

    func testDailyReportURLAndBilingualStockNewsDecoding() throws {
        XCTAssertEqual(
            AppConfig.dailyReportHTMLURL(kind: "premarket", date: "2026-12-11")?.absoluteString,
            "https://ima-research-options.wenjinuu.workers.dev/app/v1/reports/premarket/2026-12-11"
        )
        XCTAssertEqual(
            AppConfig.dailyReportHTMLURL(kind: "option")?.absoluteString,
            "https://ima-research-options.wenjinuu.workers.dev/app/v1/reports/option/latest"
        )
        XCTAssertEqual(
            AppConfig.dailyReportHTMLURL(kind: "research", date: "2026-12-11")?.absoluteString,
            "https://ima-research-options.wenjinuu.workers.dev/app/v1/reports/research/2026-12-11"
        )
        XCTAssertNil(AppConfig.dailyReportHTMLURL(kind: "invalid"))

        let json = """
        {
          "id": "news-1",
          "headline": "NVIDIA expands rack supply with cloud partners",
          "headline_zh": "英伟达与云厂商扩大机柜供应合作",
          "summary": "Cloud providers lock capacity.",
          "summary_zh": "云服务商锁定多年产能。",
          "lang": "en",
          "source": "Reuters",
          "published_at": "2026-12-12T08:00:00Z",
          "time_label": "12-12",
          "tag": "公司要闻",
          "url": "https://www.reuters.com/technology/nvda"
        }
        """.data(using: .utf8)!
        let dec = JSONDecoder()
        dec.keyDecodingStrategy = .custom { path in
            let raw = path.last?.stringValue ?? ""
            struct K: CodingKey {
                var stringValue: String
                var intValue: Int? { nil }
                init(stringValue: String) { self.stringValue = stringValue }
                init?(intValue: Int) { nil }
            }
            return K(stringValue: APIClient.camelCaseKey(fromSnakeCase: raw))
        }
        let item = try dec.decode(StockNewsItemDTO.self, from: json)
        XCTAssertEqual(item.headlineZh, "英伟达与云厂商扩大机柜供应合作")
        XCTAssertEqual(item.summaryZh, "云服务商锁定多年产能。")
        XCTAssertTrue(item.isEnglishSource)
    }

    func testFlashesEndpointDecodingAndDiskCache() async throws {
        let payload = """
        {
          "as_of": "2026-12-13T12:00:00Z",
          "total": 1,
          "items": [
            {
              "id": "fl_sec_nvda_1",
              "published_at": "2026-12-13T11:55:00Z",
              "time_label": "5分钟前",
              "source": "SEC EDGAR",
              "source_kind": "sec",
              "tier": "P0",
              "lang": "en",
              "headline": "NVIDIA Corp (NVDA) files Form 8-K: 财报业绩",
              "headline_zh": "英伟达提交 8-K 财报业绩披露",
              "summary": "Item 2.02 Results of Operations",
              "summary_zh": "Item 2.02 季度经营业绩披露",
              "tickers": ["NVDA"],
              "tags": ["SEC 8-K", "财报业绩"],
              "url": "https://www.sec.gov/Archives/edgar/data/1045810/nvda-8k.htm",
              "in_watchlist": true
            }
          ],
          "disclaimer": "仅提供公开市场统计、产业链结构与公开摘要，不构成任何个性化投资建议。"
        }
        """.data(using: .utf8)!

        StubURLProtocol.handler = { req in
            XCTAssertEqual(req.url?.path, "/app/v1/flashes")
            XCTAssertEqual(req.url?.query, "watch=NVDA,TSM")
            let resp = HTTPURLResponse(
                url: req.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["ETag": "W/\"fl-1\""]
            )!
            return (resp, payload)
        }

        let miss = await client.cachedFlashes(watch: ["NVDA", "TSM"])
        XCTAssertNil(miss)

        let res = try await client.fetchFlashes(watch: ["NVDA", "TSM"])
        XCTAssertEqual(res.value.total, 1)
        XCTAssertEqual(res.value.items[0].sourceKindLabel, "SEC 公告")
        XCTAssertEqual(res.value.items[0].headlineZh, "英伟达提交 8-K 财报业绩披露")
        XCTAssertTrue(res.value.items[0].inWatchlist)
        XCTAssertEqual(res.value.items[0].tickers, ["NVDA"])

        let hit = await client.cachedFlashes(watch: ["NVDA", "TSM"])
        XCTAssertEqual(hit?.items.first?.id, "fl_sec_nvda_1")
    }

    func testPhaseABSegmentLinkageImportantAlertsAndClusteredFlashesDecoding() async throws {
        let todayPayload = """
        {
          "as_of": "2026-12-13T13:00:00Z",
          "date": "2026-12-13",
          "session_label": "12月13日 · 美股盘前雷达",
          "entitlement": { "is_pro": false, "status": "free", "product_id": null, "expires_at": null, "source": "none" },
          "cross_assets": [],
          "ice_index": {
            "scale_version": 3,
            "day": "2026-12-13",
            "composite_temperature": 16.2,
            "band": "偏暖 · 走强",
            "percentile_90d": 70,
            "dispersion_std": 6.1,
            "dispersion_label": "共识一致",
            "facets": [],
            "cracks": []
          },
          "watchlist_count": 1,
          "followed_segments": ["光模块", "存储"],
          "important_alerts": [
            {
              "id": "fl_cluster_1",
              "cluster_id": "cl_cohr_800g",
              "published_at": "2026-12-13T12:40:00Z",
              "time_label": "20分钟前",
              "source": "SEC EDGAR",
              "source_kind": "sec",
              "source_count": 3,
              "sources": ["SEC EDGAR", "CNBC", "Bloomberg"],
              "importance_score": 88,
              "tier": "P0",
              "lang": "en",
              "headline": "Coherent expands 800G optical transceiver capacity for AI data centers",
              "headline_zh": "Coherent 扩建面向 AI 数据中心的 800G 光模块产能",
              "summary": "",
              "summary_zh": "",
              "tickers": ["COHR"],
              "segments": ["光模块"],
              "layers": ["网络互联"],
              "tags": ["SEC 8-K"],
              "url": "https://www.sec.gov/Archives/edgar/data/820318/cohr-8k.htm",
              "in_watchlist": false,
              "in_followed_segment": true,
              "matched_segments": ["光模块"]
            }
          ],
          "watchlist_radar": [
            {
              "symbol": "光模块",
              "name": "光模块",
              "segment": "光模块",
              "headline": "Coherent 扩建 800G 光模块产能",
              "detail": "关注行业 · SEC EDGAR · 3 源共振",
              "category": "flash",
              "match_kind": "followed_segment",
              "segment_match": "光模块",
              "badge": "关注行业",
              "delta_text": "3源",
              "tone": "bull",
              "timestamp_label": "20分钟前",
              "url": "https://www.sec.gov/Archives/edgar/data/820318/cohr-8k.htm",
              "source_count": 3
            },
            {
              "symbol": "NVDA",
              "name": "英伟达",
              "segment": "GPU/加速器",
              "headline": "HBM4 供应紧张加剧",
              "detail": "同链传导（GPU/加速器） · Bloomberg",
              "category": "flash",
              "match_kind": "chain_ripple",
              "segment_match": "GPU/加速器",
              "badge": "同链传导",
              "delta_text": "2源",
              "tone": "neutral",
              "timestamp_label": "30分钟前",
              "url": "https://www.bloomberg.com/news/hbm4",
              "source_count": 2
            }
          ],
          "premarket_focus": {
            "date": "2026-12-13",
            "headline": "",
            "mood": "",
            "summary": "",
            "move_count": 0,
            "highlights": [],
            "news": []
          },
          "option_radar": {
            "date": "2026-12-12",
            "market_cp": 1.2,
            "market_cp_base": 1.1,
            "market_vol_x": 1.1,
            "strong_count": 0,
            "ai_strong_count": 0,
            "top": []
          },
          "ratings_brief": { "day": "2026-12-13", "items": [] },
          "macro_pulse_preview": [],
          "featured_digests": [],
          "flashes": [
            {
              "id": "fl_pulse_1",
              "published_at": "2026-12-13T12:15:00Z",
              "time_label": "45分钟前",
              "source": "Polymarket",
              "source_kind": "pulse",
              "source_count": 1,
              "importance_score": 56,
              "tier": "P1",
              "lang": "en",
              "headline": "Fed June rate cut odds jump +11pp",
              "headline_zh": "美联储 6 月降息概率 24 小时跃升 +11pp",
              "summary": "",
              "summary_zh": "",
              "tickers": [],
              "segments": [],
              "layers": [],
              "tags": ["宏观概率"],
              "url": "https://polymarket.com/event/fed-june",
              "in_watchlist": false,
              "in_followed_segment": false,
              "matched_segments": []
            }
          ],
          "disclaimer": "仅提供公开市场统计、产业链结构与公开摘要，不构成任何个性化投资建议。"
        }
        """.data(using: .utf8)!

        StubURLProtocol.handler = { req in
            let components = URLComponents(url: req.url!, resolvingAgainstBaseURL: false)
            let items = Dictionary(uniqueKeysWithValues: (components?.queryItems ?? []).map { ($0.name, $0.value ?? "") })
            XCTAssertEqual(items["watch"], "NVDA")
            XCTAssertEqual(items["segments"], "光模块,存储")
            let resp = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (resp, todayPayload)
        }

        let res = try await client.fetchToday(watch: ["NVDA"], segments: ["光模块", "存储"])
        XCTAssertEqual(res.value.followedSegments, ["光模块", "存储"])
        XCTAssertEqual(res.value.importantAlerts?.count, 1)

        let alert = try XCTUnwrap(res.value.importantAlerts?.first)
        XCTAssertEqual(alert.clusterId, "cl_cohr_800g")
        XCTAssertEqual(alert.resolvedSourceCount, 3)
        XCTAssertEqual(alert.sources, ["SEC EDGAR", "CNBC", "Bloomberg"])
        XCTAssertEqual(alert.importanceScore, 88)
        XCTAssertEqual(alert.resolvedSegments, ["光模块"])
        XCTAssertEqual(alert.inFollowedSegment, true)
        XCTAssertTrue(alert.isOfficialPrimary)

        XCTAssertEqual(res.value.watchlistRadar.count, 2)
        XCTAssertEqual(res.value.watchlistRadar[0].matchKind, "followed_segment")
        XCTAssertEqual(res.value.watchlistRadar[0].segmentMatch, "光模块")
        XCTAssertEqual(res.value.watchlistRadar[0].sourceCount, 3)
        XCTAssertEqual(res.value.watchlistRadar[1].matchKind, "chain_ripple")

        let pulse = try XCTUnwrap(res.value.flashes?.first)
        XCTAssertEqual(pulse.sourceKindLabel, "赔率脉冲")
        XCTAssertFalse(pulse.isOfficialPrimary)
    }

    func testSECFundamentalsAndOfficialMacroDTODecoding() throws {
        let dec = JSONDecoder()
        dec.keyDecodingStrategy = .custom { path in
            let raw = path.last?.stringValue ?? ""
            struct K: CodingKey {
                var stringValue: String
                var intValue: Int? { nil }
                init(stringValue: String) { self.stringValue = stringValue }
                init?(intValue: Int) { nil }
            }
            return K(stringValue: APIClient.camelCaseKey(fromSnakeCase: raw))
        }

        let secJSON = """
        {
          "has_sec_data": true,
          "as_of": "2026-12-14T12:00:00Z",
          "source": "SEC EDGAR 官方财报 · Wikipedia",
          "profile": {
            "cik": "0001045810",
            "entity_name": "NVIDIA CORP",
            "industry_zh": "半导体与集成电路",
            "sic_description": "Semiconductors & Related Devices",
            "exchange": "Nasdaq",
            "fiscal_year_end": "1月31日",
            "headquarters": "Santa Clara, CA",
            "summary_zh": "英伟达总部位于加州，主营 GPU 与 AI 加速计算平台。",
            "wikipedia_url": "https://en.wikipedia.org/wiki/Nvidia"
          },
          "financials": {
            "currency": "USD",
            "period_type": "quarterly",
            "periods": [
              {
                "period_end": "2026-10-25",
                "label": "26 Q3",
                "revenue": 115840000000,
                "gross_profit": 86650000000,
                "gross_margin_pct": 74.8,
                "rd_expense": 7450000000,
                "rd_ratio_pct": 6.4,
                "operating_income": 76000000000,
                "operating_margin_pct": 65.6,
                "net_income": 65290000000,
                "net_margin_pct": 56.4,
                "eps_diluted": 2.7,
                "operating_cash_flow": 45000000000,
                "capex": 1170000000,
                "free_cash_flow": 43830000000,
                "fcf_margin_pct": 37.8,
                "share_buyback": 11200000000,
                "diluted_shares": 24500000000,
                "diluted_shares_yoy_pct": -1.85,
                "revenue_yoy_pct": 103.2,
                "net_income_yoy_pct": 98.5
              }
            ],
            "balance_sheet": {
              "as_of": "2026-10-25",
              "cash_and_short_term": 78211000000,
              "total_debt": 32371000000,
              "net_cash": 45840000000,
              "total_liabilities": 105522000000,
              "stockholders_equity": 266666000000
            }
          },
          "recent_filings": [
            {
              "id": "10-Q-000104581026000101",
              "form": "10-Q",
              "label": "季度财报 10-Q",
              "filing_date": "2026-12-09",
              "report_date": "2026-10-25",
              "description": "10-Q",
              "url": "https://www.sec.gov/Archives/edgar/data/1045810/000104581026000101/nvda-10q.htm"
            }
          ]
        }
        """.data(using: .utf8)!
        let funds = try dec.decode(StockFundamentalsDTO.self, from: secJSON)
        XCTAssertTrue(funds.hasSecData)
        XCTAssertEqual(funds.profile?.industryZh, "半导体与集成电路")
        XCTAssertEqual(funds.financials?.periods.first?.freeCashFlow, 43_830_000_000)
        XCTAssertEqual(funds.financials?.periods.first?.fcfMarginPct ?? 0, 37.8, accuracy: 0.01)
        XCTAssertEqual(funds.financials?.periods.first?.shareBuyback, 11_200_000_000)
        XCTAssertEqual(funds.financials?.periods.first?.dilutedSharesYoyPct ?? 0, -1.85, accuracy: 0.01)
        XCTAssertEqual(funds.financials?.balanceSheet?.cashAndShortTerm, 78_211_000_000)
        XCTAssertEqual(funds.financials?.balanceSheet?.netCash, 45_840_000_000)
        XCTAssertEqual(funds.recentFilings?.first?.form, "10-Q")

        let macroJSON = """
        {
          "as_of": "2026-12-14T12:00:00Z",
          "attribution": "数据来源：纽约联储 Markets API、美联储/财政部/劳工统计局公开序列",
          "yield_curve": {
            "effr": { "date": "2026-12-10", "value": 4.14 },
            "sofr": { "date": "2026-12-11", "value": 4.13 },
            "us2y": { "date": "2026-12-10", "value": 4.78, "delta": 0.0 },
            "us10y": { "date": "2026-12-10", "value": 4.93, "delta": 0.01 },
            "spread_10y2y": { "date": "2026-12-11", "value": 0.14, "delta": -0.01 },
            "real_10y": { "date": "2026-12-10", "value": 2.80, "delta": -0.01 },
            "spread_series_30d": [{ "date": "2026-12-11", "value": 0.14 }]
          },
          "liquidity": {
            "as_of": "2026-12-09",
            "fed_assets_t": 6.743,
            "tga_b": 867.52,
            "on_rrp_b": 0.38,
            "net_liquidity_t": 5.875,
            "net_delta_4w_b": 31.0,
            "series_12w": [{ "date": "2026-12-09", "net_t": 5.875, "fed_assets_t": 6.743, "tga_b": 867.52, "rrp_b": 0.28 }]
          },
          "fundamentals": {
            "cpi_yoy": { "date": "2026-11-01", "value": 3.73, "delta": null },
            "core_pce_yoy": { "date": "2026-10-01", "value": 3.26, "delta": 0.12 },
            "unemployment_rate": { "date": "2026-11-01", "value": 4.0, "delta": -0.1 }
          }
        }
        """.data(using: .utf8)!
        let macro = try dec.decode(OfficialMacroDTO.self, from: macroJSON)
        XCTAssertEqual(macro.yieldCurve?.sofr?.value ?? 0, 4.13, accuracy: 0.001)
        XCTAssertEqual(macro.yieldCurve?.spread10y2y?.value ?? 0, 0.14, accuracy: 0.001)
        XCTAssertEqual(macro.liquidity?.netLiquidityT ?? 0, 5.875, accuracy: 0.001)
        XCTAssertEqual(macro.liquidity?.netDelta4wB ?? 0, 31.0, accuracy: 0.01)
        XCTAssertEqual(macro.fundamentals?.corePceYoy?.value ?? 0, 3.26, accuracy: 0.001)
    }

    func testBilingualPolymarketSevenTenorCurveCalendarAndSixCrossAssetsDecoding() throws {
        let dec = JSONDecoder()
        dec.keyDecodingStrategy = .custom { path in
            let raw = path.last?.stringValue ?? ""
            struct K: CodingKey {
                var stringValue: String
                var intValue: Int? { nil }
                init(stringValue: String) { self.stringValue = stringValue }
                init?(intValue: Int) { nil }
            }
            return K(stringValue: APIClient.camelCaseKey(fromSnakeCase: raw))
        }

        // 1. 7 期限美债收益率曲线 + 广义美元 + 官方宏观日历
        let macroV2JSON = """
        {
          "as_of": "2026-12-15T12:00:00Z",
          "attribution": "数据来源：纽约联储 Markets API、美联储/财政部/劳工统计局公开序列",
          "yield_curve": {
            "us2y": { "date": "2026-12-11", "value": 4.74, "delta": -0.02 },
            "us5y": { "date": "2026-12-11", "value": 4.73, "delta": -0.03 },
            "us10y": { "date": "2026-12-11", "value": 4.88, "delta": -0.01 },
            "us20y": { "date": "2026-12-11", "value": 5.30, "delta": 0.01 },
            "us30y": { "date": "2026-12-11", "value": 5.26, "delta": 0.02 },
            "usd_broad": { "date": "2026-12-11", "value": 125.16, "delta": -0.04 },
            "curve_points": [
              { "tenor": "1M", "months": 1, "current": 4.29, "prev_1m": 4.10, "date": "2026-12-11" },
              { "tenor": "3M", "months": 3, "current": 4.37, "prev_1m": 4.32, "date": "2026-12-11" },
              { "tenor": "2Y", "months": 24, "current": 4.74, "prev_1m": 4.88, "date": "2026-12-11" },
              { "tenor": "5Y", "months": 60, "current": 4.73, "prev_1m": 4.98, "date": "2026-12-11" },
              { "tenor": "10Y", "months": 120, "current": 4.88, "prev_1m": 5.15, "date": "2026-12-11" },
              { "tenor": "20Y", "months": 240, "current": 5.30, "prev_1m": 5.52, "date": "2026-12-11" },
              { "tenor": "30Y", "months": 360, "current": 5.26, "prev_1m": 5.47, "date": "2026-12-11" }
            ]
          },
          "calendar": [
            {
              "id": "pce-2026-12-23",
              "date": "2026-12-23",
              "time_et": "08:30 EST",
              "date_bj": "2026-12-23",
              "time_bj": "21:30 北京时间",
              "release_at": "2026-12-23T13:30:00Z",
              "title": "美国 11 月核心 PCE 物价指数",
              "agency": "US BEA",
              "category": "inflation",
              "importance": "P1",
              "source_url": "https://www.bea.gov/news/schedule/full",
              "days_until": 7,
              "countdown_label": "7 天后"
            }
          ]
        }
        """.data(using: .utf8)!
        let macroV2 = try dec.decode(OfficialMacroDTO.self, from: macroV2JSON)
        XCTAssertEqual(macroV2.yieldCurve?.curvePoints?.count, 7)
        XCTAssertEqual(macroV2.yieldCurve?.curvePoints?[4].tenor, "10Y")
        XCTAssertEqual(macroV2.yieldCurve?.curvePoints?[4].prev1m ?? 0, 5.15, accuracy: 0.001)
        XCTAssertEqual(macroV2.yieldCurve?.usdBroad?.value ?? 0, 125.16, accuracy: 0.001)
        XCTAssertEqual(macroV2.calendar?.first?.date, "2026-12-23")
        XCTAssertEqual(macroV2.calendar?.first?.timeEt, "08:30 EST")
        XCTAssertEqual(macroV2.calendar?.first?.dateBj, "2026-12-23")
        XCTAssertEqual(macroV2.calendar?.first?.timeBj, "21:30 北京时间")
        XCTAssertEqual(macroV2.calendar?.first?.displayScheduleText, "2026-12-23 · 21:30 北京时间")
        XCTAssertEqual(macroV2.calendar?.first?.releaseAt, "2026-12-23T13:30:00Z")
        XCTAssertEqual(macroV2.calendar?.first?.daysUntil, 7)
        XCTAssertEqual(macroV2.calendar?.first?.countdownLabel, "7 天后")

        // 2. 双语 Polymarket 预测事件与多选项对比条
        let polyJSON = """
        {
          "id": "fed-jan",
          "slug": "fed-decision-in-january",
          "tag": "美联储",
          "symbol": null,
          "title": "Fed decision in January?",
          "title_zh": "美联储 1 月利率决议",
          "summary": "Market prices 25 bps increase at 76.5%",
          "summary_zh": "市场当前计价加息 25bp 概率 76.5%",
          "lead_label": "25 bps increase",
          "lead_label_zh": "加息 25bp",
          "lead_prob": 76.5,
          "chg_24h": 2.4,
          "vol_24h": 1450000,
          "alert": false,
          "outcomes": [
            { "label": "25 bps increase", "label_zh": "加息 25bp", "prob": 76.5, "chg_24h": 2.4 },
            { "label": "No change", "label_zh": "维持不变", "prob": 21.5, "chg_24h": -2.1 }
          ],
          "url": "https://polymarket.com/event/fed-decision-in-january"
        }
        """.data(using: .utf8)!
        let poly = try dec.decode(PolymarketEventDTO.self, from: polyJSON)
        XCTAssertEqual(poly.displayTitle, "美联储 1 月利率决议")
        XCTAssertEqual(poly.displayLeadLabel, "加息 25bp")
        XCTAssertEqual(poly.displaySummary, "市场当前计价加息 25bp 概率 76.5%")
        XCTAssertEqual(poly.outcomes?.count, 2)
        XCTAssertEqual(poly.outcomes?[1].displayLabel, "维持不变")

        // 3. 宏观预览中文缺省回退原文
        let previewJSON = """
        {
          "slug": "oil-ath",
          "tag": "原油",
          "title": "Crude oil all-time high",
          "lead_label": "December 31, 2027",
          "lead_label_zh": "2027年12月31日",
          "lead_prob": 19.0,
          "chg_24h": -1.2,
          "summary": "Lead 19%",
          "url": "https://polymarket.com/event/oil-ath"
        }
        """.data(using: .utf8)!
        let preview = try dec.decode(MacroOddsPreviewDTO.self, from: previewJSON)
        XCTAssertEqual(preview.displayTitle, "Crude oil all-time high")
        XCTAssertEqual(preview.displayLeadLabel, "2027年12月31日")

        // 4. 冰脉冲副标题显示与 SEC 纯元数据/异常占位过滤
        let goodFlash = FlashItemDTO(
            id: "fl_sub_1",
            publishedAt: "2026-12-16T10:00:00Z",
            timeLabel: "5分钟前",
            source: "SEC EDGAR",
            sourceKind: "sec",
            tier: "P1",
            lang: "en",
            headline: "TSM files SEC Form 6-K",
            headlineZh: "台积电 (TSM) 提交 6-K 外企公告",
            summary: "Shareholders' Meeting Resolutions of TSMC Arizona Corporation",
            summaryZh: "台积电亚利桑那子公司股东会决议公告"
        )
        XCTAssertEqual(goodFlash.displaySummary(mode: .bilingual), "台积电亚利桑那子公司股东会决议公告")
        XCTAssertEqual(goodFlash.displaySummary(mode: .original), "Shareholders' Meeting Resolutions of TSMC Arizona Corporation")

        let metaOnlyFlash = FlashItemDTO(
            id: "fl_sub_2",
            publishedAt: "2026-12-16T10:00:00Z",
            timeLabel: "5分钟前",
            source: "SEC EDGAR",
            sourceKind: "sec",
            tier: "P1",
            lang: "en",
            headline: "UMC files SEC Form 6-K",
            headlineZh: "联电 (UMC) 提交 6-K 外企公告",
            summary: "Filed: 2026-12-16 AccNo: 0001193125-26-498401 Size: 68 KB",
            summaryZh: "无相关财经信息。"
        )
        XCTAssertNil(metaOnlyFlash.displaySummary(mode: .bilingual))
        XCTAssertNil(metaOnlyFlash.displaySummary(mode: .original))
    }
}
