import SwiftUI

/// Prefer the provider multiple. The SEC fallback is a reference based on reported
/// quarterly diluted EPS, never an annual EPS, a partial year or an ADR conversion.
struct StockValuation {
    let dilutedEPS: Double?
    let pe: Double?
    let usesReferencePE: Bool
    let latest: StockFinancialPeriodDTO?
    let currency: String?

    init(financials: StockFinancialsDTO?, price: Double?, priceDay: String, providerPE: Double?, mappedListing: Bool) {
        let periods = (financials?.periods ?? []).sorted { $0.periodEnd < $1.periodEnd }
        latest = periods.last
        currency = financials?.currency
        let eps = Self.trailingEPS(periods: periods, financials: financials, priceDay: priceDay)
        dilutedEPS = eps
        if let providerPE {
            pe = providerPE.isFinite && providerPE > 0 ? providerPE : nil
            usesReferencePE = false
        } else if !mappedListing, let price, price.isFinite, price > 0, let eps, eps > 0,
                  (price / eps).isFinite {
            pe = price / eps
            usesReferencePE = true
        } else {
            pe = nil
            usesReferencePE = false
        }
    }

    private static func trailingEPS(
        periods: [StockFinancialPeriodDTO], financials: StockFinancialsDTO?, priceDay: String
    ) -> Double? {
        guard financials?.currency == "USD", financials?.periodType == "quarterly", periods.count >= 4 else { return nil }
        let format = Date.ISO8601FormatStyle().year().month().day()
        guard var next = try? format.parse(String(priceDay.prefix(10))) else { return nil }
        var sum = 0.0
        for (index, quarter) in periods.suffix(4).reversed().enumerated() {
            guard let value = quarter.epsDiluted, value.isFinite,
                  let end = try? format.parse(quarter.periodEnd) else { return nil }
            let days = next.timeIntervalSince(end) / 86_400
            guard (index == 0 ? 0.0...150.0 : 75.0...105.0).contains(days) else { return nil }
            next = end
            sum += value
        }
        // The endpoint reports cents. Round again to avoid a tiny positive residual for zero EPS.
        return sum.isFinite ? (sum * 100).rounded() / 100 : nil
    }
}

struct StockValuationStrip: View {
    let valuation: StockValuation
    let enrichment: BYOKStockEnrichment
    let referenceClose: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @State private var expanded = false

    private struct Field: Identifiable {
        let id: String
        let value: String
        init(_ id: String, _ value: String?) {
            self.id = id
            self.value = value ?? "—"
        }
    }

    private func formatted(_ number: Double?, _ pattern: String) -> String? {
        guard let number, number.isFinite else { return nil }
        return String(format: pattern, number)
    }

    private var summary: [Field] {
        var fields = [Field(valuation.usesReferencePE ? "quote.peRef" : "quote.pe", formatted(valuation.pe, "%.2f×"))]
        if let cap = enrichment.profile?.marketCapM, cap > 0 {
            let value = (cap * 1e6).formatted(.number.notation(.compactName).precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US")))
            fields.append(Field("quote.cap", "$" + value))
        } else {
            fields.append(Field("quote.close", formatted(referenceClose, "$%.2f")))
        }
        if let forward = enrichment.metrics?.forwardPE, forward > 0 {
            fields.append(Field("quote.forward", formatted(forward, "%.2f×")))
        } else {
            fields.append(Field("quote.eps", formatted(valuation.dilutedEPS, "$%.2f")))
        }
        return fields
    }

    private var details: [Field] {
        let m = enrichment.metrics
        let p = valuation.latest
        var fields = [Field]()
        func add(_ label: String, _ value: Double?, _ pattern: String = "%.1f%%") {
            if let text = formatted(value, pattern) { fields.append(Field(label, text)) }
        }
        if (enrichment.profile?.marketCapM ?? 0) > 0 {
            add("quote.close", referenceClose, "$%.2f")
        }
        if (m?.forwardPE ?? 0) > 0 { add("quote.eps", valuation.dilutedEPS, "$%.2f") }
        add("quote.pb", m?.pbQuarterly, "%.2f×")
        add("quote.ps", m?.psTTM, "%.2f×")
        add("quote.roe", m?.roeTTM)
        add("quote.beta", m?.beta, "%.2f")
        add("quote.yield", m?.dividendYield, "%.2f%%")
        add("quote.high", m?.week52High, "$%.2f")
        add("quote.low", m?.week52Low, "$%.2f")
        add("quote.grossTTM", m?.grossMarginTTM)
        add("quote.netTTM", m?.netMarginTTM)
        add("quote.growth", p?.revenueYoyPct ?? m?.revenueGrowthYoy, "%+.1f%%")
        add("quote.profitGrowth", p?.netIncomeYoyPct, "%+.1f%%")
        add("quote.gross", p?.grossMarginPct)
        add("quote.operating", p?.operatingMarginPct)
        add("quote.net", p?.netMarginPct)
        add("quote.fcf", p?.fcfMarginPct)
        if valuation.currency == "USD" { add("quote.periodEPS", p?.epsDiluted, "$%.2f") }
        return fields
    }

    private func grid(_ fields: [Field]) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: type.isAccessibilitySize ? 2 : 3)
        return LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
            ForEach(fields) { field in
                VStack(alignment: .leading, spacing: 3) {
                    Text(LocalizedStringKey(field.id))
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkSecondary)
                    Text(verbatim: field.value)
                        .font(.system(.body, design: .rounded, weight: .bold).monospacedDigit())
                        .foregroundStyle(field.id == "quote.pe" || field.id == "quote.peRef" ? IcePalette.sky : IcePalette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            IceHairline()
            grid(summary)
                .padding(.top, 12)
            if expanded {
                VStack(alignment: .leading, spacing: 12) {
                    let fields = details
                    if !fields.isEmpty { grid(fields) }
                    if let period = valuation.latest {
                        Text("SEC · " + period.periodEnd)
                            .monospacedDigit()
                    }
                    if valuation.usesReferencePE { Text("quote.method") }
                    if enrichment.metrics != nil { Text("quote.provider") }
                    if fields.isEmpty && valuation.pe == nil { Text("quote.missing") }
                }
                .font(.caption)
                .foregroundStyle(IcePalette.inkSecondary)
                .padding(.top, 14)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("stock_metrics_details")
                .transition(.opacity)
            }
            Button {
                withAnimation(reduceMotion ? nil : IceSpring.crisp) { expanded.toggle() }
            } label: {
                HStack(spacing: 5) {
                    Text(expanded ? LocalizedStringKey("quote.less") : LocalizedStringKey("quote.more"))
                    Image(systemName: "chevron.down")
                        .font(.caption2.bold())
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(IcePalette.sky)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: expanded)
            .accessibilityIdentifier("stock_metrics_toggle")
        }
        .padding(.horizontal, 16)
    }
}
