import Charts
import SwiftUI
import UIKit

// MARK: - 1. Company Objective Profile Section (纯白券商级公司简况，零卡片框)

struct StockCompanyProfileCard: View {
    let profile: StockCompanyProfileDTO
    let sourceLabel: String
    let byokProfile: BYOKCompanyProfile?
    var insiderSentiment: BYOKInsiderSentiment? = nil
    let onOpenURL: (URL) -> Void

    private var metaRows: [(String, String)] {
        var list: [(String, String)] = []
        if let ind = profile.industryZh, !ind.isEmpty {
            list.append(("所属行业", ind))
        } else if let ind = byokProfile?.industry, !ind.isEmpty {
            list.append(("所属行业", ind))
        }
        if let ex = byokProfile?.exchange ?? profile.exchange, !ex.isEmpty {
            let shortEx = ex.replacingOccurrences(of: "NASDAQ NMS - GLOBAL MARKET", with: "NASDAQ")
                .replacingOccurrences(of: "NEW YORK STOCK EXCHANGE, INC.", with: "NYSE")
            list.append(("上市交易所", shortEx))
        }
        if let mc = byokProfile?.marketCapM, mc > 0 {
            list.append(("总市值", formatMillionsUSD(mc)))
        }
        if let shares = byokProfile?.shareOutstandingM, shares > 0 {
            list.append(("总股本", String(format: "%.2fB 股", shares / 1000.0)))
        }
        if let hq = profile.headquarters, !hq.isEmpty {
            list.append(("公司总部", hq))
        }
        if let fy = profile.fiscalYearEnd, !fy.isEmpty {
            list.append(("财年截止", fy))
        }
        if let ipo = byokProfile?.ipo, !ipo.isEmpty {
            list.append(("上市日期", ipo))
        }
        return list
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                IceSectionHeader("公司简介", trailingTitle: sourceLabel)

                if let summary = profile.summaryZh, !summary.isEmpty {
                    Text(summary)
                        .font(.subheadline)
                        .foregroundStyle(IcePalette.ink)
                        .lineSpacing(5)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)

            if !metaRows.isEmpty {
                IceHairline(insetLeading: 16)
                VStack(spacing: 0) {
                    ForEach(Array(metaRows.enumerated()), id: \.element.0) { idx, row in
                        HStack {
                            Text(row.0)
                                .font(.footnote)
                                .foregroundStyle(IcePalette.inkSecondary)
                            Spacer()
                            Text(row.1)
                                .font(.footnote.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.ink)
                                .multilineTextAlignment(.trailing)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)

                        if idx < metaRows.count - 1 {
                            IceHairline(insetLeading: 16)
                        }
                    }
                }
            }

            if let ins = insiderSentiment {
                IceSectionBand()
                VStack(alignment: .leading, spacing: 10) {
                    IceSectionHeader("高管内部人交易情绪", trailingTitle: "近 \(ins.monthsCount) 个月")
                    HStack(spacing: 0) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("平均 MSPR")
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkTertiary)
                            Text(String(format: "%+.1f", ins.avgMspr))
                                .font(.title3.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(ins.avgMspr >= 0 ? IcePalette.sage : IcePalette.coral)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        VStack(alignment: .leading, spacing: 3) {
                            Text("期间净变动方向")
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkTertiary)
                            Text(ins.netChangeShares >= 0 ? "净增持" : "净减持")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(ins.netChangeShares >= 0 ? IcePalette.sage : IcePalette.coral)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        VStack(alignment: .trailing, spacing: 3) {
                            Text("最新统计期")
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkTertiary)
                            Text(ins.latestPeriod)
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.ink)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
            }

            if let rawURL = byokProfile?.webUrl ?? profile.wikipediaUrl, let url = URL(string: rawURL) {
                IceHairline(insetLeading: 16)
                Button {
                    onOpenURL(url)
                } label: {
                    HStack {
                        Text(byokProfile?.webUrl != nil ? "访问公司官方网站" : "查看公开百科档案")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(IcePalette.sky)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(IcePalette.sky)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .background(Color.white)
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

// MARK: - 2. SEC EDGAR Official GAAP / IFRS Financials Section (直铺纯白画布)

private enum FinancialsChartTab: String, CaseIterable, Identifiable {
    case revenueNet = "营收与净利"
    case margins = "利润率"
    case rdAndCash = "研发与现金流"

    var id: String { rawValue }
}

struct StockSecFinancialsCard: View {
    let financials: StockFinancialsDTO
    let filings: [StockSecFilingDTO]
    var upcomingEarnings: BYOKUpcomingEarnings? = nil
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
            ? "SEC 年度 · \(financials.currency)"
            : "SEC 季度 GAAP · \(financials.currency)"

        VStack(alignment: .leading, spacing: 0) {
            // 下次财报日历条（若有）
            if let earn = upcomingEarnings {
                HStack(spacing: 10) {
                    Image(systemName: "calendar.badge.clock")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(IcePalette.sky)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("下次财报发布 · \(earn.date)（\(earn.sessionLabel)）")
                            .font(.footnote.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.ink)
                        if let eps = earn.epsEstimate {
                            Text(String(format: "市场一致预期 EPS $%.2f", eps))
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
                .background(IcePalette.subSurface.opacity(0.6))

                IceHairline()
            }

            VStack(alignment: .leading, spacing: 14) {
                IceSectionHeader("官方财报趋势", trailingTitle: subtitle)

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
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)

            if let bs = financials.balanceSheet {
                IceSectionBand()
                balanceSheetSection(bs)
            }

            if !filings.isEmpty {
                IceSectionBand()
                secFilingsSection
            }
        }
        .background(Color.white)
        .accessibilityIdentifier("stock_sec_financials_card")
    }

    private func activePeriodMetricsHeader(_ p: StockFinancialPeriodDTO) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("\(p.label) · 截至 \(p.periodEnd)")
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
                    metricMiniCol("营业收入", formatCompact(p.revenue), color: IcePalette.sky)
                    metricMiniCol("净利润", formatCompact(p.netIncome), color: IcePalette.sage)
                    metricMiniCol("摊薄 EPS", p.epsDiluted.map { String(format: "%@%.2f", currencySymbol, $0) } ?? "—", color: IcePalette.ink)
                case .margins:
                    metricMiniCol("毛利率", p.grossMarginPct.map { String(format: "%.1f%%", $0) } ?? "—", color: IcePalette.aqua)
                    metricMiniCol("营业利润率", p.operatingMarginPct.map { String(format: "%.1f%%", $0) } ?? "—", color: IcePalette.sky)
                    metricMiniCol("净利率", p.netMarginPct.map { String(format: "%.1f%%", $0) } ?? "—", color: IcePalette.sage)
                case .rdAndCash:
                    metricMiniCol("研发投入", formatCompact(p.rdExpense), color: IcePalette.wisteria)
                    metricMiniCol("自由现金流", formatCompact(p.freeCashFlow), color: IcePalette.sage)
                    metricMiniCol(
                        "FCF 利润率",
                        p.fcfMarginPct.map { String(format: "%.1f%%", $0) }
                            ?? p.rdRatioPct.map { String(format: "研发 %.1f%%", $0) }
                            ?? "—",
                        color: IcePalette.indigo
                    )
                }
            }

            if chartTab == .rdAndCash, (p.shareBuyback != nil || p.dilutedSharesYoyPct != nil || p.rdRatioPct != nil) {
                HStack(spacing: 0) {
                    metricMiniCol("单季股票回购", formatCompact(p.shareBuyback), color: IcePalette.sky)
                    let sharesYoYColor: Color = {
                        guard let y = p.dilutedSharesYoyPct else { return IcePalette.inkTertiary }
                        if y <= -0.3 { return IcePalette.sage }
                        if y >= 1.5 { return IcePalette.coral }
                        return IcePalette.ink
                    }()
                    metricMiniCol(
                        "稀释股本同比",
                        p.dilutedSharesYoyPct.map { IceFormat.signedPercent($0, digits: 2) } ?? "—",
                        color: sharesYoYColor
                    )
                    metricMiniCol(
                        "研发费用率",
                        p.rdRatioPct.map { String(format: "%.1f%%", $0) } ?? "—",
                        color: IcePalette.wisteria
                    )
                }
                .padding(.top, 2)
            }
        }
    }

    private func metricMiniCol(_ title: String, _ value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(IcePalette.inkTertiary)
            Text(value)
                .font(.headline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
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
                    .cornerRadius(3)
                }
                if let ni = p.netIncome {
                    BarMark(
                        x: .value("期", idx),
                        y: .value("金额", ni / 1e9)
                    )
                    .position(by: .value("口径", "净利润"))
                    .foregroundStyle(ni >= 0 ? IcePalette.sage : IcePalette.coral)
                    .cornerRadius(3)
                }
            }
        }
        .chartXSelection(value: $selectedPeriodIndex)
        .chartXAxis {
            AxisMarks(values: Array(periods.indices)) { val in
                if let idx = val.as(Int.self), idx >= 0, idx < periods.count {
                    AxisValueLabel {
                        Text(periods[idx].label)
                            .font(.system(size: 10.5))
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
                            .font(.system(size: 10.5))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }
        }
        .frame(height: 178)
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
                    .symbolSize(28)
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
                    .symbolSize(26)
                }
            }
        }
        .chartXSelection(value: $selectedPeriodIndex)
        .chartXAxis {
            AxisMarks(values: Array(periods.indices)) { val in
                if let idx = val.as(Int.self), idx >= 0, idx < periods.count {
                    AxisValueLabel {
                        Text(periods[idx].label)
                            .font(.system(size: 10.5))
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
                            .font(.system(size: 10.5))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }
        }
        .frame(height: 178)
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
                    .cornerRadius(3)
                }
                if let fcf = p.freeCashFlow {
                    BarMark(
                        x: .value("期", idx),
                        y: .value("金额", fcf / 1e9)
                    )
                    .position(by: .value("口径", "自由现金流"))
                    .foregroundStyle(fcf >= 0 ? IcePalette.sage : IcePalette.coral)
                    .cornerRadius(3)
                }
            }
        }
        .chartXSelection(value: $selectedPeriodIndex)
        .chartXAxis {
            AxisMarks(values: Array(periods.indices)) { val in
                if let idx = val.as(Int.self), idx >= 0, idx < periods.count {
                    AxisValueLabel {
                        Text(periods[idx].label)
                            .font(.system(size: 10.5))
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
                            .font(.system(size: 10.5))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }
        }
        .frame(height: 178)
        .sensoryFeedback(.selection, trigger: selectedPeriodIndex)
    }

    private func balanceSheetSection(_ bs: StockBalanceSheetDTO) -> some View {
        let computedNetCash: Double? = bs.netCash ?? {
            guard let c = bs.cashAndShortTerm, let d = bs.totalDebt else { return nil }
            return c - d
        }()
        let netTitle = (computedNetCash ?? 0) >= 0 ? "净现金" : "净负债"
        let netColor = (computedNetCash ?? 0) >= 0 ? IcePalette.sage : IcePalette.coral
        let netDisplay = computedNetCash.map { formatCompact($0 >= 0 ? $0 : abs($0)) } ?? "—"

        return VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader("资产负债快照", trailingTitle: "截至 \(bs.asOf)")
            HStack(spacing: 0) {
                metricMiniCol("现金及短投", formatCompact(bs.cashAndShortTerm), color: IcePalette.sage)
                metricMiniCol("有息债务", formatCompact(bs.totalDebt), color: IcePalette.amber)
                metricMiniCol(netTitle, netDisplay, color: netColor)
                metricMiniCol("股东权益", formatCompact(bs.stockholdersEquity), color: IcePalette.ink)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
    }

    private var secFilingsSection: some View {
        let visible = showAllFilings ? filings : Array(filings.prefix(5))
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("SEC 官方公告原件")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                if filings.count > 5 {
                    Button(showAllFilings ? "收起" : "全部 \(filings.count) 份") {
                        withAnimation(IceSpring.crisp) { showAllFilings.toggle() }
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 6)

            ForEach(Array(visible.enumerated()), id: \.element.id) { idx, f in
                Button {
                    if let url = URL(string: f.url) { onOpenURL(url) }
                } label: {
                    HStack(spacing: 10) {
                        IcePillBadge(
                            f.form,
                            color: (f.form.hasPrefix("10-K") || f.form.hasPrefix("20-F"))
                                ? IcePalette.indigo
                                : (f.form.hasPrefix("10-Q") ? IcePalette.sky : IcePalette.aqua)
                        )
                        Text(f.label)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(IcePalette.ink)
                            .lineLimit(1)
                        Spacer()
                        Text(f.filingDate)
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(IcePalette.sky)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if idx < visible.count - 1 {
                    IceHairline(insetLeading: 16)
                }
            }
        }
        .padding(.bottom, 8)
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

// MARK: - 3. Finnhub BYOK Valuation & Street Consensus (直铺纯白券商矩阵)

struct StockBYOKFundamentalsCard: View {
    let enrichment: BYOKStockEnrichment
    let currentPrice: Double?

    private var metricCells: [(String, String)] {
        guard let m = enrichment.metrics else { return [] }
        var cells: [(String, String)] = []
        if let mc = enrichment.profile?.marketCapM, mc > 0 {
            let text = mc >= 1_000_000 ? String(format: "$%.2fT", mc / 1_000_000) : String(format: "$%.1fB", mc / 1_000)
            cells.append(("总市值", text))
        }
        if let v = m.peTTM { cells.append(("市盈率 PE", String(format: "%.1fx", v))) }
        if let v = m.forwardPE { cells.append(("远期 PE", String(format: "%.1fx", v))) }
        if let v = m.psTTM { cells.append(("市销率 PS", String(format: "%.1fx", v))) }
        if let v = m.pbQuarterly { cells.append(("市净率 PB", String(format: "%.1fx", v))) }
        if let v = m.roeTTM { cells.append(("ROE (TTM)", String(format: "%.1f%%", v))) }
        if let v = m.grossMarginTTM { cells.append(("毛利率", String(format: "%.1f%%", v))) }
        if let v = m.revenueGrowthYoy { cells.append(("营收增速", IceFormat.signedPercent(v, digits: 1))) }
        if let v = m.beta { cells.append(("Beta", String(format: "%.2f", v))) }
        if let v = m.dividendYield, v > 0 { cells.append(("股息率", String(format: "%.2f%%", v))) }
        return Array(cells.prefix(9))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            IceSectionHeader("关键估值与共识", trailingTitle: "Finnhub 端侧直连")

            if !metricCells.isEmpty {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3),
                    alignment: .leading,
                    spacing: 14
                ) {
                    ForEach(metricCells, id: \.0) { title, val in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(title)
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkTertiary)
                            Text(val)
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.ink)
                        }
                    }
                }
            }

            if let hi = enrichment.metrics?.week52High,
               let lo = enrichment.metrics?.week52Low,
               hi > lo {
                IceHairline()
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("52 周价格区间")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(IcePalette.ink)
                        Spacer()
                        if let cur = currentPrice {
                            let posPct = min(max((cur - lo) / (hi - lo), 0), 1) * 100
                            Text(String(format: "当前 %.0f%% 分位", posPct))
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.sky)
                        }
                    }
                    let curPos = currentPrice.map { TargetPriceGeometry.normalizedPosition(value: $0, low: lo, high: hi) }
                    IceRangeGaugeView(medianPosition: 0.5, currentPosition: curPos)
                    HStack {
                        Text(String(format: "52W 低 $%.2f", lo))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                        Spacer()
                        Text(String(format: "52W 高 $%.2f", hi))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }

            if let rec = enrichment.recommendation, rec.total > 0 {
                IceHairline()
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("卖方机构分布（\(rec.total) 位分析师）")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(IcePalette.ink)
                        Spacer()
                        Text(rec.period)
                            .font(.caption)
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

                    HStack(spacing: 14) {
                        Text("偏多 \(rec.bullishCount)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.sage)
                        Text("持有 \(rec.hold)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.amber)
                        Text("偏谨慎 \(rec.bearishCount)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.coral)
                        Spacer()
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.white)
        .accessibilityIdentifier("stock_byok_fundamentals_card")
    }
}

// MARK: - 4. Multi-BYOK Dual-Core Keychain Configuration Sheet (含免费申请教程 + 直达注册链接 + 实时连通校验)

struct BYOKConfigSheet: View {
    var onSaved: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    @State private var finnhubKey: String = ""
    @State private var twelveDataKey: String = ""
    @State private var massiveKey: String = ""
    @State private var showMassiveFallback = false
    @State private var hasExistingAny = false

    @State private var expandedGuide: BYOKProvider?
    @State private var activeGuideURL: IdentifiableURL?
    @State private var testingProvider: BYOKProvider?
    @State private var testStatusByProvider: [BYOKProvider: (ok: Bool, message: String)] = [:]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(IcePalette.sky)
                            Text("免费双核推荐：Finnhub + Twelve Data")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(IcePalette.ink)
                        }
                        Text("两家均提供长期免费档（无需绑卡）。Finnhub（60次/分）负责自选与个股实时价、PE/估值与媒体新闻；Twelve Data（800次/天 + 同日全量缓存）负责专业日 K 线与技术指标。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineSpacing(2.5)
                    }
                    .padding(.vertical, 3)
                }

                Section {
                    providerSlotView(
                        provider: .finnhub,
                        title: "Finnhub（主力推荐）",
                        placeholder: "粘贴个人 Finnhub Token",
                        keyBinding: $finnhubKey
                    )

                    providerSlotView(
                        provider: .twelveData,
                        title: "Twelve Data（专业 K 线）",
                        placeholder: "粘贴个人 Twelve Data API Key",
                        keyBinding: $twelveDataKey
                    )
                } header: {
                    Text("双核免费 API Key 槽位（按需填 1 个或 2 个）")
                }

                Section {
                    DisclosureGroup("备选 K 线兜底：Massive (Polygon)", isExpanded: $showMassiveFallback) {
                        providerSlotView(
                            provider: .massive,
                            title: "Massive / Polygon",
                            placeholder: "粘贴个人 Massive / Polygon API Key",
                            keyBinding: $massiveKey
                        )
                    }
                }

                Section {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "lock.shield.fill")
                            .font(.subheadline)
                            .foregroundStyle(IcePalette.sage)
                            .padding(.top, 1)
                        Text("隐私承诺：全部个人 API Key 仅加密保存在本机 iOS Keychain，行情与新闻由手机端直连官方数据源，绝不上传或经由冰块简报服务器中转。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineSpacing(2.5)
                    }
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
                                testStatusByProvider.removeAll()
                                onSaved?()
                                dismiss()
                            }
                        }
                    }
                }
            }
            .navigationTitle("个人数据源 Key（BYOK）")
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
            .sheet(item: $activeGuideURL) { item in
                SafariSheetView(url: item.url)
                    .ignoresSafeArea()
            }
        }
    }

    private func providerSlotView(
        provider: BYOKProvider,
        title: String,
        placeholder: String,
        keyBinding: Binding<String>
    ) -> some View {
        let trimmed = keyBinding.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let isGuideOpen = expandedGuide == provider
        let status = testStatusByProvider[provider]
        let isTesting = testingProvider == provider

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer(minLength: 4)
                IcePillBadge(provider.freeQuotaBadge, color: IcePalette.sky)
                if !trimmed.isEmpty {
                    IcePillBadge(status?.ok == true ? "已连通" : "已填", color: IcePalette.sage)
                }
            }

            HStack(spacing: 8) {
                SecureField(placeholder, text: keyBinding)
                    .font(.footnote)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                Button("粘贴") {
                    if let pasted = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !pasted.isEmpty {
                        keyBinding.wrappedValue = pasted
                        testStatusByProvider[provider] = nil
                    }
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(IcePalette.sky)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(IcePalette.glacier, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .buttonStyle(.plain)
            }

            Text(provider.capabilityHint)
                .font(.caption)
                .foregroundStyle(IcePalette.inkSecondary)

            // 快捷操作：官方免费注册 + 控制台 + 连通性校验 + 3 步申请教程
            HStack(spacing: 8) {
                Button {
                    activeGuideURL = IdentifiableURL(provider.registerURL)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.right.square")
                            .font(.system(size: 11, weight: .semibold))
                        Text("免费注册")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(IcePalette.sky)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(IcePalette.glacier, in: Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("byok_register_\(provider.rawValue)")

                Button {
                    activeGuideURL = IdentifiableURL(provider.dashboardURL)
                } label: {
                    Text("控制台取 Key")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(IcePalette.inkSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(IcePalette.subSurface, in: Capsule(style: .continuous))
                }
                .buttonStyle(.plain)

                Spacer(minLength: 2)

                if !trimmed.isEmpty {
                    Button {
                        Task {
                            testingProvider = provider
                            let res = await BYOKMarketClient.shared.testConnection(provider: provider, apiKey: trimmed)
                            testStatusByProvider[provider] = res
                            testingProvider = nil
                        }
                    } label: {
                        HStack(spacing: 4) {
                            if isTesting {
                                ProgressView().scaleEffect(0.65)
                            }
                            Text(isTesting ? "测试中" : "验证连通")
                        }
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(IcePalette.sage)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(IcePalette.sage.opacity(0.10), in: Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(isTesting)
                }
            }

            if let status {
                HStack(spacing: 5) {
                    Image(systemName: status.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.caption)
                    Text(status.message)
                        .font(.caption)
                }
                .foregroundStyle(status.ok ? IcePalette.sage : IcePalette.coral)
            }

            // 展开 3 步免费申请教程
            Button {
                expandedGuide = isGuideOpen ? nil : provider
            } label: {
                HStack(alignment: .center, spacing: 5) {
                    Image(systemName: "questionmark.circle")
                        .font(.system(size: 12, weight: .medium))
                    Text(isGuideOpen ? "收起申请步骤" : "查看 3 步免费申请教程（无需绑卡）")
                        .font(.caption.weight(.medium))
                    Spacer()
                    Image(systemName: isGuideOpen ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9.5, weight: .semibold))
                }
                .foregroundStyle(IcePalette.inkSecondary)
                .padding(.top, 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("byok_guide_toggle_\(provider.rawValue)")

            if isGuideOpen {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(provider.freeTierSteps.enumerated()), id: \.offset) { idx, step in
                        HStack(alignment: .top, spacing: 7) {
                            Text("\(idx + 1)")
                                .font(.system(size: 10, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                                .frame(width: 16, height: 16)
                                .background(IcePalette.sky, in: Circle())
                            Text(step)
                                .font(.caption)
                                .foregroundStyle(IcePalette.ink)
                                .lineSpacing(2)
                        }
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(IcePalette.subSurface.opacity(0.7), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .transition(.opacity)
            }
        }
        .padding(.vertical, 4)
    }
}
