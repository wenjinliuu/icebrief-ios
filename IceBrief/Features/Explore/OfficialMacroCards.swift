import Charts
import SwiftUI

/// 官方公共领域宏观利率与美联储净流动性仪表盘（纯白无框直铺 + 手势拖动读数）
struct OfficialMacroDashboardSection: View {
    let macro: OfficialMacroDTO

    @State private var selectedLiquidityIdx: Int?
    @State private var selectedSpreadIdx: Int?

    private let metricCols = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let liq = macro.liquidity, liq.netLiquidityT != nil {
                liquiditySection(liq)
                IceSectionBand()
            }

            if let yc = macro.yieldCurve {
                yieldCurveSection(yc)
                IceSectionBand()
            }

            if let fn = macro.fundamentals,
               fn.cpiYoy != nil || fn.corePceYoy != nil || fn.unemploymentRate != nil {
                inflationAndJobsSection(fn)
            }

            Text(macro.attribution)
                .font(.caption)
                .foregroundStyle(IcePalette.inkTertiary)
                .lineSpacing(3)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
        }
        .background(Color.white)
        .accessibilityIdentifier("explore_official_macro_dashboard")
    }

    // MARK: - 1. Fed Net Liquidity (Interactive 12W Scrub)

    private func liquiditySection(_ liq: OfficialLiquidityDTO) -> some View {
        let series = (liq.series12w ?? []).compactMap { pt -> (String, Double)? in
            guard let v = pt.netT else { return nil }
            return (pt.date, v)
        }
        let activePt: (String, Double)? = {
            guard let idx = selectedLiquidityIdx, idx >= 0, idx < series.count else { return nil }
            return series[idx]
        }()
        let minV = (series.map(\.1).min() ?? 5.0) - 0.06
        let maxV = (series.map(\.1).max() ?? 6.5) + 0.06

        return VStack(alignment: .leading, spacing: 14) {
            IceSectionHeader("美联储净流动性水位", trailingTitle: activePt?.0 ?? liq.asOf.map { "截至 \($0)" })

            HStack(alignment: .firstTextBaseline, spacing: 10) {
                let displayVal = activePt?.1 ?? liq.netLiquidityT
                Text(displayVal.map { String(format: "$%.3fT", $0) } ?? "—")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.ink)
                    .contentTransition(.numericText(value: displayVal ?? 0))
                if let d4w = liq.netDelta4wB {
                    IcePillBadge(
                        String(format: "4周 %+.0fB", d4w),
                        color: d4w >= 0 ? IcePalette.sage : IcePalette.coral
                    )
                }
                Spacer()
            }

            Text("净流动性 = 美联储总资产 − 财政部 TGA − 隔夜逆回购 ON RRP")
                .font(.caption)
                .foregroundStyle(IcePalette.inkTertiary)

            if series.count >= 2 {
                Chart {
                    ForEach(Array(series.enumerated()), id: \.offset) { idx, pt in
                        AreaMark(
                            x: .value("周", idx),
                            yStart: .value("基线", minV),
                            yEnd: .value("净流动性", pt.1)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [IcePalette.sky.opacity(0.18), IcePalette.sky.opacity(0.01)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .interpolationMethod(.catmullRom)

                        LineMark(
                            x: .value("周", idx),
                            y: .value("净流动性", pt.1)
                        )
                        .foregroundStyle(IcePalette.sky)
                        .lineStyle(StrokeStyle(lineWidth: 2.2))
                        .interpolationMethod(.catmullRom)
                    }

                    if let sel = selectedLiquidityIdx, sel >= 0, sel < series.count {
                        RuleMark(x: .value("选中", sel))
                            .foregroundStyle(IcePalette.ink.opacity(0.45))
                            .lineStyle(StrokeStyle(lineWidth: 1.0, dash: [3, 3]))
                        PointMark(
                            x: .value("选中", sel),
                            y: .value("值", series[sel].1)
                        )
                        .foregroundStyle(IcePalette.sky)
                        .symbolSize(64)
                    }
                }
                .chartXSelection(value: $selectedLiquidityIdx)
                .chartYScale(domain: minV...maxV)
                .chartXAxis(.hidden)
                .chartYAxis {
                    AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { val in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                            .foregroundStyle(IcePalette.hairline)
                        AxisValueLabel {
                            if let d = val.as(Double.self) {
                                Text(String(format: "$%.2fT", d))
                                    .font(.system(size: 10.5))
                                    .monospacedDigit()
                                    .foregroundStyle(IcePalette.inkTertiary)
                            }
                        }
                    }
                }
                .frame(height: 136)
                .sensoryFeedback(.selection, trigger: selectedLiquidityIdx)
            }

            IceHairline()

            HStack(spacing: 0) {
                subCol("美联储总资产", liq.fedAssetsT.map { String(format: "$%.2fT", $0) } ?? "—", color: IcePalette.sky)
                subCol("财政部 TGA", liq.tgaB.map { String(format: "$%.0fB", $0) } ?? "—", color: IcePalette.amber)
                subCol("隔夜逆回购", liq.onRrpB.map { String(format: "$%.1fB", $0) } ?? "—", color: IcePalette.indigo)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.white)
    }

    // MARK: - 2. Official Yield Curve & Funding Rates (Interactive 30D Scrub)

    private func yieldCurveSection(_ yc: OfficialYieldCurveDTO) -> some View {
        let cells: [(String, OfficialMacroValueDTO?, Bool)] = [
            ("SOFR 隔夜", yc.sofr, false),
            ("EFFR 基准", yc.effr, false),
            ("2Y 美债", yc.us2y, false),
            ("10Y 美债", yc.us10y, false),
            ("10Y-2Y 利差", yc.spread10y2y, true),
            ("10Y 实际利率", yc.real10y, false),
        ]
        let spreadSeries = yc.spreadSeries30d ?? []
        let activeSpread: OfficialMacroSeriesPointDTO? = {
            guard let idx = selectedSpreadIdx, idx >= 0, idx < spreadSeries.count else { return nil }
            return spreadSeries[idx]
        }()

        return VStack(alignment: .leading, spacing: 14) {
            IceSectionHeader("官方利率曲线与资金成本", trailingTitle: "NYFed · 美债")

            LazyVGrid(columns: metricCols, alignment: .leading, spacing: 14) {
                ForEach(cells, id: \.0) { title, item, isSigned in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkTertiary)
                            .lineLimit(1)
                        if let val = item?.value {
                            Text(isSigned ? String(format: "%+.2f%%", val) : String(format: "%.2f%%", val))
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(isSigned ? (val >= 0 ? IcePalette.sage : IcePalette.coral) : IcePalette.ink)
                        } else {
                            Text("—")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                        if let d = item?.delta, abs(d) >= 0.005 {
                            Text(String(format: "%+.2fpp", d))
                                .font(.system(size: 10.5, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(d >= 0 ? IcePalette.amber : IcePalette.aqua)
                        }
                    }
                }
            }

            if spreadSeries.count >= 5 {
                let lo = min(0, (spreadSeries.map(\.value).min() ?? -0.2) - 0.05)
                let hi = max(0.1, (spreadSeries.map(\.value).max() ?? 0.3) + 0.05)
                IceHairline()
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("近 30 个交易日 10Y-2Y 利差")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.inkSecondary)
                        Spacer()
                        if let activeSpread {
                            Text("\(activeSpread.date) · \(String(format: "%+.2f%%", activeSpread.value))")
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.indigo)
                        }
                    }

                    Chart {
                        RuleMark(y: .value("倒挂线", 0.0))
                            .foregroundStyle(IcePalette.coral.opacity(0.45))
                            .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [4, 3]))
                        ForEach(Array(spreadSeries.enumerated()), id: \.element.id) { idx, pt in
                            LineMark(
                                x: .value("日", idx),
                                y: .value("利差", pt.value)
                            )
                            .foregroundStyle(IcePalette.indigo)
                            .lineStyle(StrokeStyle(lineWidth: 2.0))
                            .interpolationMethod(.catmullRom)
                        }
                        if let sel = selectedSpreadIdx, sel >= 0, sel < spreadSeries.count {
                            RuleMark(x: .value("选中", sel))
                                .foregroundStyle(IcePalette.ink.opacity(0.45))
                                .lineStyle(StrokeStyle(lineWidth: 1.0, dash: [3, 3]))
                        }
                    }
                    .chartXSelection(value: $selectedSpreadIdx)
                    .chartYScale(domain: lo...hi)
                    .chartXAxis(.hidden)
                    .chartYAxis {
                        AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { val in
                            AxisValueLabel {
                                if let d = val.as(Double.self) {
                                    Text(String(format: "%+.2f%%", d))
                                        .font(.system(size: 10.5))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.inkTertiary)
                                }
                            }
                        }
                    }
                    .frame(height: 104)
                    .sensoryFeedback(.selection, trigger: selectedSpreadIdx)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.white)
    }

    // MARK: - 3. Official US Inflation & Employment

    private func inflationAndJobsSection(_ fn: OfficialMacroFundamentalsDTO) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            IceSectionHeader("美国通胀与就业官方读数", trailingTitle: "BLS · BEA")

            HStack(spacing: 0) {
                macroPillar("CPI 同比", item: fn.cpiYoy, color: IcePalette.amber)
                macroPillar("核心 PCE", item: fn.corePceYoy, color: IcePalette.indigo)
                macroPillar("失业率", item: fn.unemploymentRate, color: IcePalette.sky)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.white)
    }

    private func macroPillar(_ title: String, item: OfficialMacroValueDTO?, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(IcePalette.inkSecondary)
            Text(item?.value.map { String(format: "%.2f%%", $0) } ?? "—")
                .font(.title3.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(color)
            if let d = item?.delta, abs(d) >= 0.005 {
                Text(String(format: "较上期 %+.2fpp", d))
                    .font(.system(size: 10.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.inkTertiary)
            } else if let dt = item?.date, dt.count >= 7 {
                Text(String(dt.prefix(7)))
                    .font(.system(size: 10.5))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.inkTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func subCol(_ title: String, _ value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(IcePalette.inkTertiary)
            Text(value)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
