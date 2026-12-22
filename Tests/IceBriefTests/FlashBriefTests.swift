import XCTest
@testable import IceBrief

final class FlashBriefTests: XCTestCase {
    private func makeDecoder() -> JSONDecoder {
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
        return dec
    }

    func testFlashItemDecodesStructuredBriefAndFallsBackGracefully() throws {
        let dec = makeDecoder()

        let richJSON = """
        {
          "id": "fl_nadella_1",
          "published_at": "2026-12-21T15:40:00Z",
          "updated_at": "2026-12-21T15:50:00Z",
          "time_label": "10分钟前",
          "source": "Bloomberg",
          "source_kind": "media",
          "source_count": 4,
          "sources": ["Bloomberg", "CNBC", "BBC News", "TechCrunch"],
          "source_links": [
            { "source": "Bloomberg", "url": "https://www.bloomberg.com/nadella-4", "title": "Microsoft pledges free AI security audit tools" },
            { "source": "TechCrunch", "url": "https://techcrunch.com/nadella-2", "title": "Microsoft CEO blasts AI labs" }
          ],
          "importance_score": 10.6,
          "tier": "P0",
          "lang": "en",
          "headline": "Microsoft pledges free AI security audit tools after Nadella essay",
          "headline_zh": "微软CEO批评AI安全负担后承诺免费提供Azure安全评估",
          "summary": "",
          "summary_zh": "纳德拉发文批评部分AI实验室制造网络安全危机，微软宣布向Azure企业客户免费提供基础安全评估。",
          "key_points": [
            "微软CEO批评AI安全负担后承诺免费提供Azure安全评估",
            "纳德拉发文称前沿AI模型正对企业构成持续加重的安全治理负担",
            "微软宣布向Azure企业客户免费提供基础AI安全评估工具",
            "OpenAI回应并为自身安全漏洞披露机制辩护",
            "超出三条上限的冗余要点不应保留"
          ],
          "tickers": ["MSFT"],
          "segments": ["网络安全", "前沿大模型"],
          "tags": ["公司动态", "多源共振"],
          "url": "https://www.bloomberg.com/nadella-4",
          "in_watchlist": true
        }
        """.data(using: .utf8)!

        let item = try dec.decode(FlashItemDTO.self, from: richJSON)
        XCTAssertTrue(item.isUpdatedEvent)
        XCTAssertEqual(item.resolvedSourceCount, 4)
        XCTAssertEqual(item.resolvedSourceLinks.count, 2)
        XCTAssertEqual(item.resolvedSourceLinks.first?.source, "Bloomberg")
        XCTAssertEqual(item.resolvedKeyPoints.count, 3, "应剔除与标题重复的要点并限制最多 3 条")
        XCTAssertEqual(item.resolvedKeyPoints.first, "纳德拉发文称前沿AI模型正对企业构成持续加重的安全治理负担")
        XCTAssertEqual(
            item.listPreviewLine(mode: .bilingual),
            "纳德拉发文批评部分AI实验室制造网络安全危机，微软宣布向Azure企业客户免费提供基础安全评估。"
        )

        // 旧格式载荷（无 key_points / source_links / updated_at）向后兼容
        let legacyJSON = """
        {
          "id": "fl_legacy_1",
          "published_at": "2026-12-20T12:00:00Z",
          "time_label": "1小时前",
          "source": "CNBC",
          "source_kind": "media",
          "tier": "P1",
          "lang": "en",
          "headline": "NVIDIA expands supply agreement",
          "headline_zh": "英伟达扩大供应链协议",
          "summary": "",
          "summary_zh": null,
          "tickers": ["NVDA"],
          "tags": ["订单合作"],
          "url": "https://www.cnbc.com/nvda-supply",
          "in_watchlist": false
        }
        """.data(using: .utf8)!

        let legacy = try dec.decode(FlashItemDTO.self, from: legacyJSON)
        XCTAssertFalse(legacy.isUpdatedEvent)
        XCTAssertTrue(legacy.resolvedKeyPoints.isEmpty)
        XCTAssertEqual(legacy.resolvedSourceLinks.count, 1)
        XCTAssertEqual(legacy.resolvedSourceLinks.first?.url, "https://www.cnbc.com/nvda-supply")
        XCTAssertNil(legacy.listPreviewLine(mode: .chinese))
    }

    func testFlashListPreviewFallsBackToFirstKeyPointWhenSummaryEmpty() {
        let flash = FlashItemDTO(
            id: "fl_kp_only",
            publishedAt: "2026-12-21T10:00:00Z",
            timeLabel: "刚刚",
            source: "SEC EDGAR",
            sourceKind: "sec",
            tier: "P0",
            lang: "en",
            headline: "TSM files Form 6-K on Arizona fab",
            headlineZh: "台积电提交亚利桑那晶圆厂6-K公告",
            summary: "",
            summaryZh: nil,
            keyPoints: ["亚利桑那二期厂资本开支预算维持不变，计划2027年量产"],
            tickers: ["TSM"]
        )
        XCTAssertNil(flash.displaySummary(mode: .chinese))
        XCTAssertEqual(flash.listPreviewLine(mode: .chinese), "亚利桑那二期厂资本开支预算维持不变，计划2027年量产")
        XCTAssertNil(flash.listPreviewLine(mode: .original), "原文模式下不应回退展示中文要点")
    }

    func testStockNewsItemShowsSummaryZhWhenRawSummaryIsEmptyAndMapsToBrief() throws {
        let dec = makeDecoder()
        let json = """
        {
          "id": "fl_msft_stock",
          "headline": "Microsoft pledges free AI security audit tools",
          "headline_zh": "微软承诺向Azure企业客户提供免费AI安全评估",
          "summary": "",
          "summary_zh": "纳德拉批评部分实验室制造安全危机后，微软宣布向企业免费提供基础评估。",
          "key_points": [
            "微软将向Azure企业客户免费提供基础AI安全评估工具",
            "OpenAI回应并为自身安全披露机制辩护"
          ],
          "source_links": [
            { "source": "Bloomberg", "url": "https://www.bloomberg.com/msft-1", "title": "Microsoft pledges free AI security audit tools" },
            { "source": "CNBC", "url": "https://www.cnbc.com/msft-2", "title": "Nadella essay draws OpenAI response" }
          ],
          "updated_at": "2026-12-21T15:50:00Z",
          "lang": "en",
          "source": "Bloomberg 等 2 源",
          "published_at": "2026-12-21T15:40:00Z",
          "time_label": "15分钟前",
          "tag": "主流财经",
          "tier": "P0",
          "source_count": 2,
          "tickers": ["MSFT"],
          "segments": ["网络安全"],
          "tags": ["公司动态", "多源共振"],
          "url": "https://www.bloomberg.com/msft-1"
        }
        """.data(using: .utf8)!

        let stockNews = try dec.decode(StockNewsItemDTO.self, from: json)
        XCTAssertEqual(
            stockNews.displaySummary(mode: .chinese),
            "纳德拉批评部分实验室制造安全危机后，微软宣布向企业免费提供基础评估。",
            "媒体快讯 summary 为空时必须正常展示 summaryZh"
        )
        XCTAssertEqual(stockNews.resolvedKeyPoints.count, 2)
        XCTAssertEqual(stockNews.resolvedSourceLinks.count, 2)
        XCTAssertEqual(stockNews.resolvedSourceCount, 2)

        let brief = NewsBriefItem(stockNews: stockNews)
        XCTAssertEqual(brief.badgeTitle, "P0 · 主流财经")
        XCTAssertTrue(brief.isUpdated)
        XCTAssertEqual(brief.displayHeadline(mode: .bilingual), "微软承诺向Azure企业客户提供免费AI安全评估")
        XCTAssertEqual(brief.originalHeadlineForReference(mode: .bilingual), "Microsoft pledges free AI security audit tools")
        XCTAssertEqual(brief.displaySummary(mode: .bilingual), "纳德拉批评部分实验室制造安全危机后，微软宣布向企业免费提供基础评估。")
        XCTAssertEqual(brief.keyPoints.count, 2)
        XCTAssertEqual(brief.sourceLinks.count, 2)
        XCTAssertEqual(brief.tickers, ["MSFT"])
        XCTAssertEqual(brief.segments, ["网络安全"])
    }
}
