import XCTest
@testable import IceBrief

final class NewsPresentationTests: XCTestCase {
    func testBilingualAndOriginal() {
        let news = FlashItemDTO(id: "release", publishedAt: "2026-12-15T13:30:00.000Z",
                                timeLabel: "刚刚", source: "US BLS", sourceKind: "macro",
                                tier: "P0", lang: "en", headline: "New release", headlineZh: "发布数据",
                                summary: "Prices rose 0.1%", summaryZh: "无法翻译")
        XCTAssertEqual(news.presentation(mode: .bilingual).originalHeadline, news.headline)
        XCTAssertEqual(news.presentation(mode: .original).headline, news.headline)
        XCTAssertNil(news.presentation(mode: .chinese).originalHeadline)
        XCTAssertEqual(news.displaySummary(mode: .chinese), news.summary)
        XCTAssertNotEqual(news.publicationTime, news.timeLabel)
        XCTAssertEqual(NewsPresentation.time("2026-12-15T13:30:00Z", fallback: ""), news.publicationTime)
        let copy = NewsPresentation(headline: news.headline, headlineZh: news.headlineZh,
                                    summary: news.headline, summaryZh: "重复", isEnglish: true,
                                    mode: .chinese, locale: Locale(identifier: "zh-Hant"))
        XCTAssertTrue(copy.headline.contains("數據"))
        XCTAssertNil(copy.summary)
    }

    func testFilteringSeparatesPressReleasesAndPriority() {
        let rows = ["wire", "sec", "macro", "media"].map { kind in
            FlashItemDTO(id: kind, publishedAt: "", timeLabel: "", source: kind, sourceKind: kind,
                         sourceCount: 2, tier: kind == "sec" ? "P0" : "P1", headline: "News", headlineZh: "  ")
        }
        XCTAssertEqual(rows.first?.presentation(mode: .bilingual).headline, "News")
        XCTAssertEqual(FlashFilter.official.apply(to: rows, watch: [], segments: []).map(\.id), ["sec", "macro"])
        XCTAssertEqual(FlashFilter.p0.apply(to: rows, watch: [], segments: []).map(\.id), ["sec"])
        XCTAssertEqual(FlashFilter.macro.apply(to: rows, watch: [], segments: []).map(\.id), ["macro"])
    }

    func testFilingIdentityAndDateOnlySources() {
        let rows = ["a", "b"].map {
            StockNewsItemDTO(id: $0, headline: "Company files SEC Form 6-K", source: "SEC EDGAR",
                             url: "https://www.sec.gov/Archives/edgar/data/" + $0 + ".htm")
        }
        XCTAssertEqual(BYOKStockNewsMerger.merge(official: rows + rows, byok: []), rows)
        XCTAssertEqual(NewsPresentation.time("2026-12-15T05:00:00Z", fallback: "2026-12-15"), "2026-12-15")
    }

    func testSimilarLongHeadlinesRemainDistinct() {
        let rows = ["up 5%", "down 4%"].map {
            StockNewsItemDTO(id: $0, headline: "Quarterly changes in manufacturing orders " + $0, source: "Census")
        }
        XCTAssertEqual(BYOKStockNewsMerger.merge(official: rows, byok: []), rows)
    }
}
