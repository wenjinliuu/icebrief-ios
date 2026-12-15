import Charts
import SwiftUI
#if canImport(Translation)
@preconcurrency import Translation
#endif

private enum StockChartStyle: String, CaseIterable, Identifiable {
    case candle = "K 线"
    case line = "走势"

    var id: String { rawValue }
}

private enum StockDetailTab: String, CaseIterable, Identifiable {
    case overview = "概览"
    case financials = "财报"
    case news = "资讯"
    case profile = "简况"

    var id: String { rawValue }
}

/// 专业券商级全屏个股终端（无抽屉、无卡片堆叠、纯白全宽 K 线直铺 + 成交量 + 目标价参考线 + 吸顶四分段）
struct StockHubView: View {
    let symbol: String
    @Bindable var store: AppStore

    @State private var hub: StockHubResponseDTO?
    @State private var loadState: LoadState = .idle
    @State private var activeTab: StockDetailTab = .overview
    @State private var chartStyle: StockChartStyle = .candle
    @State private var showTargetOverlay = true
    @State private var optionWindowDays: Int = 14
    @State private var selectedBarIndex: Int?
    @State private var selectedOptionIndex: Int?

    // Multi-BYOK 状态（K 线、实时价/估值与公司媒体新闻各自按能力分工、独立降级）
    @State private var selectedRange: ChartTimeRange = .threeMonths
    @State private var byokConfig: BYOKMultiConfig = BYOKMultiConfig()
    @State private var byokBars: [OHLCBar] = []
    @State private var byokError: String?
    @State private var byokLoading = false
    @State private var byokNews: [StockNewsItemDTO] = []
    @State private var byokNewsLoading = false
    @State private var byokNewsError: String?
    @State private var byokEnrichment = BYOKStockEnrichment()
    @State private var showBYOKSheet = false
    @State private var activeNewsURL: IdentifiableURL?
    @State private var onDemandTranslations: [String: String] = [:]
    @State private var isTranslatingNews = false
    @State private var isTranslatingBYOK = false
    @State private var byokPackNeedsDownload = false
    @State private var manualBYOKTranslateToken = 0
    @State private var nativeTranslateText: String = ""
    @State private var showNativeTranslation = false

    private var pendingBYOKTexts: [String] {
        guard store.newsLanguageMode != .original else { return [] }
        var out: [String] = []
        var seen = Set<String>()
        for item in byokNews.prefix(10) where item.isEnglishSource && item.isBYOK {
            if item.headlineZh == nil && onDemandTranslations[item.headline] == nil && seen.insert(item.headline).inserted {
                out.append(item.headline)
            }
            if !item.summary.isEmpty && item.summaryZh == nil && onDemandTranslations[item.summary] == nil && seen.insert(item.summary).inserted {
                out.append(item.summary)
            }
        }
        return Array(out.prefix(16))
    }

    private var canonicalSymbol: String {
        hub?.symbol ?? LocalSymbolResolver.resolve(symbol) ?? symbol.uppercased()
    }

    private let detailTabOptions: [IceUnderlineTabBar<StockDetailTab>.Option] =
        StockDetailTab.allCases.map { .init(id: $0, title: $0.rawValue) }

    private let optionWindowOptions: [IceLiquidSegmentedBar<Int>.Option] = [
        .init(id: 14, title: "近 14 日"),
        .init(id: 30, title: "近 30 日"),
    ]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                if loadState.isLoading && hub == nil {
                    ProgressView("正在加载 \(canonicalSymbol) 行情与档案…")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 80)
                } else if let err = loadState.errorMessage, hub == nil {
                    errorStateView(err)
                } else if let hub {
                    let effectivePrice = byokEnrichment.quote?.price ?? byokBars.last?.close ?? hub.quoteSnapshot?.price

                    // 1. 纯白直铺报价头 + 盘口/关键指标横带
                    brokerageQuoteHeader(hub, effectivePrice: effectivePrice)

                    // 2. 全宽无框直铺 K 线 + 底部成交量柱 + 外资目标价参考线
                    edgeToEdgeChartStage(hub, effectivePrice: effectivePrice)

                    IceSectionBand()

                    // 3. 吸顶 4 分段专业内容区（概览 | 财报 | 资讯 | 简况）
                    Section {
                        switch activeTab {
                        case .overview:
                            overviewTabContent(hub, effectivePrice: effectivePrice)
                        case .financials:
                            financialsTabContent(hub)
                        case .news:
                            newsTabContent(hub)
                        case .profile:
                            profileTabContent(hub)
                        }

                        Text(hub.disclaimer)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkTertiary)
                            .lineSpacing(3)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 18)
                    } header: {
                        IceUnderlineTabBar(selection: $activeTab, options: detailTabOptions)
                    }
                }
            }
        }
        .background(Color.white.ignoresSafeArea())
        .scrollIndicators(.hidden)
        .refreshable {
            await loadAll(forceRefresh: true)
        }
        .toolbarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
        .toolbarVisibility(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 1) {
                    Text(canonicalSymbol)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                    if let name = hub?.name, !name.isEmpty {
                        Text(name)
                            .font(.system(size: 10.5))
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineLimit(1)
                    }
                }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    showBYOKSheet = true
                } label: {
                    Image(systemName: byokConfig.hasAnyKey ? "key.fill" : "key")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(byokConfig.hasAnyKey ? IcePalette.aqua : IcePalette.inkSecondary)
                }
                .accessibilityLabel("配置数据源 Key")

                if let url = AppConfig.appleStocksURL(for: canonicalSymbol) {
                    Link(destination: url) {
                        Image(systemName: "arrow.up.right.square")
                            .font(.footnote.weight(.semibold))
                    }
                    .accessibilityLabel("在 Apple 股市中查看")
                }

                let watched = store.isWatched(canonicalSymbol)
                Button {
                    store.toggleWatchlist(canonicalSymbol)
                } label: {
                    Image(systemName: watched ? "star.fill" : "star")
                        .foregroundStyle(watched ? IcePalette.amber : IcePalette.ink)
                        .symbolEffect(.bounce, value: watched)
                }
                .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: watched)
                .accessibilityLabel(watched ? "移出自选" : "加入自选")
            }
        }
        .task(id: symbol) {
            await loadAll(forceRefresh: false)
        }
        .sheet(isPresented: $showBYOKSheet) {
            BYOKConfigSheet {
                Task { await refreshBYOKIfConfigured() }
            }
            .presentationDetents([.medium, .large])
            .presentationCornerRadius(24)
        }
        .sheet(item: $activeNewsURL) { item in
            SafariSheetView(url: item.url)
                .ignoresSafeArea()
        }
        .modifier(NativeNewsTranslationModifier(isPresented: $showNativeTranslation, text: nativeTranslateText))
        .modifier(
            OnDeviceBatchNewsTranslatorModifier(
                pendingTexts: pendingBYOKTexts,
                enabled: store.newsLanguageMode != .original,
                isTranslating: $isTranslatingBYOK,
                packNeedsDownload: $byokPackNeedsDownload,
                manualTriggerToken: manualBYOKTranslateToken
            ) { mapped in
                for (k, v) in mapped {
                    onDemandTranslations[k] = v
                }
            }
        )
        .accessibilityIdentifier("stock_hub_view")
    }

    // MARK: - Data Loading

    private func loadAll(forceRefresh: Bool) async {
        if hub == nil {
            if let cached = await store.api.cachedStock(symbol: symbol) {
                hub = cached
                loadState = .loaded(isStale: false)
            } else {
                loadState = .loading
            }
        }
        do {
            let res = try await store.api.fetchStock(symbol: symbol, forceRefresh: forceRefresh)
            hub = res.value
            loadState = .loaded(isStale: res.isStale)
        } catch {
            if hub == nil {
                loadState = .failed(error.localizedDescription)
            }
        }
        await refreshBYOKIfConfigured()
    }

    private func mergedNews(for hub: StockHubResponseDTO) -> [StockNewsItemDTO] {
        BYOKStockNewsMerger.merge(official: hub.news ?? [], byok: byokNews, limit: 12)
    }

    private func refreshBYOKIfConfigured() async {
        let cfg = await BYOKMarketClient.shared.multiConfig()
        byokConfig = cfg
        guard cfg.hasAnyKey else {
            byokBars = []
            byokError = nil
            byokNews = []
            byokNewsError = nil
            byokEnrichment = BYOKStockEnrichment()
            return
        }

        let hasFreeChartProvider = cfg.hasTwelveData || cfg.hasMassive
        byokLoading = hasFreeChartProvider
        byokError = nil
        byokNewsLoading = cfg.newsProvider != nil
        byokNewsError = nil

        let sym = canonicalSymbol
        let range = selectedRange

        async let barsResult = loadOptionalBYOKBarsResult(symbol: sym, range: range, enabled: hasFreeChartProvider)
        async let newsResult = loadBYOKNewsResult(symbol: sym, hasNewsProvider: cfg.newsProvider != nil)
        async let enrichTask = BYOKMarketClient.shared.fetchStockEnrichment(symbol: sym)

        if let res = await barsResult {
            switch res {
            case .success(let bars):
                byokBars = bars
                selectedBarIndex = nil
            case .failure(let error):
                byokBars = []
                byokError = error.localizedDescription
            }
        } else {
            byokBars = []
            byokError = nil
        }
        byokLoading = false

        switch await newsResult {
        case .success(let news):
            byokNews = news
        case .failure(let error):
            byokNews = []
            byokNewsError = error.localizedDescription
        }
        byokNewsLoading = false

        byokEnrichment = await enrichTask
    }

    private func loadOptionalBYOKBarsResult(symbol: String, range: ChartTimeRange, enabled: Bool) async -> Result<[OHLCBar], Error>? {
        guard enabled else { return nil }
        do {
            return .success(try await BYOKMarketClient.shared.fetchBars(symbol: symbol, range: range))
        } catch {
            return .failure(error)
        }
    }

    private func loadBYOKNewsResult(symbol: String, hasNewsProvider: Bool) async -> Result<[StockNewsItemDTO], Error> {
        guard hasNewsProvider else { return .success([]) }
        do {
            return .success(try await BYOKMarketClient.shared.fetchCompanyNews(symbol: symbol))
        } catch {
            return .failure(error)
        }
    }

    private func errorStateView(_ message: String) -> some View {
        VStack(spacing: 14) {
            ContentUnavailableView(
                "个股数据暂不可用",
                systemImage: "wifi.exclamationmark",
                description: Text(message)
            )
            Button("重新加载") {
                Task { await loadAll(forceRefresh: true) }
            }
            .buttonStyle(.borderedProminent)
            .tint(IcePalette.sky)
        }
        .padding(.vertical, 48)
    }

    // MARK: - 1. Pure-White Brokerage Quote Header

    private func brokerageQuoteHeader(_ hub: StockHubResponseDTO, effectivePrice: Double?) -> some View {
        let activeBar: OHLCBar? = {
            guard let idx = selectedBarIndex, idx >= 0, idx < byokBars.count else { return nil }
            return byokBars[idx]
        }()
        let liveQuote = byokEnrichment.quote
        let displayPrice = activeBar?.close ?? effectivePrice
        let displayDelta: Double? = {
            if let activeBar { return activeBar.close - activeBar.open }
            return liveQuote?.change
        }()
        let displayChgPct: Double? = {
            if let activeBar, activeBar.open > 0 {
                return ((activeBar.close - activeBar.open) / activeBar.open) * 100.0
            }
            if let liveChg = liveQuote?.changePct { return liveChg }
            if byokBars.count >= 2, let last = byokBars.last, let prev = byokBars.dropLast().last, prev.close > 0 {
                return ((last.close - prev.close) / prev.close) * 100.0
            }
            return hub.quoteSnapshot?.changePct
        }()
        let priceToneColor: Color = {
            guard let chg = displayChgPct else { return IcePalette.ink }
            return chg >= 0 ? IcePalette.sage : IcePalette.coral
        }()

        return VStack(alignment: .leading, spacing: 12) {
            // 身份行（精炼无多余框）
            HStack(spacing: 10) {
                StockLogoView(symbol: hub.symbol, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(hub.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(IcePalette.ink)
                            .lineLimit(1)
                        if let ex = shortExchange(byokEnrichment.profile?.exchange ?? hub.fundamentals?.profile?.exchange) {
                            Text(ex)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(IcePalette.inkSecondary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        }
                    }
                    HStack(spacing: 6) {
                        if let seg = hub.primarySegment {
                            Text(seg)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(IcePalette.sky)
                        }
                        if let g = hub.globalCode {
                            Text("· \(g) → \(hub.symbol)")
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                    }
                }
                Spacer()
            }

            // 超大等宽证券报价行
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(displayPrice.map { String(format: "$%.2f", $0) } ?? "—")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .tracking(-1.0)
                    .foregroundStyle(IcePalette.ink)
                    .contentTransition(.numericText(value: displayPrice ?? 0))

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        if let d = displayDelta {
                            Text(String(format: "%+.2f", d))
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(priceToneColor)
                        }
                        if let pct = displayChgPct {
                            Text(IceFormat.signedPercent(pct, digits: 2))
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(priceToneColor)
                        }
                    }
                    if let activeBar {
                        Text("\(activeBar.date) · K 线定位")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.sky)
                    } else {
                        Text(liveQuote?.source ?? (byokConfig.hasAnyKey ? byokConfig.statusSummary : "公开参考快照"))
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
                Spacer()
            }

            // 盘口 OHLC 或 4 格精简速览条
            if let bar = activeBar {
                HStack(spacing: 0) {
                    quoteMiniMetric("开盘", String(format: "$%.2f", bar.open))
                    quoteMiniMetric("最高", String(format: "$%.2f", bar.high))
                    quoteMiniMetric("最低", String(format: "$%.2f", bar.low))
                    quoteMiniMetric("成交量", formatVolume(bar.volume))
                }
                .padding(.vertical, 9)
                .overlay(alignment: .top) { IceHairline() }
                .overlay(alignment: .bottom) { IceHairline() }
            } else if let q = liveQuote, (q.open != nil || q.high != nil || q.low != nil || q.prevClose != nil) {
                HStack(spacing: 0) {
                    quoteMiniMetric("今开", q.open.map { String(format: "$%.2f", $0) } ?? "—")
                    quoteMiniMetric("最高", q.high.map { String(format: "$%.2f", $0) } ?? "—")
                    quoteMiniMetric("最低", q.low.map { String(format: "$%.2f", $0) } ?? "—")
                    quoteMiniMetric("昨收", q.prevClose.map { String(format: "$%.2f", $0) } ?? "—")
                }
                .padding(.vertical, 9)
                .overlay(alignment: .top) { IceHairline() }
                .overlay(alignment: .bottom) { IceHairline() }
            } else if let m = byokEnrichment.metrics, m.hasAnyMetric {
                HStack(spacing: 0) {
                    quoteMiniMetric("总市值", formatCap(byokEnrichment.profile?.marketCapM))
                    quoteMiniMetric("PE (TTM)", m.peTTM.map { String(format: "%.1fx", $0) } ?? "—")
                    quoteMiniMetric("52W 高", m.week52High.map { String(format: "$%.1f", $0) } ?? "—")
                    quoteMiniMetric("52W 低", m.week52Low.map { String(format: "$%.1f", $0) } ?? "—")
                }
                .padding(.vertical, 9)
                .overlay(alignment: .top) { IceHairline() }
                .overlay(alignment: .bottom) { IceHairline() }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(Color.white)
    }

    private func quoteMiniMetric(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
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

    // MARK: - 2. Full-Bleed Edge-to-Edge Candlestick + Volume + Target Price Overlay Stage

    private func edgeToEdgeChartStage(_ hub: StockHubResponseDTO, effectivePrice: Double?) -> some View {
        let usdTargetMedian: Double? = (hub.ratings.currency == "美元") ? hub.ratings.median : nil
        let targetUpside: Double? = {
            guard let med = usdTargetMedian, let cur = effectivePrice else { return nil }
            return TargetPriceGeometry.impliedDeltaPct(target: med, current: cur)
        }()
        let markers = BYOKChartOverlay.annotate(
            bars: byokBars,
            options: hub.options.series30d,
            targets: hub.ratings.targets
        )

        return VStack(alignment: .leading, spacing: 10) {
            // 图表顶部工具条（左：K 线 / 走势；右：外资目标价叠加开关）
            if !byokBars.isEmpty {
                HStack(spacing: 8) {
                    HStack(spacing: 2) {
                        ForEach(StockChartStyle.allCases) { style in
                            let sel = chartStyle == style
                            Button {
                                withAnimation(IceSpring.crisp) { chartStyle = style }
                            } label: {
                                Text(style.rawValue)
                                    .font(.caption.weight(sel ? .bold : .medium))
                                    .foregroundStyle(sel ? IcePalette.ink : IcePalette.inkSecondary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(sel ? Color.white : Color.clear)
                                            .shadow(color: sel ? Color.black.opacity(0.06) : .clear, radius: 2, y: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(2)
                    .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .sensoryFeedback(.selection, trigger: chartStyle)

                    Spacer()

                    if let med = usdTargetMedian {
                        Button {
                            withAnimation(IceSpring.crisp) { showTargetOverlay.toggle() }
                        } label: {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(showTargetOverlay ? IcePalette.sky : IcePalette.inkTertiary)
                                    .frame(width: 6, height: 6)
                                Text("目标价 \(IceFormat.currencyAmount(med, currency: "美元"))")
                                    .font(.caption.weight(.semibold))
                                    .monospacedDigit()
                                if let up = targetUpside {
                                    Text(IceFormat.signedPercent(up, digits: 1))
                                        .font(.caption.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(up >= 0 ? IcePalette.sage : IcePalette.coral)
                                }
                            }
                            .foregroundStyle(showTargetOverlay ? IcePalette.ink : IcePalette.inkTertiary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(showTargetOverlay ? IcePalette.glacier : IcePalette.subSurface)
                            )
                        }
                        .buttonStyle(.plain)
                        .sensoryFeedback(.selection, trigger: showTargetOverlay)
                    }
                }
                .padding(.horizontal, 16)
            }

            // 全宽直铺图表本体（无任何卡片边框）
            if byokConfig.hasTwelveData || byokConfig.hasMassive {
                if byokLoading {
                    ProgressView("加载 K 线与成交量…")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 248)
                } else if let byokError {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(byokError)
                            .font(.footnote)
                            .foregroundStyle(IcePalette.coral)
                        Button("检查个人行情 Key") { showBYOKSheet = true }
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(IcePalette.sky)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 24)
                } else if !byokBars.isEmpty {
                    fullBleedPriceAndVolumeChart(
                        bars: byokBars,
                        markers: markers,
                        targetMedian: usdTargetMedian,
                        targetUpside: targetUpside
                    )

                    if !markers.isEmpty {
                        ScrollView(.horizontal) {
                            HStack(spacing: 6) {
                                ForEach(markers.suffix(5)) { m in
                                    IcePillBadge(
                                        "\(m.date.suffix(5)) \(m.label)",
                                        color: m.kind == .optionSurge ? IcePalette.sky : IcePalette.indigo
                                    )
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                        .scrollIndicators(.hidden)
                    }
                }

                // 券商级底部周期切换条（直铺纯白，零外框）
                HStack(spacing: 0) {
                    ForEach(ChartTimeRange.allCases) { r in
                        let sel = selectedRange == r
                        Button {
                            guard selectedRange != r else { return }
                            withAnimation(IceSpring.crisp) {
                                selectedRange = r
                            }
                            Task { await refreshBYOKIfConfigured() }
                        } label: {
                            Text(r.rawValue)
                                .font(.footnote.weight(sel ? .bold : .medium))
                                .foregroundStyle(sel ? IcePalette.ink : IcePalette.inkSecondary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 34)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(sel ? IcePalette.subSurface : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 2)
                .sensoryFeedback(.selection, trigger: selectedRange)
            } else {
                // 未配置 K 线 Key 时的清爽纯白引导槽（不抢财报与目标价主内容）
                VStack(alignment: .leading, spacing: 10) {
                    if let med = usdTargetMedian {
                        HStack(spacing: 8) {
                            Text("外资目标中位")
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkSecondary)
                            Text(IceFormat.currencyAmount(med, currency: "美元"))
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.sky)
                            if let up = targetUpside {
                                IcePillBadge("较现价 \(IceFormat.signedPercent(up, digits: 1))", color: up >= 0 ? IcePalette.sage : IcePalette.coral)
                            }
                            Spacer()
                        }
                    }

                    Button {
                        showBYOKSheet = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "chart.bar.xaxis")
                                .font(.title3)
                                .foregroundStyle(IcePalette.sky)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("接入免费 K 线与实时报价（Multi-BYOK）")
                                    .font(.footnote.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                Text("支持 Twelve Data 日 K 线 + Finnhub 实时价与估值，仅存本机 Keychain 直连")
                                    .font(.caption)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .lineLimit(2)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(IcePalette.sky)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .iceCrystallinePress()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
        }
        .padding(.bottom, 12)
        .background(Color.white)
    }

    private func fullBleedPriceAndVolumeChart(
        bars: [OHLCBar],
        markers: [ChartEventMarker],
        targetMedian: Double?,
        targetUpside: Double?
    ) -> some View {
        let lowVal = bars.map(\.low).min() ?? 0
        let highVal = bars.map(\.high).max() ?? 100
        let yCalc = TargetPriceGeometry.chartYDomain(
            candleLow: lowVal,
            candleHigh: highVal,
            targetMedian: targetMedian,
            includeTargetOverlay: showTargetOverlay
        )
        let indexByDate = Dictionary(uniqueKeysWithValues: bars.enumerated().map { ($0.element.date, $0.offset) })
        let maxVol = max(bars.map(\.volume).max() ?? 1, 1)

        return VStack(spacing: 0) {
            // 若目标价超出 K 线区间 ±55%，在图顶/底显示清晰指示条，保持蜡烛最佳纵横比
            if showTargetOverlay, let med = targetMedian, !yCalc.targetFitsInChart {
                HStack(spacing: 6) {
                    Image(systemName: med > highVal ? "arrow.up.right" : "arrow.down.right")
                        .font(.system(size: 10, weight: .bold))
                    Text("外资目标中位 \(IceFormat.currencyAmount(med, currency: "美元"))")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                    if let up = targetUpside {
                        Text("(\(IceFormat.signedPercent(up, digits: 1)))")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                    }
                    Spacer()
                }
                .foregroundStyle(IcePalette.sky)
                .padding(.horizontal, 16)
                .padding(.bottom, 4)
            }

            // 上层：全宽 K 线 / 走势图（78%）
            Chart {
                if chartStyle == .candle {
                    ForEach(Array(bars.enumerated()), id: \.element.id) { idx, bar in
                        let color = bar.isGain ? IcePalette.sage : IcePalette.coral
                        RuleMark(
                            x: .value("日", idx),
                            yStart: .value("最低", bar.low),
                            yEnd: .value("最高", bar.high)
                        )
                        .foregroundStyle(color)
                        .lineStyle(StrokeStyle(lineWidth: 1.2))

                        RectangleMark(
                            x: .value("日", idx),
                            yStart: .value("开盘", min(bar.open, bar.close)),
                            yEnd: .value("收盘", max(bar.open, bar.close)),
                            width: .ratio(0.66)
                        )
                        .foregroundStyle(color)
                        .cornerRadius(1)
                    }
                } else {
                    let isPeriodGain = (bars.last?.close ?? 0) >= (bars.first?.open ?? 0)
                    let lineColor = isPeriodGain ? IcePalette.sage : IcePalette.coral
                    ForEach(Array(bars.enumerated()), id: \.element.id) { idx, bar in
                        AreaMark(
                            x: .value("日", idx),
                            yStart: .value("底", yCalc.domain.lowerBound),
                            yEnd: .value("收盘", bar.close)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [lineColor.opacity(0.16), lineColor.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .interpolationMethod(.monotone)

                        LineMark(
                            x: .value("日", idx),
                            y: .value("收盘", bar.close)
                        )
                        .foregroundStyle(lineColor)
                        .lineStyle(StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.monotone)
                    }
                }

                // 外资目标价中位水平虚线直接叠加在 K 线上
                if showTargetOverlay, let med = targetMedian, yCalc.targetFitsInChart {
                    RuleMark(y: .value("目标中位", med))
                        .foregroundStyle(IcePalette.sky.opacity(0.82))
                        .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                        .annotation(position: .top, alignment: .trailing) {
                            let pctText = targetUpside.map { " \(IceFormat.signedPercent($0, digits: 1))" } ?? ""
                            Text("目标中位 \(IceFormat.currencyAmount(med, currency: "美元"))\(pctText)")
                                .font(.system(size: 10, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.sky)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.white.opacity(0.92), in: Capsule(style: .continuous))
                        }
                }

                // 期权强异动 / 目标价调整事件打点
                ForEach(markers) { m in
                    if let idx = indexByDate[m.date] {
                        PointMark(
                            x: .value("日", idx),
                            y: .value("事件价", m.price)
                        )
                        .foregroundStyle(m.kind == .optionSurge ? IcePalette.sky : IcePalette.indigo)
                        .symbolSize(46)
                    }
                }

                // 手指拖动十字准星竖线
                if let sel = selectedBarIndex, sel >= 0, sel < bars.count {
                    RuleMark(x: .value("选中", sel))
                        .foregroundStyle(IcePalette.ink.opacity(0.45))
                        .lineStyle(StrokeStyle(lineWidth: 1.0, dash: [3, 3]))
                }
            }
            .chartXSelection(value: $selectedBarIndex)
            .chartYScale(domain: yCalc.domain)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { val in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(IcePalette.hairline)
                    AxisValueLabel {
                        if let d = val.as(Double.self) {
                            Text(String(format: "$%.0f", d))
                                .font(.system(size: 10.5))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                    }
                }
            }
            .frame(height: 206)
            .padding(.leading, 8)
            .padding(.trailing, 10)
            .sensoryFeedback(.selection, trigger: selectedBarIndex)

            IceHairline()

            // 下层：同步成交量柱图（22%）
            Chart {
                ForEach(Array(bars.enumerated()), id: \.element.id) { idx, bar in
                    let isSel = selectedBarIndex == idx
                    let c = bar.isGain ? IcePalette.sage : IcePalette.coral
                    BarMark(
                        x: .value("日", idx),
                        y: .value("量", bar.volume)
                    )
                    .foregroundStyle(isSel ? IcePalette.ink : c.opacity(0.36))
                    .cornerRadius(1)
                }
            }
            .chartXSelection(value: $selectedBarIndex)
            .chartYScale(domain: 0...(maxVol * 1.15))
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing, values: [maxVol]) { _ in
                    AxisValueLabel {
                        Text(formatVolume(maxVol))
                            .font(.system(size: 9.5))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }
            .frame(height: 48)
            .padding(.leading, 8)
            .padding(.trailing, 10)
        }
    }

    // MARK: - 3A. Overview Tab (概览：目标价 + 估值共识 + 期权 + AI 链同环节 + 关联冰析)

    @ViewBuilder
    private func overviewTabContent(_ hub: StockHubResponseDTO, effectivePrice: Double?) -> some View {
        // 目标价空间与游标卡尺
        targetPriceSection(hub.ratings, currentPrice: effectivePrice)

        // Finnhub 估值与卖方分布
        if byokEnrichment.hasFundamentals {
            IceSectionBand()
            StockBYOKFundamentalsCard(
                enrichment: byokEnrichment,
                currentPrice: effectivePrice
            )
        }

        // 期权异动柱图
        IceSectionBand()
        optionSeriesSection(hub.options)

        // AI 产业链归属与同环节对比
        if !hub.exposures.isEmpty || !hub.peers.isEmpty {
            IceSectionBand()
            aiChainAndPeersSection(hub)
        }

        // 关联深度冰析
        if !hub.relatedDigests.isEmpty {
            IceSectionBand()
            relatedDigestsSection(hub.relatedDigests)
        }
    }

    // MARK: - 3B. Financials Tab (财报：SEC EDGAR 官方财务 + 资产负债 + 财报日历 + 公告原件)

    @ViewBuilder
    private func financialsTabContent(_ hub: StockHubResponseDTO) -> some View {
        if let fundamentals = hub.fundamentals,
           let fin = fundamentals.financials,
           !fin.periods.isEmpty {
            StockSecFinancialsCard(
                financials: fin,
                filings: fundamentals.recentFilings ?? [],
                upcomingEarnings: byokEnrichment.upcomingEarnings
            ) { url in
                activeNewsURL = IdentifiableURL(url)
            }
        } else {
            ContentUnavailableView(
                "暂无 SEC XBRL 结构化财报",
                systemImage: "chart.bar.doc.horizontal",
                description: Text("该标的尚未同步 SEC EDGAR 季度/年度财报数据，可切换「概览」查看实时估值与期权统计。")
            )
            .padding(.vertical, 48)
        }
    }

    // MARK: - 3C. News Tab (资讯：官方一手 + BYOK 财经媒体 + 机构公开观点)

    @ViewBuilder
    private func newsTabContent(_ hub: StockHubResponseDTO) -> some View {
        stockNewsSection(mergedNews(for: hub))

        if !hub.ratings.recentViews.isEmpty {
            IceSectionBand()
            recentViewsSection(hub.ratings.recentViews)
        }
    }

    // MARK: - 3D. Profile Tab (简况：公司档案 + 行业元数据 + 内部人情绪)

    @ViewBuilder
    private func profileTabContent(_ hub: StockHubResponseDTO) -> some View {
        if let fundamentals = hub.fundamentals, let profile = fundamentals.profile {
            StockCompanyProfileCard(
                profile: profile,
                sourceLabel: fundamentals.source,
                byokProfile: byokEnrichment.profile,
                insiderSentiment: byokEnrichment.insiderSentiment
            ) { url in
                activeNewsURL = IdentifiableURL(url)
            }
        } else {
            ContentUnavailableView(
                "暂无公司档案详情",
                systemImage: "building.2",
                description: Text("可在右上角配置个人 Finnhub Key 获取扩展公司简介与交易所档案。")
            )
            .padding(.vertical, 48)
        }
    }

    // MARK: - Overview Sub-Sections (全部纯白直铺，无卡片框)

    private func targetPriceSection(_ ratings: StockRatingsDTO, currentPrice: Double?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            IceSectionHeader(
                "外资公开目标价",
                trailingTitle: ratings.count > 0 ? "\(ratings.count) 家公开机构" : nil
            )

            if let low = ratings.low, let high = ratings.high, let median = ratings.median {
                let medPos = TargetPriceGeometry.normalizedPosition(value: median, low: low, high: high)
                let curPos: Double? = {
                    guard let cur = currentPrice, ratings.currency == "美元" else { return nil }
                    return TargetPriceGeometry.normalizedPosition(value: cur, low: low, high: high)
                }()
                let upside: Double? = {
                    guard let cur = currentPrice, ratings.currency == "美元" else { return nil }
                    return TargetPriceGeometry.impliedDeltaPct(target: median, current: cur)
                }()

                VStack(spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(IceFormat.currencyAmount(median, currency: ratings.currency))
                            .font(.title2.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.ink)
                        Text("中位目标价")
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                        if let up = upside {
                            IcePillBadge("较现价 \(IceFormat.signedPercent(up, digits: 1))", color: up >= 0 ? IcePalette.sage : IcePalette.coral)
                        }
                        Spacer()
                    }

                    IceRangeGaugeView(medianPosition: medPos, currentPosition: curPos)

                    HStack {
                        Text("最低 \(IceFormat.currencyAmount(low, currency: ratings.currency))")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkSecondary)
                        Spacer()
                        if let cur = currentPrice, ratings.currency == "美元" {
                            Text("现价 \(IceFormat.currencyAmount(cur, currency: "美元"))")
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.ink)
                            Spacer()
                        }
                        Text("最高 \(IceFormat.currencyAmount(high, currency: ratings.currency))")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                }

                if !ratings.targets.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(ratings.targets.suffix(8)) { t in
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(t.org)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(IcePalette.ink)
                                    Text(IceFormat.currencyAmount(t.tp, currency: t.currency))
                                        .font(.subheadline.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.sky)
                                    Text(String(t.date.suffix(5)))
                                        .font(.system(size: 11))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.inkTertiary)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .iceSubTile(cornerRadius: 10)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
            } else {
                Text("近期暂无同币种公开目标价区间记录。")
                    .font(.footnote)
                    .foregroundStyle(IcePalette.inkSecondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.white)
    }

    private func optionSeriesSection(_ options: StockOptionsDTO) -> some View {
        let visible = Array(options.series30d.suffix(optionWindowDays))
        let summaryBadge: String = {
            var parts: [String] = []
            if let callPct = options.callSharePct { parts.append("Call \(callPct)%") }
            if let leap = options.leapTrendPct { parts.append("LEAP \(leap >= 0 ? "+" : "")\(leap)%") }
            return parts.isEmpty ? options.leanLabel : parts.joined(separator: " · ")
        }()
        let activeOpt: StockOptionDayDTO? = {
            guard let idx = selectedOptionIndex, idx >= 0, idx < visible.count else { return nil }
            return visible[idx]
        }()

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("期权异动强度")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                IcePillBadge(summaryBadge, color: IcePalette.optionLeanColor(options.leanLabel))
            }

            IceLiquidSegmentedBar(selection: $optionWindowDays, options: optionWindowOptions)
                .onChange(of: optionWindowDays) { _, _ in
                    selectedOptionIndex = nil
                }

            if visible.isEmpty || visible.allSatisfy({ !$0.present }) {
                Text("近 \(optionWindowDays) 个交易日未进入期权活跃统计榜。")
                    .font(.footnote)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .padding(.vertical, 8)
            } else {
                if let activeOpt {
                    HStack(spacing: 8) {
                        Text(activeOpt.date)
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkSecondary)
                        Text(activeOpt.present ? String(format: "%.1fx 量倍", activeOpt.volX) : "常规交易量")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.sky)
                        if let cs = activeOpt.callShare {
                            Text("Call \(Int((cs * 100).rounded()))%")
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.ink)
                        }
                    }
                }

                Chart {
                    ForEach(Array(visible.enumerated()), id: \.element.id) { idx, pt in
                        let barColor: Color = {
                            guard let cs = pt.callShare else { return IcePalette.hairline }
                            if cs >= 0.58 { return IcePalette.sky }
                            if cs <= 0.42 { return IcePalette.coral }
                            return IcePalette.aqua
                        }()
                        BarMark(
                            x: .value("日", idx),
                            y: .value("量倍", pt.present ? max(pt.volX, 0.2) : 0.08)
                        )
                        .foregroundStyle(
                            selectedOptionIndex == idx
                                ? IcePalette.ink
                                : (pt.present ? barColor : IcePalette.hairline.opacity(0.6))
                        )
                        .cornerRadius(3)
                    }
                }
                .chartXSelection(value: $selectedOptionIndex)
                .chartXAxis(.hidden)
                .chartYAxis {
                    AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { val in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                            .foregroundStyle(IcePalette.hairline)
                        AxisValueLabel {
                            if let d = val.as(Double.self) {
                                Text(String(format: "%.1fx", d))
                                    .font(.system(size: 10.5))
                                    .monospacedDigit()
                                    .foregroundStyle(IcePalette.inkTertiary)
                            }
                        }
                    }
                }
                .frame(height: 132)
                .sensoryFeedback(.selection, trigger: selectedOptionIndex)

                HStack {
                    Text(options.activity)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.ink)
                    if let hot = options.hotSummary {
                        Text("· 最热 \(hot)")
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    if let d = options.latestDate {
                        Text("截至 \(d)")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.white)
    }

    private func aiChainAndPeersSection(_ hub: StockHubResponseDTO) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader(
                "AI 产业链与同环节对比",
                trailingTitle: hub.primarySegment != nil ? "查看整层" : nil,
                trailingAction: hub.primarySegment.map { seg in
                    { store.openSegment(seg) }
                }
            )
            .padding(.horizontal, 16)

            if !hub.exposures.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(hub.exposures) { exp in
                            let tierText = exp.tier == "core" ? "核心" : exp.tier == "edge" ? "关联" : "跨界"
                            let color = exp.tier == "core" ? IcePalette.sky : exp.tier == "edge" ? IcePalette.aqua : IcePalette.wisteria
                            IcePillBadge("\(exp.layer) · \(exp.segment) (\(tierText))", color: color)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .scrollIndicators(.hidden)
            }

            if !hub.peers.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(hub.peers.enumerated()), id: \.element.id) { idx, peer in
                        Button {
                            store.openStock(peer.symbol)
                        } label: {
                            HStack(spacing: 11) {
                                StockLogoView(symbol: peer.symbol, size: 32)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(peer.symbol)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(IcePalette.ink)
                                    Text(peer.name)
                                        .font(.caption)
                                        .foregroundStyle(IcePalette.inkSecondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                if let chg = peer.changePct {
                                    Text(IceFormat.signedPercent(chg))
                                        .font(.subheadline.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(chg >= 0 ? IcePalette.sage : IcePalette.coral)
                                }
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(IcePalette.inkTertiary)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 11)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if idx < hub.peers.count - 1 {
                            IceHairline(insetLeading: 59)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 16)
        .background(Color.white)
    }

    private func relatedDigestsSection(_ digests: [DigestSummaryDTO]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            IceSectionHeader("关联深度冰析")
                .padding(.horizontal, 16)
                .padding(.bottom, 4)

            ForEach(Array(digests.prefix(3).enumerated()), id: \.element.id) { idx, d in
                Button {
                    store.openDigest(d.slug)
                } label: {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(d.categoryLabel) · \(d.date)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(IcePalette.sky)
                            Text(d.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(IcePalette.ink)
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if idx < min(digests.count, 3) - 1 {
                    IceHairline(insetLeading: 16)
                }
            }
        }
        .padding(.vertical, 16)
        .background(Color.white)
    }

    // MARK: - News & Institutional Views (直铺纯白列表)

    private func stockNewsSection(_ news: [StockNewsItemDTO]) -> some View {
        let mode = store.newsLanguageMode
        let hasEnglish = news.contains(where: \.isEnglishSource)

        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    Text("公司资讯与催化")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(IcePalette.ink)
                    Spacer()
                    if hasEnglish {
                        HStack(spacing: 2) {
                            ForEach(NewsLanguageMode.allCases) { m in
                                let selected = mode == m
                                Button {
                                    withAnimation(IceSpring.crisp) {
                                        store.newsLanguageMode = m
                                    }
                                    if m != .original {
                                        Task { await translateMissingNewsIfNeeded(news) }
                                    }
                                } label: {
                                    Text(m.label)
                                        .font(.system(size: 11, weight: selected ? .bold : .medium))
                                        .foregroundStyle(selected ? IcePalette.ink : IcePalette.inkSecondary)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 5)
                                        .background(
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .fill(selected ? Color.white : Color.clear)
                                                .shadow(color: selected ? Color.black.opacity(0.06) : .clear, radius: 2, y: 1)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(2)
                        .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .sensoryFeedback(.selection, trigger: store.newsLanguageMode)
                        .accessibilityIdentifier("news_language_switcher")
                    }
                }

                HStack(spacing: 6) {
                    if let newsProv = byokConfig.newsProvider {
                        IcePillBadge("BYOK · \(newsProv.provider.rawValue.uppercased())", color: IcePalette.aqua)
                    } else {
                        Text("默认展示官方一手公告（SEC / 通讯社）与盘前期权催化")
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    if byokPackNeedsDownload && !pendingBYOKTexts.isEmpty && store.newsLanguageMode != .original {
                        Button {
                            manualBYOKTranslateToken += 1
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "translate")
                                    .font(.system(size: 10, weight: .semibold))
                                Text("端侧一键译")
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.indigo)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(IcePalette.indigo.opacity(0.10), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    Button(byokConfig.newsProvider != nil ? "管理 Key" : "+ 扩展媒体源") {
                        showBYOKSheet = true
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                    .buttonStyle(.plain)
                }

                if byokNewsLoading || isTranslatingNews || isTranslatingBYOK {
                    HStack(spacing: 6) {
                        ProgressView().scaleEffect(0.75)
                        Text(
                            byokNewsLoading
                                ? "拉取 BYOK 媒体要闻…"
                                : (isTranslatingBYOK ? "设备端侧离线批量翻译 BYOK 新闻…" : "同步中文双语译文…")
                        )
                            .font(.caption)
                            .foregroundStyle(IcePalette.sky)
                    }
                } else if let byokNewsError {
                    Text("端侧媒体源提示：\(byokNewsError)")
                        .font(.caption)
                        .foregroundStyle(IcePalette.amber)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 10)

            if news.isEmpty {
                Text("该标的近期暂无新增官方公告或催化记录。")
                    .font(.footnote)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 24)
            } else {
                ForEach(Array(news.prefix(12).enumerated()), id: \.element.id) { idx, item in
                    stockNewsRow(item: item, mode: mode)
                    if idx < min(news.count, 12) - 1 {
                        IceHairline(insetLeading: 16)
                    }
                }
            }
        }
        .background(Color.white)
        .task(id: "\(canonicalSymbol)-\(news.count)-\(mode.rawValue)") {
            if mode != .original {
                await translateMissingNewsIfNeeded(news)
            }
        }
        .accessibilityIdentifier("stock_news_card")
    }

    private func stockNewsRow(item: StockNewsItemDTO, mode: NewsLanguageMode) -> some View {
        let tagColor: Color = {
            switch item.tag {
            case "盘前催化", "盘前要闻": return IcePalette.sky
            case "期权催化": return IcePalette.wisteria
            case "SEC 公告": return IcePalette.indigo
            case "宏观官方": return IcePalette.amber
            case "BYOK 媒体": return IcePalette.aqua
            default: return IcePalette.sky
            }
        }()

        let zhHeadline = item.headlineZh ?? onDemandTranslations[item.headline]
        let zhSummary = item.summaryZh ?? onDemandTranslations[item.summary]
        let isEng = item.isEnglishSource

        let primaryHeadline: String = (!isEng || mode == .original) ? item.headline : (zhHeadline ?? item.headline)
        let secondaryHeadline: String? = (isEng && mode == .bilingual && zhHeadline != nil && zhHeadline != item.headline) ? item.headline : nil
        let primarySummary: String = {
            guard !item.summary.isEmpty else { return "" }
            return (!isEng || mode == .original) ? item.summary : (zhSummary ?? item.summary)
        }()
        let secondarySummary: String? = {
            guard isEng, mode == .bilingual, !item.summary.isEmpty, let zh = zhSummary, zh != item.summary else { return nil }
            return item.summary
        }()

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                IcePillBadge(item.tag, color: tagColor)
                Text(item.source)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineLimit(1)
                Spacer()
                if isEng && zhHeadline == nil && mode != .original {
                    Button {
                        nativeTranslateText = item.summary.isEmpty ? item.headline : "\(item.headline)\n\n\(item.summary)"
                        showNativeTranslation = true
                    } label: {
                        Text("译")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(IcePalette.sky)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(IcePalette.glacier, in: Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                if !item.timeLabel.isEmpty {
                    Text(item.timeLabel)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.inkTertiary)
                }
            }

            Button {
                if let raw = item.url, let u = URL(string: raw) {
                    activeNewsURL = IdentifiableURL(u)
                }
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(primaryHeadline)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(IcePalette.ink)
                        .multilineTextAlignment(.leading)
                        .lineLimit(3)

                    if let secondaryHeadline {
                        Text(secondaryHeadline)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                    }

                    if !primarySummary.isEmpty {
                        Text(primarySummary)
                            .font(.footnote)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(3)
                    }

                    if let secondarySummary {
                        Text(secondarySummary)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkTertiary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .disabled(item.url == nil)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    private func recentViewsSection(_ views: [StockResearchViewDTO]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            IceSectionHeader("外资机构公开观点")
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 4)

            ForEach(Array(views.prefix(6).enumerated()), id: \.element.id) { idx, v in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(v.org)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                        if !v.ratingText.isEmpty || !v.rating.isEmpty {
                            IcePillBadge(v.ratingText.isEmpty ? v.rating : v.ratingText, color: IcePalette.indigo)
                        }
                        Spacer()
                        Text(v.date)
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                    Text(v.view)
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(3.5)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                if idx < min(views.count, 6) - 1 {
                    IceHairline(insetLeading: 16)
                }
            }
        }
        .background(Color.white)
    }

    private func translateMissingNewsIfNeeded(_ news: [StockNewsItemDTO]) async {
        var missing: [String] = []
        for item in news.prefix(8) where item.isEnglishSource && !item.isBYOK {
            if item.headlineZh == nil && onDemandTranslations[item.headline] == nil {
                missing.append(item.headline)
            }
            if !item.summary.isEmpty && item.summaryZh == nil && onDemandTranslations[item.summary] == nil {
                missing.append(item.summary)
            }
        }
        guard !missing.isEmpty, !isTranslatingNews else { return }
        isTranslatingNews = true
        defer { isTranslatingNews = false }
        if let mapped = try? await store.api.translateTexts(Array(missing.prefix(10))) {
            for (k, v) in mapped {
                onDemandTranslations[k] = v
            }
        }
    }

    // MARK: - Formatting Helpers

    private func shortExchange(_ raw: String?) -> String? {
        guard let raw, !raw.isEmpty else { return nil }
        return raw
            .replacingOccurrences(of: "NASDAQ NMS - GLOBAL MARKET", with: "NASDAQ")
            .replacingOccurrences(of: "NEW YORK STOCK EXCHANGE, INC.", with: "NYSE")
    }

    private func formatVolume(_ vol: Double) -> String {
        if vol >= 1e9 { return String(format: "%.2fB", vol / 1e9) }
        if vol >= 1e6 { return String(format: "%.1fM", vol / 1e6) }
        if vol >= 1e3 { return String(format: "%.0fK", vol / 1e3) }
        return String(format: "%.0f", vol)
    }

    private func formatCap(_ millions: Double?) -> String {
        guard let millions, millions > 0 else { return "—" }
        if millions >= 1_000_000 { return String(format: "$%.2fT", millions / 1_000_000) }
        if millions >= 1_000 { return String(format: "$%.1fB", millions / 1_000) }
        return String(format: "$%.0fM", millions)
    }
}

private struct NativeNewsTranslationModifier: ViewModifier {
    @Binding var isPresented: Bool
    let text: String

    func body(content: Content) -> some View {
        #if canImport(Translation)
        content.translationPresentation(isPresented: $isPresented, text: text)
        #else
        content
        #endif
    }
}

/// Apple 原生端侧离线批量翻译修饰器：零服务器中转，BYOK 英文新闻在设备本地静默译为简体中文
private struct OnDeviceBatchNewsTranslatorModifier: ViewModifier {
    let pendingTexts: [String]
    let enabled: Bool
    @Binding var isTranslating: Bool
    @Binding var packNeedsDownload: Bool
    let manualTriggerToken: Int
    let onTranslated: @MainActor @Sendable ([String: String]) -> Void

    #if canImport(Translation)
    @State private var configuration: TranslationSession.Configuration?
    @State private var shouldPrepareDownload = false

    private static let sourceLanguage = Locale.Language(identifier: "en")
    private static let targetLanguage = Locale.Language(identifier: "zh-Hans")
    #endif

    func body(content: Content) -> some View {
        #if canImport(Translation)
        let batchKey = enabled ? pendingTexts.joined(separator: "\u{1F}") : ""
        content
            .task(id: batchKey) {
                guard enabled, !pendingTexts.isEmpty else {
                    packNeedsDownload = false
                    return
                }
                let availability = LanguageAvailability()
                let status = await availability.status(
                    from: Self.sourceLanguage,
                    to: Self.targetLanguage
                )
                switch status {
                case .installed:
                    packNeedsDownload = false
                    shouldPrepareDownload = false
                    triggerSession()
                case .supported:
                    packNeedsDownload = true
                case .unsupported:
                    packNeedsDownload = false
                @unknown default:
                    packNeedsDownload = false
                }
            }
            .onChange(of: manualTriggerToken) { _, newValue in
                guard newValue > 0, enabled, !pendingTexts.isEmpty else { return }
                shouldPrepareDownload = true
                triggerSession()
            }
            .translationTask(configuration) { session in
                let (batch, needsPrepare) = await MainActor.run {
                    (Array(pendingTexts.prefix(16)), shouldPrepareDownload)
                }
                guard !batch.isEmpty else { return }
                await MainActor.run { isTranslating = true }
                do {
                    if needsPrepare {
                        try await session.prepareTranslation()
                        await MainActor.run { shouldPrepareDownload = false }
                    }
                    let requests = batch.enumerated().map { idx, text in
                        TranslationSession.Request(sourceText: text, clientIdentifier: String(idx))
                    }
                    let responses = try await session.translations(from: requests)
                    var mapped: [String: String] = [:]
                    mapped.reserveCapacity(responses.count)
                    for response in responses {
                        if let idStr = response.clientIdentifier,
                           let idx = Int(idStr),
                           idx >= 0, idx < batch.count,
                           !response.targetText.isEmpty {
                            mapped[batch[idx]] = response.targetText
                        }
                    }
                    if !mapped.isEmpty {
                        await MainActor.run {
                            packNeedsDownload = false
                            onTranslated(mapped)
                        }
                    }
                } catch {
                    // 模拟器或用户取消下载离线语包时静默降级，保留单条「译」入口
                }
                await MainActor.run { isTranslating = false }
            }
        #else
        content
        #endif
    }

    #if canImport(Translation)
    private func triggerSession() {
        if configuration == nil {
            configuration = TranslationSession.Configuration(
                source: Self.sourceLanguage,
                target: Self.targetLanguage
            )
        } else {
            configuration?.invalidate()
        }
    }
    #endif
}
