import Charts
import SwiftUI

// MARK: - 1. Company Objective Profile Card (零 Key 云端 SEC + AI 产业链档案)

struct StockCompanyProfileCard: View {
    let profile: StockCompanyProfileDTO
    let sourceLabel: String
    let byokProfile: BYOKCompanyProfile?
    let onOpenURL: (URL) -> Void

    private var metaItems: [(String, String)] {
        var list: [(String, String)] = []
        if let ind = profile.industryZh, !ind.isEmpty {
            list.append(("行业", ind))
        } else if let ind = byokProfile?.industry, !ind.isEmpty {
            list.append(("行业", ind))
        }
        if let ex = byokProfile?.exchange ?? profile.exchange, !ex.isEmpty {
            let shortEx = ex.replacingOccurrences(of: "NASDAQ NMS - GLOBAL MARKET", with: "NASDAQ")
                .replacingOccurrences(of: "NEW YORK STOCK EXCHANGE, INC.", with: "NYSE")
            list.append(("交易所", shortEx))
        }
        if let mc = byokProfile?.marketCapM, mc > 0 {
            list.append(("总市值", formatMillionsUSD(mc)))
        }
        if let hq = profile.headquarters, !hq.isEmpty {
            list.append(("总部", hq))
        }
        if let fy = profile.fiscalYearEnd, !fy.isEmpty {
            list.append(("财年截止", fy))
        }
        if let ipo = byokProfile?.ipo, !ipo.isEmpty {
            list.append(("上市日", ipo))
        }
        return list
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("公司档案与简介", trailingTitle: sourceLabel)

            VStack(alignment: .leading, spacing: 12) {
                if let summary = profile.summaryZh, !summary.isEmpty {
                    Text(summary)
                        .font(.footnote)
                        .foregroundStyle(IcePalette.ink)
                        .lineSpacing(4)
                }

                if !metaItems.isEmpty {
                    IceHairline()
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                        alignment: .leading,
                        spacing: 9
                    ) {
                        ForEach(metaItems, id: \.0) { label, val in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(label)
                                    .font(.system(size: 11))
                                    .foregroundStyle(IcePalette.inkTertiary)
                                Text(val)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(IcePalette.ink)
                                    .lineLimit(1)
                            }
                        }
                    }
                }

                if let rawURL = byokProfile?.webUrl ?? profile.wikipediaUrl, let url = URL(string: rawURL) {
                    IceHairline()
                    Button {
                        onOpenURL(url)
                    } label: {
                        HStack(spacing: 5) {
                            Text(byokProfile?.webUrl != nil ? "访问公司官网" : "查看公开百科参考")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(IcePalette.sky)
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(IcePalette.sky)
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 20, padding: 16)
        }
    }

    private func formatMillionsUSD(_ millions: Double) -> String {
        if millions >= 1_000_000 {
            return String(format: "$%.2fT", millions / 1_000_000)
        } else if millions >= 1_000 {
            return String(format: "$%.1fB", millions / 1_000)
        } else {
            return String(format: "$%.0fM", millions)
        }
    }
}

// MARK: - 2. SEC EDGAR Official GAAP / IFRS Financials Chart Card

private enum FinancialsChartTab: String, CaseIterable, Identifiable {
    case revenueNet = "营收与净利"
    case margins = "利润率"
    case rdAndCash = "研发与现金流"

    var id: String { rawValue }
}

struct StockSecFinancialsCard: View {
    let financials: StockFinancialsDTO
    let filings: [StockSecFilingDTO]
    let onOpenURL: (URL) -> Void

    @State private var chartTab: FinancialsChartTab = .revenueNet
    @State private var selectedPeriodIndex: Int?
    @State private var showAllFilings = false

    private var currencySymbol: String {
        switch financials.currency.uppercased() {
        case "USD": return "$"
        case "TWD": return "NT$"
        case "EUR": return "€"
        case "GBP": return "£"
        case "JPY", "CNY": return "¥"
        case "HKD": return "HK$"
        default: return "\(financials.currency) "
        }
    }

    private var activePeriod: StockFinancialPeriodDTO? {
        if let idx = selectedPeriodIndex, idx >= 0, idx < financials.periods.count {
            return financials.periods[idx]
        }
        return financials.periods.last
    }

    private var tabOptions: [IceLiquidSegmentedBar<FinancialsChartTab>.Option] {
        FinancialsChartTab.allCases.map { .init(id: $0, title: $0.rawValue) }
    }

    var body: some View {
        let periods = financials.periods
        let subtitle = financials.periodType == "annual"
            ? "SEC 年度财报 · \(financials.currency)"
            : "SEC 季度 GAAP · \(financials.currency)"

        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("官方财报趋势", trailingTitle: subtitle)

            VStack(alignment: .leading, spacing: 14) {
                IceLiquidSegmentedBar(selection: $chartTab, options: tabOptions)
                    .onChange(of: chartTab) { _, _ in
                        selectedPeriodIndex = nil
                    }

                if let active = activePeriod {
                    activePeriodMetricsHeader(active)
                }

                switch chartTab {
                case .revenueNet:
                    revenueAndNetIncomeChart(periods)
                case .margins:
                    marginsChart(periods)
                case .rdAndCash:
                    rdAndCashFlowChart(periods)
                }

                if let bs = financials.balanceSheet {
                    IceHairline()
                    balanceSheetSummaryRow(bs)
                }

                if !filings.isEmpty {
                    IceHairline()
                    secFilingsInlineList
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 20, padding: 16)
        }
        .accessibilityIdentifier("stock_sec_financials_card")
    }

    private func activePeriodMetricsHeader(_ p: StockFinancialPeriodDTO) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("\(p.label)（截至 \(p.periodEnd)）")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.inkSecondary)
                Spacer()
                if let yoy = p.revenueYoyPct {
                    IcePillBadge(
                        "营收同比 \(IceFormat.signedPercent(yoy, digits: 1))",
                        color: yoy >= 0 ? IcePalette.sage : IcePalette.coral
                    )
                }
            }

            HStack(spacing: 0) {
                switch chartTab {
                case .revenueNet:
                    metricMiniCol("营收", formatCompact(p.revenue), color: IcePalette.sky)
                    metricMiniCol("净利润", formatCompact(p.netIncome), color: IcePalette.sage)
                    metricMiniCol("摊薄 EPS", p.epsDiluted.map { String(format: "%@%.2f", currencySymbol, $0) } ?? "—", color: IcePalette.ink)
                case .margins:
                    metricMiniCol("毛利率", p.grossMarginPct.map { String(format: "%.1f%%", $0) } ?? "—", color: IcePalette.aqua)
                    metricMiniCol("营业利润率", p.operatingMarginPct.map { String(format: "%.1f%%", $0) } ?? "—", color: IcePalette.sky)
                    metricMiniCol("净利率", p.netMarginPct.map { String(format: "%.1f%%", $0) } ?? "—", color: IcePalette.sage)
                case .rdAndCash:
                    metricMiniCol("研发投入", formatCompact(p.rdExpense), color: IcePalette.wisteria)
                    metricMiniCol("研发占比", p.rdRatioPct.map { String(format: "%.1f%%", $0) } ?? "—", color: IcePalette.indigo)
                    metricMiniCol("自由现金流", formatCompact(p.freeCashFlow), color: IcePalette.sage)
                }
            }
        }
    }

    private func metricMiniCol(_ title: String, _ value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(IcePalette.inkTertiary)
            Text(value)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func revenueAndNetIncomeChart(_ periods: [StockFinancialPeriodDTO]) -> some View {
        Chart {
            ForEach(Array(periods.enumerated()), id: \.element.id) { idx, p in
                if let rev = p.revenue {
                    BarMark(
                        x: .value("期", idx),
                        y: .value("金额", rev / 1e9)
                    )
                    .position(by: .value("口径", "营收"))
                    .foregroundStyle(selectedPeriodIndex == idx ? IcePalette.ink : IcePalette.sky)
                    .cornerRadius(4)
                }
                if let ni = p.netIncome {
                    BarMark(
                        x: .value("期", idx),
                        y: .value("金额", ni / 1e9)
                    )
                    .position(by: .value("口径", "净利润"))
                    .foregroundStyle(ni >= 0 ? IcePalette.sage : IcePalette.coral)
                    .cornerRadius(4)
                }
            }
        }
        .chartXSelection(value: $selectedPeriodIndex)
        .chartXAxis {
            AxisMarks(values: Array(periods.indices)) { val in
                if let idx = val.as(Int.self), idx >= 0, idx < periods.count {
                    AxisValueLabel {
                        Text(periods[idx].label)
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { val in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                    .foregroundStyle(IcePalette.hairline)
                AxisValueLabel {
                    if let d = val.as(Double.self) {
                        Text(String(format: "%.0fB", d))
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }
        }
        .frame(height: 156)
        .sensoryFeedback(.selection, trigger: selectedPeriodIndex)
    }

    private func marginsChart(_ periods: [StockFinancialPeriodDTO]) -> some View {
        Chart {
            ForEach(Array(periods.enumerated()), id: \.element.id) { idx, p in
                if let gm = p.grossMarginPct {
                    LineMark(
                        x: .value("期", idx),
                        y: .value("毛利率", gm),
                        series: .value("指标", "毛利率")
                    )
                    .foregroundStyle(IcePalette.aqua)
                    .lineStyle(StrokeStyle(lineWidth: 2.2))
                    .symbol(.circle)
                    .symbolSize(26)
                }
                if let om = p.operatingMarginPct {
                    LineMark(
                        x: .value("期", idx),
                        y: .value("营业利润率", om),
                        series: .value("指标", "营业利润率")
                    )
                    .foregroundStyle(IcePalette.sky)
                    .lineStyle(StrokeStyle(lineWidth: 2.0))
                }
                if let nm = p.netMarginPct {
                    LineMark(
                        x: .value("期", idx),
                        y: .value("净利率", nm),
                        series: .value("指标", "净利率")
                    )
                    .foregroundStyle(IcePalette.sage)
                    .lineStyle(StrokeStyle(lineWidth: 2.2))
                    .symbol(.circle)
                    .symbolSize(24)
                }
            }
        }
        .chartXSelection(value: $selectedPeriodIndex)
        .chartXAxis {
            AxisMarks(values: Array(periods.indices)) { val in
                if let idx = val.as(Int.self), idx >= 0, idx < periods.count {
                    AxisValueLabel {
                        Text(periods[idx].label)
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { val in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                    .foregroundStyle(IcePalette.hairline)
                AxisValueLabel {
                    if let d = val.as(Double.self) {
                        Text(String(format: "%.0f%%", d))
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }
        }
        .frame(height: 156)
        .sensoryFeedback(.selection, trigger: selectedPeriodIndex)
    }

    private func rdAndCashFlowChart(_ periods: [StockFinancialPeriodDTO]) -> some View {
        Chart {
            ForEach(Array(periods.enumerated()), id: \.element.id) { idx, p in
                if let rd = p.rdExpense {
                    BarMark(
                        x: .value("期", idx),
                        y: .value("金额", rd / 1e9)
                    )
                    .position(by: .value("口径", "研发"))
                    .foregroundStyle(IcePalette.wisteria)
                    .cornerRadius(4)
                }
                if let fcf = p.freeCashFlow {
                    BarMark(
                        x: .value("期", idx),
                        y: .value("金额", fcf / 1e9)
                    )
                    .position(by: .value("口径", "自由现金流"))
                    .foregroundStyle(fcf >= 0 ? IcePalette.sage : IcePalette.coral)
                    .cornerRadius(4)
                }
            }
        }
        .chartXSelection(value: $selectedPeriodIndex)
        .chartXAxis {
            AxisMarks(values: Array(periods.indices)) { val in
                if let idx = val.as(Int.self), idx >= 0, idx < periods.count {
                    AxisValueLabel {
                        Text(periods[idx].label)
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { val in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                    .foregroundStyle(IcePalette.hairline)
                AxisValueLabel {
                    if let d = val.as(Double.self) {
                        Text(String(format: "%.0fB", d))
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }
        }
        .frame(height: 156)
        .sensoryFeedback(.selection, trigger: selectedPeriodIndex)
    }

    private func balanceSheetSummaryRow(_ bs: StockBalanceSheetDTO) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("资产负债快照")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.inkSecondary)
                Spacer()
                Text("截至 \(bs.asOf)")
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.inkTertiary)
            }
            HStack(spacing: 0) {
                metricMiniCol("现金及短投", formatCompact(bs.cashAndShortTerm), color: IcePalette.sage)
                metricMiniCol("有息债务", formatCompact(bs.totalDebt), color: IcePalette.amber)
                metricMiniCol("股东权益", formatCompact(bs.stockholdersEquity), color: IcePalette.ink)
            }
        }
    }

    private var secFilingsInlineList: some View {
        let visible = showAllFilings ? filings : Array(filings.prefix(4))
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("SEC 官方公告原件")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.inkSecondary)
                Spacer()
                if filings.count > 4 {
                    Button(showAllFilings ? "收起" : "全部 \(filings.count) 份") {
                        withAnimation(IceSpring.crisp) { showAllFilings.toggle() }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                    .buttonStyle(.plain)
                }
            }

            ForEach(visible) { f in
                Button {
                    if let url = URL(string: f.url) { onOpenURL(url) }
                } label: {
                    HStack(spacing: 8) {
                        IcePillBadge(
                            f.form,
                            color: (f.form.hasPrefix("10-K") || f.form.hasPrefix("20-F"))
                                ? IcePalette.indigo
                                : (f.form.hasPrefix("10-Q") ? IcePalette.sky : IcePalette.aqua)
                        )
                        Text(f.label)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.ink)
                            .lineLimit(1)
                        Spacer()
                        Text(f.filingDate)
                            .font(.system(size: 11))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(IcePalette.sky)
                    }
                    .padding(.vertical, 5)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func formatCompact(_ raw: Double?) -> String {
        guard let raw, raw.isFinite else { return "—" }
        let absVal = abs(raw)
        let sign = raw < 0 ? "-" : ""
        if absVal >= 1e12 {
            return String(format: "%@%@%.2fT", sign, currencySymbol, absVal / 1e12)
        } else if absVal >= 1e9 {
            return String(format: "%@%@%.2fB", sign, currencySymbol, absVal / 1e9)
        } else if absVal >= 1e6 {
            return String(format: "%@%@%.0fM", sign, currencySymbol, absVal / 1e6)
        } else {
            return String(format: "%@%@%.0f", sign, currencySymbol, absVal)
        }
    }
}

// MARK: - 3. Finnhub BYOK Commercial Valuation, Consensus, Insider & Earnings Card

struct StockBYOKFundamentalsCard: View {
    let enrichment: BYOKStockEnrichment
    let currentPrice: Double?

    private var metricCells: [(String, String)] {
        guard let m = enrichment.metrics else { return [] }
        var cells: [(String, String)] = []
        if let v = m.peTTM { cells.append(("市盈率 PE", String(format: "%.1fx", v))) }
        if let v = m.forwardPE { cells.append(("远期 PE", String(format: "%.1fx", v))) }
        if let v = m.psTTM { cells.append(("市销率 PS", String(format: "%.1fx", v))) }
        if let v = m.pbQuarterly { cells.append(("市净率 PB", String(format: "%.1fx", v))) }
        if let v = m.roeTTM { cells.append(("ROE (TTM)", String(format: "%.1f%%", v))) }
        if let v = m.grossMarginTTM { cells.append(("毛利率", String(format: "%.1f%%", v))) }
        if let v = m.revenueGrowthYoy { cells.append(("营收增速", IceFormat.signedPercent(v, digits: 1))) }
        if let v = m.beta { cells.append(("Beta 波动", String(format: "%.2f", v))) }
        if let v = m.dividendYield, v > 0 { cells.append(("股息率", String(format: "%.2f%%", v))) }
        return Array(cells.prefix(6))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("BYOK 估值与市场共识", trailingTitle: "Finnhub 端侧直连")

            VStack(alignment: .leading, spacing: 14) {
                if !metricCells.isEmpty {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3),
                        alignment: .leading,
                        spacing: 10
                    ) {
                        ForEach(metricCells, id: \.0) { title, val in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(title)
                                    .font(.system(size: 11))
                                    .foregroundStyle(IcePalette.inkTertiary)
                                Text(val)
                                    .font(.subheadline.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(IcePalette.ink)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .iceSubTile(cornerRadius: 11)
                        }
                    }
                }

                // 52 周区间游标
                if let hi = enrichment.metrics?.week52High,
                   let lo = enrichment.metrics?.week52Low,
                   hi > lo {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("52 周价格区间")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(IcePalette.inkSecondary)
                            Spacer()
                            if let cur = currentPrice {
                                let posPct = min(max((cur - lo) / (hi - lo), 0), 1) * 100
                                Text(String(format: "当前位于 %.0f%% 分位", posPct))
                                    .font(.caption.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(IcePalette.sky)
                            }
                        }
                        let curPos = currentPrice.map { TargetPriceGeometry.normalizedPosition(value: $0, low: lo, high: hi) }
                        IceRangeGaugeView(medianPosition: 0.5, currentPosition: curPos)
                        HStack {
                            Text(String(format: "低 $%.2f", lo))
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                            Spacer()
                            Text(String(format: "高 $%.2f", hi))
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                    }
                }

                // 华尔街卖方评级分布（纯客观人数统计）
                if let rec = enrichment.recommendation, rec.total > 0 {
                    IceHairline()
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text("卖方评级分布统计（\(rec.total) 位分析师）")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(IcePalette.inkSecondary)
                            Spacer()
                            Text(rec.period)
                                .font(.system(size: 11))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                        Canvas { ctx, size in
                            let w = size.width
                            let h = size.height
                            let tot = Double(max(rec.total, 1))
                            let segments: [(Int, Color)] = [
                                (rec.bullishCount, IcePalette.sage),
                                (rec.hold, IcePalette.amber),
                                (rec.bearishCount, IcePalette.coral),
                            ].filter { $0.0 > 0 }
                            let gap: CGFloat = 2
                            let usableW = max(1, w - gap * CGFloat(max(0, segments.count - 1)))
                            var x: CGFloat = 0
                            for (count, color) in segments {
                                let segW = max(4, usableW * CGFloat(Double(count) / tot))
                                let rect = CGRect(x: x, y: 0, width: min(segW, max(0, w - x)), height: h)
                                ctx.fill(Path(roundedRect: rect, cornerRadius: h / 2), with: .color(color))
                                x += segW + gap
                            }
                        }
                        .frame(height: 8)

                        HStack(spacing: 12) {
                            Text("偏多 \(rec.bullishCount)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(IcePalette.sage)
                            Text("中性持有 \(rec.hold)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(IcePalette.amber)
                            Text("偏谨慎 \(rec.bearishCount)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(IcePalette.coral)
                            Spacer()
                        }
                    }
                }

                // 高管内部人买卖情绪 + 下次财报日历
                if enrichment.insiderSentiment != nil || enrichment.upcomingEarnings != nil {
                    IceHairline()
                    HStack(alignment: .top, spacing: 10) {
                        if let ins = enrichment.insiderSentiment {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("近 \(ins.monthsCount) 月内部人情绪")
                                    .font(.system(size: 11))
                                    .foregroundStyle(IcePalette.inkTertiary)
                                Text(String(format: "MSPR %+.1f", ins.avgMspr))
                                    .font(.subheadline.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(ins.avgMspr >= 0 ? IcePalette.sage : IcePalette.coral)
                                Text(ins.netChangeShares >= 0 ? "期间净增持" : "期间净减持")
                                    .font(.caption2)
                                    .foregroundStyle(IcePalette.inkSecondary)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .iceSubTile(cornerRadius: 12)
                        }

                        if let earn = enrichment.upcomingEarnings {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("下次财报日历")
                                    .font(.system(size: 11))
                                    .foregroundStyle(IcePalette.inkTertiary)
                                Text(earn.date)
                                    .font(.subheadline.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(IcePalette.sky)
                                let epsPart = earn.epsEstimate.map { String(format: "预期 EPS $%.2f", $0) } ?? earn.sessionLabel
                                Text("\(earn.sessionLabel) · \(epsPart)")
                                    .font(.caption2)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .lineLimit(1)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .iceSubTile(cornerRadius: 12)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 20, padding: 16)
        }
        .accessibilityIdentifier("stock_byok_fundamentals_card")
    }
}

// MARK: - 4. Multi-BYOK Dual-Core Keychain Configuration Sheet

struct BYOKConfigSheet: View {
    var onSaved: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    @State private var finnhubKey: String = ""
    @State private var twelveDataKey: String = ""
    @State private var massiveKey: String = ""
    @State private var showMassiveFallback = false
    @State private var hasExistingAny = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("推荐免费双核组合：Finnhub + Twelve Data")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                        Text("系统自动按强项分工、互不浪费额度：Finnhub（60次/分）负责实时最新价、公司新闻、PE/估值与财报日历；Twelve Data（800次/天 + 交易日缓存）专职历史日 K 线。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineSpacing(2)
                    }
                    .padding(.vertical, 2)
                }

                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Finnhub（主力推荐）")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            if !finnhubKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                IcePillBadge("已填", color: IcePalette.sage)
                            }
                        }
                        SecureField("粘贴个人 Finnhub Token", text: $finnhubKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Text(BYOKProvider.finnhub.capabilityHint)
                            .font(.caption)
                            .foregroundStyle(IcePalette.sky)
                    }
                    .padding(.vertical, 2)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Twelve Data（K 线推荐）")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            if !twelveDataKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                IcePillBadge("已填", color: IcePalette.sage)
                            }
                        }
                        SecureField("粘贴个人 Twelve Data API Key", text: $twelveDataKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Text(BYOKProvider.twelveData.capabilityHint)
                            .font(.caption)
                            .foregroundStyle(IcePalette.sky)
                    }
                    .padding(.vertical, 2)
                } header: {
                    Text("双核免费 API Key 槽位（按需填 1 个或 2 个）")
                }

                Section {
                    DisclosureGroup("备选 K 线兜底：Massive (Polygon)", isExpanded: $showMassiveFallback) {
                        VStack(alignment: .leading, spacing: 6) {
                            SecureField("粘贴个人 Massive / Polygon API Key", text: $massiveKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            Text(BYOKProvider.massive.capabilityHint)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section {
                    Text("所有 API Key 仅加密保存于本机 iOS Keychain，由本机 App 直接请求对应数据源，绝不会上传或经由冰块简报服务器中转。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if hasExistingAny {
                    Section {
                        Button("清除全部已保存的个人 Key", role: .destructive) {
                            Task {
                                await BYOKMarketClient.shared.clearAllConfigs()
                                finnhubKey = ""
                                twelveDataKey = ""
                                massiveKey = ""
                                hasExistingAny = false
                                onSaved?()
                                dismiss()
                            }
                        }
                    }
                }
            }
            .navigationTitle("Multi-BYOK 双核配置")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        Task {
                            let cfg = BYOKMultiConfig(
                                finnhubKey: finnhubKey,
                                twelveDataKey: twelveDataKey,
                                massiveKey: massiveKey
                            )
                            await BYOKMarketClient.shared.saveMultiConfig(cfg)
                            onSaved?()
                            dismiss()
                        }
                    }
                }
            }
            .task {
                let cfg = await BYOKMarketClient.shared.multiConfig()
                finnhubKey = cfg.finnhubKey
                twelveDataKey = cfg.twelveDataKey
                massiveKey = cfg.massiveKey
                hasExistingAny = cfg.hasAnyKey
                showMassiveFallback = cfg.hasMassive
            }
        }
    }
}
