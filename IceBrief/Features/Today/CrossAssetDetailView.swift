import SwiftUI

/// 全屏跨资产详情页（黄金 / WTI 原油 / 10Y 美债 / VIX / 比特币 / 美元指数）
/// 直接复用 ProFinancialChartView 专业 K 线 + 技术指标引擎 + 52 周区间 + 冰度联动解析
struct CrossAssetDetailView: View {
    let route: CrossAssetRoute
    @Bindable var store: AppStore

    @State private var chartWindow = ChartHistory([]).window(count: 0)
    @State private var detail: CrossAssetDetailResponseDTO?
    @State private var loadState: LoadState = .idle
    @State private var selectedRange: ChartTimeRange = .threeMonths
    @State private var selectedBarIndex: Int?

    private var rangeAPIParam: String {
        switch selectedRange {
        case .oneMonth: return "1m"
        case .threeMonths: return "3m"
        case .sixMonths: return "6m"
        case .oneYear: return "1y"
        }
    }

    private var unitSpec: (prefix: String, suffix: String, decimals: Int) {
        let unit = detail?.unit ?? {
            switch route.key.uppercased() {
            case "US10Y": return "yield"
            case "VIX": return "index"
            case "USD": return "fx"
            default: return "usd"
            }
        }()
        switch unit {
        case "yield": return ("", "%", 2)
        case "index": return ("", "", 1)
        case "fx": return ("", "", 2)
        default:
            let price = detail?.quote.price ?? route.initialAsset?.price ?? 100
            return ("$", "", price >= 1000 ? 0 : 2)
        }
    }

    private var visibleBars: [OHLCBar] { chartWindow.bars }

    private func apply(_ value: CrossAssetDetailResponseDTO, stale: Bool) {
        detail = value
        chartWindow = ChartHistory(value.bars).window(count: value.visibleCount)
        selectedBarIndex = nil
        loadState = .loaded(isStale: stale)
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                headerQuoteStage

                if loadState.isLoading && detail == nil {
                    ProgressView("正在加载 \(route.name) 历史行情与指标…")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 72)
                } else if let err = loadState.errorMessage, detail == nil {
                    VStack(spacing: 12) {
                        ContentUnavailableView(
                            "行情暂不可用",
                            systemImage: "wifi.exclamationmark",
                            description: Text(err)
                        )
                        Button("重新加载") {
                            Task { await load(forceRefresh: true) }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(IcePalette.sky)
                    }
                    .padding(.vertical, 48)
                } else if let detail {
                    if !detail.bars.isEmpty {
                        ProFinancialChartView(
                            window: chartWindow,
                            unitPrefix: unitSpec.prefix,
                            unitSuffix: unitSpec.suffix,
                            priceDecimals: unitSpec.decimals,
                            currentPrice: detail.quote.price,
                            selectedBarIndex: $selectedBarIndex
                        )
                        .padding(.top, 4)
                        .opacity(loadState.isLoading ? 0.32 : 1)
                        .allowsHitTesting(!loadState.isLoading)
                        .overlay { if loadState.isLoading { ProgressView() } }
                    }

                    // 轻盈浮白底部周期切换条
                    HStack(spacing: 3) {
                        ForEach(ChartTimeRange.allCases) { r in
                            let sel = selectedRange == r
                            Button {
                                guard selectedRange != r else { return }
                                selectedRange = r
                                selectedBarIndex = nil
                            } label: {
                                Text(r.rawValue)
                                    .font(.footnote.weight(sel ? .bold : .medium))
                                    .foregroundStyle(sel ? IcePalette.sky : IcePalette.inkSecondary)
                                    .frame(maxWidth: .infinity)
                                    .frame(minHeight: 34)
                                    .background {
                                        if sel {
                                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                .fill(Color.white)
                                                .shadow(color: IcePalette.cardShadow, radius: 3, x: 0, y: 1)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                        .strokeBorder(IceHue.sky.pillBorder.opacity(0.8), lineWidth: 0.7)
                                                )
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(IcePalette.hairline, lineWidth: 0.65)
                    )
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .sensoryFeedback(.selection, trigger: selectedRange)
                    if let error = loadState.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(IcePalette.coral)
                            .padding(.horizontal, 16)
                    }

                    IceSectionBand()

                    // 区间高低 & 52 周定位
                    rangeStatsSection(detail)

                    IceSectionBand()

                    // 宏观角色与冰度联动解读
                    macroContextSection(detail)

                    Text(detail.disclaimer)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                        .lineSpacing(3)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 18)
                }
            }
        }
        .background(Color.white.ignoresSafeArea())
        .scrollIndicators(.hidden)
        .refreshable {
            await load(forceRefresh: true)
        }
        .navigationTitle(detail?.name ?? route.name)
        .toolbarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
        .toolbarVisibility(.hidden, for: .tabBar)
        .task(id: "\(route.key)-\(selectedRange.rawValue)") {
            await load(forceRefresh: false)
        }
        .accessibilityIdentifier("cross_asset_detail_view")
    }

    // MARK: - Header Quote Stage

    private var headerQuoteStage: some View {
        let bars = visibleBars
        let activeBar: OHLCBar? = {
            guard let idx = selectedBarIndex, bars.indices.contains(idx) else { return nil }
            return bars[idx]
        }()
        let quote = detail?.quote ?? route.initialAsset
        let displayVal: String = {
            if let b = activeBar { return formatValue(b.close) }
            return quote?.displayValue ?? "—"
        }()
        let deltaDisplay: String = {
            if let b = activeBar, b.open > 0 {
                let pct = ((b.close - b.open) / b.open) * 100
                return IceFormat.signedPercent(pct, digits: 2)
            }
            return quote?.deltaText ?? "—"
        }()
        let toneColor: Color = {
            if let b = activeBar { return b.isGain ? IcePalette.sage : IcePalette.coral }
            return IcePalette.toneColor(quote?.tone ?? "flat")
        }()

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(detail?.name ?? route.name)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                if let sym = detail?.symbol {
                    Text(sym)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(IcePalette.inkSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
                Spacer()
                IcePillBadge("公开延迟参考", color: IcePalette.sky)
            }

            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(displayVal)
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .tracking(-1.0)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(IcePalette.ink)

                VStack(alignment: .leading, spacing: 2) {
                    Text(deltaDisplay)
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(toneColor)
                    Text(activeBar.map { "\($0.date) · K 线定位" } ?? (quote?.source ?? "公开参考快照"))
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(activeBar != nil ? IcePalette.sky : IcePalette.inkTertiary)
                }
                Spacer()
            }

            if let b = activeBar {
                HStack(spacing: 0) {
                    miniCol("开盘", formatValue(b.open))
                    miniCol("最高", formatValue(b.high))
                    miniCol("最低", formatValue(b.low))
                    miniCol("收盘", formatValue(b.close))
                }
                .padding(.vertical, 8)
                .overlay(alignment: .top) { IceHairline() }
                .overlay(alignment: .bottom) { IceHairline() }
            } else if let s = detail?.stats {
                HStack(spacing: 0) {
                    miniCol("开盘", s.dayOpen.map(formatValue) ?? "—")
                    miniCol("最高", s.dayHigh.map(formatValue) ?? "—")
                    miniCol("最低", s.dayLow.map(formatValue) ?? "—")
                    miniCol("昨收", s.prevClose.map(formatValue) ?? "—")
                }
                .padding(.vertical, 8)
                .overlay(alignment: .top) { IceHairline() }
                .overlay(alignment: .bottom) { IceHairline() }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(Color.white)
    }

    private func rangeStatsSection(_ detail: CrossAssetDetailResponseDTO) -> some View {
        let s = detail.stats
        return VStack(alignment: .leading, spacing: 14) {
            IceSectionHeader("区间波动与 52 周定位", trailingTitle: detail.range.uppercased())

            HStack(spacing: 0) {
                miniCol("区间高点", s.highPeriod.map(formatValue) ?? "—")
                miniCol("区间低点", s.lowPeriod.map(formatValue) ?? "—")
                miniCol("52W 最高", s.high52w.map(formatValue) ?? "—")
                miniCol("52W 最低", s.low52w.map(formatValue) ?? "—")
            }

            if let hi = s.high52w, let lo = s.low52w, hi > lo, let cur = s.latestPrice {
                let pos = TargetPriceGeometry.normalizedPosition(value: cur, low: lo, high: hi)
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("52 周位置")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.inkSecondary)
                        Spacer()
                        Text(String(format: "当前 %.0f%% 分位", pos * 100))
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.sky)
                    }
                    GeometryReader { geo in
                        let w = max(geo.size.width, 1)
                        let clamped = min(max(pos, 0), 1)
                        let fillW = max(6, w * clamped)
                        ZStack(alignment: .leading) {
                            Capsule(style: .continuous)
                                .fill(IcePalette.subSurface)
                                .frame(height: 6)
                            Capsule(style: .continuous)
                                .fill(IceHue.sky.toneGradient)
                                .frame(width: fillW, height: 6.5)
                            Circle()
                                .fill(Color.white)
                                .frame(width: 14, height: 14)
                                .overlay(Circle().strokeBorder(IceHue.sky.mark, lineWidth: 3))
                                .shadow(color: IceHue.sky.mark.opacity(0.25), radius: 2, y: 1)
                                .offset(x: min(max(0, w * clamped - 7), w - 14))
                        }
                        .frame(maxHeight: .infinity)
                    }
                    .frame(height: 16)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.white)
    }

    private func macroContextSection(_ detail: CrossAssetDetailResponseDTO) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader("宏观定位与冰度联动")

            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("核心定价逻辑")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(IcePalette.inkSecondary)
                    Text(detail.macroRole)
                        .font(.footnote)
                        .foregroundStyle(IcePalette.ink)
                        .lineSpacing(3.5)
                }

                IceHairline()

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: "cube.transparent")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.sky)
                        Text("与「美股冰度」关系")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(IcePalette.sky)
                    }
                    Text(detail.iceLinkHint)
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(3.5)
                }
            }
            .iceMistCard(hue: .sky, cornerRadius: 15, padding: 14)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.white)
    }

    private func miniCol(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(IcePalette.inkTertiary)
            Text(value)
                .font(.footnote.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(IcePalette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func formatValue(_ val: Double) -> String {
        let dec = (unitSpec.prefix == "$" && abs(val) >= 1000) ? 0 : unitSpec.decimals
        return "\(unitSpec.prefix)\(String(format: "%.\(dec)f", val))\(unitSpec.suffix)"
    }

    private func load(forceRefresh: Bool) async {
        let range = rangeAPIParam
        if detail?.range.lowercased() != range {
            loadState = .loading
            if let cached = await store.api.cachedCrossAssetDetail(key: route.key, range: range) {
                guard !Task.isCancelled, range == rangeAPIParam else { return }
                apply(cached, stale: true)
            }
        }
        do {
            let res = try await store.api.fetchCrossAssetDetail(key: route.key, range: range, forceRefresh: forceRefresh)
            guard !Task.isCancelled, range == rangeAPIParam else { return }
            apply(res.value, stale: res.isStale)
        } catch {
            guard !Task.isCancelled, range == rangeAPIParam else { return }
            if detail?.range.lowercased() != range { detail = nil }
            loadState = .failed(error.localizedDescription)
        }
    }
}
