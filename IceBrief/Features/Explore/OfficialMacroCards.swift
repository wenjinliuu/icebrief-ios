import Charts
import SwiftUI

/// 官方公共领域宏观利率与美联储净流动性仪表盘（淡瓷底 + 纯白精描边卡 + 同色渐变曲线）
struct OfficialMacroDashboardSection: View {
    let macro: OfficialMacroDTO

    @State private var selectedLiquidityIdx: Int?
    @State private var selectedSpreadIdx: Int?
    @State private var selectedCurveTenor: String?

    @Environment(\.dynamicTypeSize) private var type

    private var metricCols: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 12), count: type.isAccessibilitySize ? 2 : 3)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let liq = macro.liquidity, liq.netLiquidityT != nil {
                liquiditySection(liq)
                    .padding(.horizontal, 16)
            }

            if let yc = macro.yieldCurve {
                yieldCurveSection(yc)
                    .padding(.horizontal, 16)
            }

            if let fn = macro.fundamentals,
               fn.cpiYoy != nil || fn.corePceYoy != nil || fn.unemploymentRate != nil {
                inflationAndJobsSection(fn)
                    .padding(.horizontal, 16)
            }

            if let cal = macro.calendar, !cal.isEmpty {
                macroCalendarSection(cal)
                    .padding(.horizontal, 16)
            }

            Text(macro.attribution)
                .font(.caption)
                .foregroundStyle(IcePalette.inkTertiary)
                .lineSpacing(3)
                .padding(.horizontal, 20)
        }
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
            IceSectionHeader("美联储净流动性水位", accent: .sky, trailingTitle: activePt?.0 ?? liq.asOf.map { "截至 \($0)" })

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
                        .foregroundStyle(IceHue.sky.areaGradient(topOpacity: 0.28, bottomOpacity: 0.02))
                        .interpolationMethod(.catmullRom)

                        LineMark(
                            x: .value("周", idx),
                            y: .value("净流动性", pt.1)
                        )
                        .foregroundStyle(IceHue.sky.toneGradient)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .interpolationMethod(.catmullRom)
                    }

                    if let sel = selectedLiquidityIdx, sel >= 0, sel < series.count {
                        RuleMark(x: .value("选中", sel))
                            .foregroundStyle(IcePalette.ink.opacity(0.35))
                            .lineStyle(StrokeStyle(lineWidth: 1.0, dash: [3, 3]))
                        PointMark(
                            x: .value("选中", sel),
                            y: .value("值", series[sel].1)
                        )
                        .symbol {
                            ZStack {
                                Circle().fill(IceHue.sky.mark.opacity(0.22)).frame(width: 18, height: 18)
                                Circle().fill(IceHue.sky.mark).frame(width: 9.5, height: 9.5)
                                    .overlay { Circle().stroke(.white, lineWidth: 2) }
                            }
                        }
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
                .frame(height: 138)
                .sensoryFeedback(.selection, trigger: selectedLiquidityIdx)
            }

            HStack(spacing: 8) {
                subCol("美联储总资产", liq.fedAssetsT.map { String(format: "$%.2fT", $0) } ?? "—", color: IcePalette.sky)
                subCol("财政部 TGA", liq.tgaB.map { String(format: "$%.0fB", $0) } ?? "—", color: IcePalette.warmingInk)
                subCol("隔夜逆回购", liq.onRrpB.map { String(format: "$%.1fB", $0) } ?? "—", color: IcePalette.indigo)
            }
        }
        .icePaperCard(cornerRadius: 20, padding: 16)
    }

    // MARK: - 2. Official Yield Curve & Funding Rates

    private struct YieldCellSpec: Identifiable {
        let title: String
        let item: OfficialMacroValueDTO?
        let isSigned: Bool
        let isPercent: Bool

        var id: String { title }
    }

    private func yieldCurveSection(_ yc: OfficialYieldCurveDTO) -> some View {
        let cells: [YieldCellSpec] = [
            YieldCellSpec(title: "SOFR 隔夜", item: yc.sofr, isSigned: false, isPercent: true),
            YieldCellSpec(title: "EFFR 基准", item: yc.effr, isSigned: false, isPercent: true),
            YieldCellSpec(title: "广义美元", item: yc.usdBroad, isSigned: false, isPercent: false),
            YieldCellSpec(title: "2Y 美债", item: yc.us2y, isSigned: false, isPercent: true),
            YieldCellSpec(title: "5Y 美债", item: yc.us5y, isSigned: false, isPercent: true),
            YieldCellSpec(title: "10Y 美债", item: yc.us10y, isSigned: false, isPercent: true),
            YieldCellSpec(title: "30Y 美债", item: yc.us30y, isSigned: false, isPercent: true),
            YieldCellSpec(title: "10Y-2Y 利差", item: yc.spread10y2y, isSigned: true, isPercent: true),
            YieldCellSpec(title: "10Y 实际利率", item: yc.real10y, isSigned: false, isPercent: true),
        ]
        let curvePoints = yc.curvePoints ?? []
        let activeCurvePt: OfficialCurvePointDTO? = {
            guard let t = selectedCurveTenor else { return nil }
            return curvePoints.first(where: { $0.tenor == t })
        }()
        let spreadSeries = yc.spreadSeries30d ?? []
        let activeSpread: OfficialMacroSeriesPointDTO? = {
            guard let idx = selectedSpreadIdx, idx >= 0, idx < spreadSeries.count else { return nil }
            return spreadSeries[idx]
        }()

        return VStack(alignment: .leading, spacing: 14) {
            IceSectionHeader("官方利率曲线与资金成本", accent: .indigo, trailingTitle: "NYFed · 美债")

            if curvePoints.count >= 4 {
                fullYieldCurveChart(curvePoints, active: activeCurvePt)
                IceHairline()
            }

            LazyVGrid(columns: metricCols, alignment: .leading, spacing: 12) {
                ForEach(cells.filter { $0.item?.value != nil }) { spec in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(spec.title)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkTertiary)
                            .lineLimit(1)
                        if let val = spec.item?.value {
                            let formatted: String = {
                                if !spec.isPercent { return String(format: "%.2f", val) }
                                return spec.isSigned ? String(format: "%+.2f%%", val) : String(format: "%.2f%%", val)
                            }()
                            Text(formatted)
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(spec.isSigned ? (val >= 0 ? IcePalette.sage : IcePalette.coral) : IcePalette.ink)
                        } else {
                            Text("—")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                        if let d = spec.item?.delta, abs(d) >= 0.005 {
                            Text(spec.isPercent ? String(format: "%+.2fpp", d) : String(format: "%+.2f", d))
                                .font(.system(size: 10.5, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(d >= 0 ? IcePalette.warmingInk : IcePalette.aqua)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 8)
                    .iceSubTile(cornerRadius: 10)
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
                            .foregroundStyle(IceHue.crimson.mark.opacity(0.45))
                            .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [4, 3]))
                        ForEach(Array(spreadSeries.enumerated()), id: \.element.id) { idx, pt in
                            AreaMark(
                                x: .value("日", idx),
                                yStart: .value("零", 0.0),
                                yEnd: .value("利差", pt.value)
                            )
                            .foregroundStyle(IceHue.indigo.areaGradient(topOpacity: 0.22, bottomOpacity: 0.02))
                            .interpolationMethod(.catmullRom)
                            LineMark(
                                x: .value("日", idx),
                                y: .value("利差", pt.value)
                            )
                            .foregroundStyle(IceHue.indigo.mark)
                            .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                            .interpolationMethod(.catmullRom)
                        }
                        if let sel = selectedSpreadIdx, sel >= 0, sel < spreadSeries.count {
                            RuleMark(x: .value("选中", sel))
                                .foregroundStyle(IcePalette.ink.opacity(0.35))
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
        .icePaperCard(cornerRadius: 20, padding: 16)
    }

    private func fullYieldCurveChart(
        _ points: [OfficialCurvePointDTO],
        active: OfficialCurvePointDTO?
    ) -> some View {
        let allValues = points.flatMap { pt -> [Double] in
            if let prev = pt.prev1m { return [pt.current, prev] }
            return [pt.current]
        }
        let minY = max(0, (allValues.min() ?? 3.0) - 0.25)
        let maxY = (allValues.max() ?? 5.5) + 0.25

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("美债全期限收益率曲线（1M–30Y）")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.inkSecondary)
                Spacer()
                if let active {
                    let diffBp: String = {
                        guard let prev = active.prev1m else { return "" }
                        let bp = Int(((active.current - prev) * 100).rounded())
                        return String(format: " (%+dbp)", bp)
                    }()
                    Text("\(active.tenor) · \(String(format: "%.2f%%", active.current))\(diffBp)")
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.sky)
                } else {
                    HStack(spacing: 8) {
                        HStack(spacing: 4) {
                            Circle().fill(IceHue.sky.mark).frame(width: 6.5, height: 6.5)
                            Text("今日")
                                .font(.system(size: 10.5))
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                        HStack(spacing: 4) {
                            Rectangle()
                                .fill(IcePalette.inkTertiary.opacity(0.6))
                                .frame(width: 10, height: 1.5)
                            Text("1个月前")
                                .font(.system(size: 10.5))
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                    }
                }
            }

            Chart {
                ForEach(points) { pt in
                    if let prev = pt.prev1m {
                        LineMark(
                            x: .value("期限", pt.tenor),
                            y: .value("收益率", prev),
                            series: .value("对比", "1个月前")
                        )
                        .foregroundStyle(IcePalette.inkTertiary.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        .interpolationMethod(.catmullRom)
                    }

                    LineMark(
                        x: .value("期限", pt.tenor),
                        y: .value("收益率", pt.current),
                        series: .value("对比", "今日")
                    )
                    .foregroundStyle(IceHue.sky.toneGradient)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .interpolationMethod(.catmullRom)

                    PointMark(
                        x: .value("期限", pt.tenor),
                        y: .value("收益率", pt.current)
                    )
                    .symbol {
                        let sel = active?.tenor == pt.tenor
                        Circle()
                            .fill(sel ? IceHue.indigo.mark : IceHue.sky.mark)
                            .frame(width: sel ? 9.5 : 7, height: sel ? 9.5 : 7)
                            .overlay { Circle().stroke(.white, lineWidth: 1.8) }
                    }
                }

                if let active {
                    RuleMark(x: .value("选中", active.tenor))
                        .foregroundStyle(IcePalette.ink.opacity(0.32))
                        .lineStyle(StrokeStyle(lineWidth: 1.0, dash: [3, 3]))
                }
            }
            .chartXSelection(value: $selectedCurveTenor)
            .chartYScale(domain: minY...maxY)
            .chartXAxis {
                AxisMarks { val in
                    AxisValueLabel {
                        if let t = val.as(String.self) {
                            Text(t)
                                .font(.system(size: 10.5, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { val in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                        .foregroundStyle(IcePalette.hairline)
                    AxisValueLabel {
                        if let d = val.as(Double.self) {
                            Text(String(format: "%.2f%%", d))
                                .font(.system(size: 10.5))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                    }
                }
            }
            .frame(height: 150)
            .sensoryFeedback(.selection, trigger: selectedCurveTenor)
        }
    }

    // MARK: - 3. Official US Inflation & Employment

    private func inflationAndJobsSection(_ fn: OfficialMacroFundamentalsDTO) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            IceSectionHeader("美国通胀与就业官方读数", accent: .coral, trailingTitle: "BLS · BEA")

            HStack(spacing: 8) {
                macroPillar("CPI 同比", item: fn.cpiYoy, hue: .coral)
                macroPillar("核心 PCE", item: fn.corePceYoy, hue: .indigo)
                macroPillar("失业率", item: fn.unemploymentRate, hue: .sky)
            }
        }
        .icePaperCard(cornerRadius: 20, padding: 16)
    }

    // MARK: - 4. Official US Macro Calendar Countdown

    private func macroCalendarSection(_ events: [OfficialMacroCalendarEventDTO]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            IceSectionHeader("美国官方宏观日程", accent: .aqua, trailingTitle: "Fed · BLS · BEA")
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 8)

            ForEach(Array(events.prefix(6).enumerated()), id: \.element.id) { idx, ev in
                let hue: IceHue = ev.importance == "P0" ? .crimson : .sky
                HStack(spacing: 12) {
                    Text(ev.countdownLabel ?? ev.date)
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(hue.ink)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(hue.pillFill, in: Capsule(style: .continuous))
                        .frame(minWidth: 62, alignment: .leading)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(ev.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(IcePalette.ink)
                            .lineLimit(2)
                        HStack(spacing: 5) {
                            Text(ev.displayScheduleText)
                                .monospacedDigit()
                            if let agency = ev.agency, !agency.isEmpty {
                                Text("· \(agency)")
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                        .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    if let cat = ev.categoryLabel, !type.isAccessibilitySize {
                        Text(cat)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 11)

                if idx < min(events.count, 6) - 1 {
                    IceHairline(insetLeading: 16)
                }
            }
        }
        .padding(.bottom, 6)
        .icePaperCard(cornerRadius: 20, padding: 0)
    }

    private func macroPillar(_ title: String, item: OfficialMacroValueDTO?, hue: IceHue) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(IcePalette.inkSecondary)
            Text(item?.value.map { String(format: "%.2f%%", $0) } ?? "—")
                .font(.title3.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(hue.ink)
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
        .iceMistCard(hue: hue, cornerRadius: 13, padding: 11)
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
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .iceSubTile(cornerRadius: 11)
    }
}
