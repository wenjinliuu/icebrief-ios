import XCTest
@testable import IceBrief

final class StockValuationTests: XCTestCase {
    private func evaluate(
        currency: String = "USD", periodType: String = "quarterly",
        dates: [String] = ["2026-03-31", "2026-06-30", "2026-09-30", "2026-12-31"],
        earnings: [Double?] = [1, 2, 3, 4], price: Double? = 200, day: String = "2027-02-14T21:00:00Z",
        provider: Double? = nil, mapped: Bool = false
    ) throws -> StockValuation {
        let periods = try zip(dates, earnings).map { date, eps in
            let encoded = try JSONEncoder().encode(eps)
            let value = String(decoding: encoded, as: UTF8.self)
            let raw = #"{"periodEnd":"\#(date)","label":"Q","epsDiluted":\#(value)}"#
            return try JSONDecoder().decode(StockFinancialPeriodDTO.self, from: Data(raw.utf8))
        }
        let facts = StockFinancialsDTO(currency: currency, periodType: periodType, periods: Array(periods.reversed()), balanceSheet: nil)
        return StockValuation(financials: facts, price: price, priceDay: day, providerPE: provider, mappedListing: mapped)
    }

    func testReferenceUsesFourConsecutiveQuartersAndCurrentPrice() throws {
        let value = try evaluate()
        XCTAssertEqual(value.dilutedEPS, 10)
        XCTAssertEqual(value.pe, 20)
        XCTAssertTrue(value.usesReferencePE)
        XCTAssertEqual(value.latest?.periodEnd, "2026-12-31")
        XCTAssertNil(try evaluate(price: nil).pe)
        XCTAssertNil(try evaluate(price: .nan).pe)
        XCTAssertNil(try evaluate(price: -10).pe)
    }

    func testRejectsIncompatibleAndIncompletePeriods() throws {
        XCTAssertNil(try evaluate(currency: "TWD").pe)
        XCTAssertNil(try evaluate(periodType: "annual").pe)
        XCTAssertNil(try evaluate(earnings: [1, 2, 3]).pe)
        XCTAssertNil(try evaluate(earnings: [1, nil, 3, 4]).pe)
        XCTAssertNil(try evaluate(dates: ["2025-12-31", "2026-06-30", "2026-09-30", "2026-12-31"]).pe)
        XCTAssertNil(try evaluate(day: "2028-01-01").pe)
        XCTAssertNil(try evaluate(day: "2026-12-01").pe)
        XCTAssertNil(try evaluate(mapped: true).pe)
    }

    func testProviderTakesPriorityAndLossesHaveNoPositiveMultiple() throws {
        let value = try evaluate(provider: 25.2)
        XCTAssertEqual(value.pe, 25.2)
        XCTAssertFalse(value.usesReferencePE)
        XCTAssertNil(try evaluate(provider: -1).pe)
        XCTAssertNil(try evaluate(earnings: [-5, 1, 2, 1]).pe)
        XCTAssertNil(try evaluate(earnings: [0.1, 0.2, -0.3, 0]).pe)
    }

    func testPartialProviderResponseDoesNotRelabelAnnualValues() throws {
        let data = Data(#"{"metric":{"forwardPE":21.5,"peNormalizedAnnual":19.8}}"#.utf8)
        let metrics = try XCTUnwrap(BYOKMarketClient.parseFinnhubMetrics(data))
        XCTAssertEqual(metrics.forwardPE, 21.5)
        XCTAssertNil(metrics.peTTM)
        var enrichment = BYOKStockEnrichment()
        enrichment.metrics = metrics
        XCTAssertFalse(enrichment.hasRangeOrConsensus)
    }
}
