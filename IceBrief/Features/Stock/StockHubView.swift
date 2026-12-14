import Charts
import SwiftUI
#if canImport(Translation)
import Translation
#endif

struct StockHubView: View {
    let symbol: String
    @Bindable var store: AppStore
    var isPresentedAsSheet: Bool = true
    var onOpenDigestSlug: ((String) -> Void)?

    @Environment(\.dismiss) private var dismiss
    @State private var hub: StockHubResponseDTO?
    @State private var loadState: LoadState = .idle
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
    @State private var nativeTranslateText: String = ""
    @State private var showNativeTranslation = false

    private var canonicalSymbol: String {
        hub?.symbol ?? LocalSymbolResolver.resolve(symbol) ?? symbol.uppercased()
    }

    private let optionWindowOptions: [IceLiquidSegmentedBar<Int>.Option] = [
        .init(id: 14, title: "近 14 日"),
        .init(id: 30, title: "近 30 日"),
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                IceFrostBackground()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        if loadState.isLoading && hub == nil {
                            ProgressView("正在加载 \(canonicalSymbol) 全息统计…")
                                .font(.footnote)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 48)
                        } else if let err = loadState.errorMessage, hub == nil {
                            errorCard(err)
                        } else if let hub {
                            let effectivePrice = byokEnrichment.quote?.price ?? byokBars.last?.close ?? hub.quoteSnapshot?.price
                            stockHeroAndChartStage(hub)
                            if let fundamentals = hub.fundamentals, let profile = fundamentals.profile {
                                StockCompanyProfileCard(
                                    profile: profile,
                                    sourceLabel: fundamentals.source,
                                    byokProfile: byokEnrichment.profile
                                ) { url in
                                    activeNewsURL = IdentifiableURL(url)
                                }
                            }
                            if let fundamentals = hub.fundamentals,
                               let fin = fundamentals.financials,
                               !fin.periods.isEmpty {
                                StockSecFinancialsCard(
                                    financials: fin,
                                    filings: fundamentals.recentFilings ?? []
                                ) { url in
                                    activeNewsURL = IdentifiableURL(url)
                                }
                            }
                            if byokEnrichment.hasFundamentals {
                                StockBYOKFundamentalsCard(
                                    enrichment: byokEnrichment,
                                    currentPrice: effectivePrice
                                )
                            }
                            stockNewsSection(mergedNews(for: hub))
                            targetPriceSection(hub.ratings, currentPrice: effectivePrice)
                            optionSeriesSection(hub.options)
                            if !hub.relatedDigests.isEmpty {
                                relatedDigestsSection(hub.relatedDigests)
                            }
                            if !hub.peers.isEmpty {
                                peersSection(hub.peers, segment: hub.primarySegment)
                            }
                            if !hub.ratings.recentViews.isEmpty {
                                recentViewsSection(hub.ratings.recentViews)
                            }
                            Text(hub.disclaimer)
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkTertiary)
                                .lineSpacing(3)
                                .padding(.horizontal, 2)
                                .padding(.bottom, 16)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                }
                .scrollIndicators(.hidden)
                .scrollEdgeEffectStyle(.soft, for: .all)
                .refreshable {
                    await loadAll(forceRefresh: true)
                }
            }
            .navigationTitle(canonicalSymbol)
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                if isPresentedAsSheet {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("关闭") { dismiss() }
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if let url = AppConfig.appleStocksURL(for: canonicalSymbol) {
                        Link(destination: url) {
                            Label("Apple 股市", systemImage: "arrow.up.right.square")
                                .labelStyle(.iconOnly)
                        }
                        .accessibilityLabel("在 Apple 股市中查看")
                    }
                    let watched = store.isWatched(canonicalSymbol)
                    Button {
                        store.toggleWatchlist(canonicalSymbol)
                    } label: {
                        Image(systemName: watched ? "star.fill" : "star")
                            .foregroundStyle(watched ? IcePalette.amber : IcePalette.sky)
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
                .presentationCornerRadius(28)
            }
            .sheet(item: $activeNewsURL) { item in
                SafariSheetView(url: item.url)
                    .ignoresSafeArea()
            }
            .modifier(NativeNewsTranslationModifier(isPresented: $showNativeTranslation, text: nativeTranslateText))
            .accessibilityIdentifier("stock_hub_view")
        }
    }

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
        BYOKStockNewsMerger.merge(official: hub.news ?? [], byok: byokNews, limit: 10)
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

    private func errorCard(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("个股数据暂不可用", systemImage: "exclamationmark.triangle")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(IcePalette.coral)
            Text(message)
                .font(.footnote)
                .foregroundStyle(IcePalette.inkSecondary)
            Button("重试") {
                Task { await loadAll(forceRefresh: true) }
            }
            .buttonStyle(.glassProminent)
            .tint(IcePalette.sky)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - 1. Unified Stock Identity + Price + Interactive BYOK Candlestick Stage

    private func stockHeroAndChartStage(_ hub: StockHubResponseDTO) -> some View {
        let activeBar: OHLCBar? = {
            guard let idx = selectedBarIndex, idx >= 0, idx < byokBars.count else { return nil }
            return byokBars[idx]
        }()
        let latestBar = byokBars.last
        let liveQuote = byokEnrichment.quote
        let displayPrice = activeBar?.close ?? liveQuote?.price ?? latestBar?.close ?? hub.quoteSnapshot?.price
        let displayChg: Double? = {
            if let activeBar, activeBar.open > 0 {
                return ((activeBar.close - activeBar.open) / activeBar.open) * 100.0
            }
            if let liveChg = liveQuote?.changePct {
                return liveChg
            }
            if byokBars.count >= 2, let last = byokBars.last, let prev = byokBars.dropLast().last, prev.close > 0 {
                return ((last.close - prev.close) / prev.close) * 100.0
            }
            return hub.quoteSnapshot?.changePct
        }()
        let markers = BYOKChartOverlay.annotate(
            bars: byokBars,
            options: hub.options.series30d,
            targets: hub.ratings.targets
        )

        return VStack(alignment: .leading, spacing: 16) {
            // 身份头
            HStack(alignment: .center, spacing: 12) {
                StockLogoView(symbol: hub.symbol, size: 46)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(hub.symbol)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                        Text(hub.name)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineLimit(1)
                    }
                    if let g = hub.globalCode {
                        Text("多地上市归一 · \(g) → \(hub.symbol)")
                            .font(.caption)
                            .foregroundStyle(IcePalette.sky)
                    }
                }

                Spacer(minLength: 4)

                if let url = AppConfig.appleStocksURL(for: hub.symbol) {
                    Link(destination: url) {
                        HStack(spacing: 4) {
                            Text("股市")
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.sky)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .glassEffect(.regular.interactive(), in: .capsule)
                    }
                }
            }

            if !hub.exposures.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(hub.exposures) { exp in
                            let tierText = exp.tier == "core" ? "核心" : exp.tier == "edge" ? "关联" : "跨界"
                            let color = exp.tier == "core" ? IcePalette.sky : exp.tier == "edge" ? IcePalette.aqua : IcePalette.wisteria
                            IcePillBadge("\(exp.layer) · \(exp.segment) (\(tierText))", color: color)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }

            IceHairline()

            // 主价格读数 + BYOK 配置入口
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 9) {
                        Text(displayPrice.map { String(format: "$%.2f", $0) } ?? "—")
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .tracking(-0.8)
                            .foregroundStyle(IcePalette.ink)
                            .contentTransition(.numericText(value: displayPrice ?? 0))
                        if let chg = displayChg {
                            IcePillBadge(
                                IceFormat.signedPercent(chg, digits: 2),
                                color: chg >= 0 ? IcePalette.sage : IcePalette.coral
                            )
                        }
                    }

                    if let activeBar {
                        Text("\(activeBar.date) · 开 $\(String(format: "%.2f", activeBar.open)) 高 $\(String(format: "%.2f", activeBar.high)) 低 $\(String(format: "%.2f", activeBar.low))")
                            .font(.caption.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.sky)
                    } else if let q = liveQuote {
                        let rangeTxt: String = {
                            if let hi = q.high, let lo = q.low, hi > 0, lo > 0 {
                                return " · 日内 $\(String(format: "%.2f", lo))–$\(String(format: "%.2f", hi))"
                            }
                            return ""
                        }()
                        Text("\(q.source)\(rangeTxt)")
                            .font(.caption.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.sage)
                    } else {
                        Text(byokConfig.hasAnyKey ? "BYOK 端侧直连 · 拖动 K 线查价" : "公开延迟参考快照 · 零行情月费")
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }

                Spacer(minLength: 4)

                Button {
                    showBYOKSheet = true
                } label: {
                    let badgeText: String = {
                        if byokConfig.hasFinnhub && (byokConfig.hasTwelveData || byokConfig.hasMassive) {
                            return "BYOK 双核"
                        }
                        if let p = byokConfig.configuredProviders.first {
                            return "BYOK · \(p.displayName.prefix(8))"
                        }
                        return "配置 BYOK"
                    }()
                    IcePillBadge(
                        badgeText,
                        color: byokConfig.hasAnyKey ? IcePalette.aqua : IcePalette.sky
                    )
                }
                .buttonStyle(.plain)
            }

            if byokConfig.hasTwelveData || byokConfig.hasMassive {
                if byokLoading {
                    ProgressView("端侧直连拉取 OHLCV…")
                        .font(.footnote)
                        .frame(maxWidth: .infinity)
                        .frame(height: 185)
                } else if let byokError {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(byokError)
                            .font(.footnote)
                            .foregroundStyle(IcePalette.coral)
                        Button("修改个人行情 Key") { showBYOKSheet = true }
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(IcePalette.sky)
                    }
                    .padding(.vertical, 10)
                } else if !byokBars.isEmpty {
                    byokCandlestickChart(bars: byokBars, markers: markers)
                        .frame(height: 196)

                    if !markers.isEmpty {
                        ScrollView(.horizontal) {
                            HStack(spacing: 6) {
                                ForEach(markers.suffix(4)) { m in
                                    IcePillBadge(
                                        "\(m.date.suffix(5)) \(m.label)",
                                        color: m.kind == .optionSurge ? IcePalette.sky : IcePalette.indigo
                                    )
                                }
                            }
                        }
                        .scrollIndicators(.hidden)
                    }
                }

                IceLiquidFilterStrip(
                    items: ChartTimeRange.allCases,
                    selection: $selectedRange,
                    accent: IcePalette.sky
                ) { $0.rawValue }
                .onChange(of: selectedRange) { _, _ in
                    Task { await refreshBYOKIfConfigured() }
                }
            } else if byokConfig.hasFinnhub {
                Button {
                    showBYOKSheet = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "chart.xyaxis.line")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(IcePalette.sky)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Finnhub 实时价 · 估值 · 新闻已启用")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(IcePalette.ink)
                            Text("补充免费 Twelve Data Key 即可同时解锁日 K 线（交易日缓存防限流）")
                                .font(.caption2)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(2)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(IcePalette.sky)
                    }
                    .padding(11)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .iceSubTile(cornerRadius: 13)
                }
                .iceCrystallinePress()
            } else {
                Button {
                    showBYOKSheet = true
                } label: {
                    HStack(spacing: 11) {
                        Image(systemName: "chart.xyaxis.line")
                            .font(.title3)
                            .foregroundStyle(IcePalette.sky)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("可选开启 Multi-BYOK 实时行情、日 K 与估值")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(IcePalette.ink)
                            Text("支持同时配置免费 Finnhub + Twelve Data Key（仅存本机 Keychain）")
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(2)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(IcePalette.sky)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .iceSubTile(cornerRadius: 14)
                }
                .iceCrystallinePress()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceHeroCard(cornerRadius: 24, padding: 18)
    }

    private func byokCandlestickChart(bars: [OHLCBar], markers: [ChartEventMarker]) -> some View {
        let minPrice = (bars.map(\.low).min() ?? 0) * 0.98
        let maxPrice = (bars.map(\.high).max() ?? 100) * 1.03
        let indexByDate = Dictionary(uniqueKeysWithValues: bars.enumerated().map { ($0.element.date, $0.offset) })

        return Chart {
            ForEach(Array(bars.enumerated()), id: \.element.id) { idx, bar in
                let color = bar.isGain ? IcePalette.sage : IcePalette.coral
                RuleMark(
                    x: .value("日", idx),
                    yStart: .value("最低", bar.low),
                    yEnd: .value("最高", bar.high)
                )
                .foregroundStyle(color)
                .lineStyle(StrokeStyle(lineWidth: 1.25))

                RectangleMark(
                    x: .value("日", idx),
                    yStart: .value("开盘", min(bar.open, bar.close)),
                    yEnd: .value("收盘", max(bar.open, bar.close)),
                    width: .ratio(0.62)
                )
                .foregroundStyle(color)
                .cornerRadius(1.5)
            }

            ForEach(markers) { m in
                if let idx = indexByDate[m.date] {
                    PointMark(
                        x: .value("日", idx),
                        y: .value("事件价", m.price)
                    )
                    .foregroundStyle(m.kind == .optionSurge ? IcePalette.sky : IcePalette.indigo)
                    .symbolSize(54)
                }
            }

            if let sel = selectedBarIndex, sel >= 0, sel < bars.count {
                RuleMark(x: .value("选中", sel))
                    .foregroundStyle(IcePalette.sky.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
            }
        }
        .chartXSelection(value: $selectedBarIndex)
        .chartYScale(domain: minPrice...maxPrice)
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { val in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.6, dash: [3, 3]))
                    .foregroundStyle(IcePalette.hairline)
                AxisValueLabel {
                    if let d = val.as(Double.self) {
                        Text(String(format: "$%.0f", d))
                            .font(.system(size: 11))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selectedBarIndex)
    }

    // MARK: - 2. Important Stock News & Catalysts (双语 / 中文 / 原文 + 端云翻译)

    private func stockNewsSection(_ news: [StockNewsItemDTO]) -> some View {
        let mode = store.newsLanguageMode
        let hasEnglish = news.contains(where: \.isEnglishSource)

        return VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center, spacing: 8) {
                Text("重要新闻与催化")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                if hasEnglish {
                    GlassEffectContainer(spacing: 2) {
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
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(selected ? Color.white : IcePalette.inkSecondary)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 5)
                                        .background(
                                            Capsule(style: .continuous)
                                                .fill(selected ? IcePalette.sky : Color.clear)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(3)
                        .glassEffect(.regular.interactive(), in: .capsule)
                    }
                    .sensoryFeedback(.selection, trigger: store.newsLanguageMode)
                    .accessibilityIdentifier("news_language_switcher")
                } else {
                    Text(news.isEmpty ? "官方源监听中" : "官方源 · \(news.count)")
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    if let newsProv = byokConfig.newsProvider?.provider {
                        IcePillBadge("BYOK · \(newsProv.displayName.uppercased())", color: IcePalette.aqua)
                    } else {
                        Text("官方一手公告（SEC / 通讯社）与盘前期权催化")
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Button {
                        showBYOKSheet = true
                    } label: {
                        Text(byokConfig.newsProvider != nil ? "管理 Key" : "+ Finnhub 媒体源")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.sky)
                    }
                    .buttonStyle(.plain)
                }

                if byokNewsLoading {
                    HStack(spacing: 6) {
                        ProgressView().scaleEffect(0.75)
                        Text("端侧直连拉取 BYOK 媒体要闻…")
                            .font(.caption)
                            .foregroundStyle(IcePalette.aqua)
                    }
                } else if let byokNewsError {
                    Text("端侧媒体源提示：\(byokNewsError)")
                        .font(.caption)
                        .foregroundStyle(IcePalette.amber)
                }

                if isTranslatingNews {
                    HStack(spacing: 6) {
                        ProgressView().scaleEffect(0.75)
                        Text("正在同步中文双语译文…")
                            .font(.caption)
                            .foregroundStyle(IcePalette.sky)
                    }
                }

                if news.isEmpty {
                    Text("该标的近期暂无新增官方公告或催化记录；可配置个人 Finnhub / Massive Key 端侧直连扩展媒体要闻。")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(3)
                        .padding(.vertical, 6)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(news.prefix(8).enumerated()), id: \.element.id) { idx, item in
                            stockNewsRow(item: item, mode: mode)
                            if idx < min(news.count, 8) - 1 {
                                IceHairline()
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 20, padding: 16)
        }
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
                if item.url != nil {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(IcePalette.sky)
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
        .padding(.vertical, 11)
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

    // MARK: - 3. Public Target Price Vernier Gauge

    private func targetPriceSection(_ ratings: StockRatingsDTO, currentPrice: Double?) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader(
                "外资公开目标价分布",
                trailingTitle: ratings.count > 0 ? "\(ratings.count) 家公开机构" : nil
            )

            VStack(alignment: .leading, spacing: 14) {
                if let low = ratings.low, let high = ratings.high, let median = ratings.median {
                    let medPos = TargetPriceGeometry.normalizedPosition(value: median, low: low, high: high)
                    let curPos: Double? = {
                        guard let cur = currentPrice, ratings.currency == "美元" else { return nil }
                        return TargetPriceGeometry.normalizedPosition(value: cur, low: low, high: high)
                    }()

                    VStack(spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("中位目标价")
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkSecondary)
                            Text(IceFormat.currencyAmount(median, currency: ratings.currency))
                                .font(.title3.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.sky)
                            Spacer()
                            if let cur = currentPrice, ratings.currency == "美元" {
                                Text("参考价 \(IceFormat.currencyAmount(cur, currency: "美元"))")
                                    .font(.caption.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(IcePalette.ink)
                            }
                        }

                        IceRangeGaugeView(medianPosition: medPos, currentPosition: curPos)

                        HStack {
                            Text("低 \(IceFormat.currencyAmount(low, currency: ratings.currency))")
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkSecondary)
                            Spacer()
                            Text("高 \(IceFormat.currencyAmount(high, currency: ratings.currency))")
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                    }

                    if !ratings.targets.isEmpty {
                        IceHairline()
                        ScrollView(.horizontal) {
                            HStack(spacing: 8) {
                                ForEach(ratings.targets.suffix(6)) { t in
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(t.org)
                                            .font(.caption.weight(.bold))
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
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 8)
                                    .iceSubTile(cornerRadius: 12)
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
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 20, padding: 16)
        }
    }

    // MARK: - 4. Interactive 14 / 30-Day Option Activity Bar Chart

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

        return VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text("期权异动强度")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                IcePillBadge(summaryBadge, color: IcePalette.optionLeanColor(options.leanLabel))
            }

            VStack(alignment: .leading, spacing: 12) {
                IceLiquidSegmentedBar(
                    selection: $optionWindowDays,
                    options: optionWindowOptions
                )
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
                                    : (pt.present ? barColor : IcePalette.hairline.opacity(0.5))
                            )
                            .cornerRadius(4)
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
                                        .font(.system(size: 11))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.inkTertiary)
                                }
                            }
                        }
                    }
                    .frame(height: 124)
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
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 20, padding: 16)
        }
    }

    // MARK: - 5. Related Digests, Peers & Institutional Views

    private func relatedDigestsSection(_ digests: [DigestSummaryDTO]) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("关联深度冰析")

            VStack(spacing: 0) {
                ForEach(Array(digests.prefix(3).enumerated()), id: \.element.id) { idx, d in
                    Button {
                        if let onOpenDigestSlug {
                            onOpenDigestSlug(d.slug)
                        } else {
                            dismiss()
                            store.selectedTab = .digest
                        }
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
                            Image(systemName: "arrow.right")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(IcePalette.sky)
                        }
                        .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)

                    if idx < min(digests.count, 3) - 1 {
                        IceHairline()
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(IcePalette.hairline.opacity(0.9), lineWidth: 0.75)
            )
        }
    }

    private func peersSection(_ peers: [StockPeerDTO], segment: String?) -> some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 10), count: 2)
        return VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader(
                "同环节对比\(segment.map { " · \($0)" } ?? "")",
                trailingTitle: segment != nil ? "查看整层" : nil,
                trailingAction: segment.map { seg in
                    {
                        dismiss()
                        store.activeExploreTab = 0
                        store.activeExploreSegment = seg
                        store.selectedTab = .explore
                    }
                }
            )

            LazyVGrid(columns: cols, spacing: 10) {
                ForEach(peers) { peer in
                    Button {
                        store.openStock(peer.symbol)
                    } label: {
                        HStack(spacing: 9) {
                            StockLogoView(symbol: peer.symbol, size: 30)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(peer.symbol)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                Text(peer.name)
                                    .font(.caption)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 2)
                            if let chg = peer.changePct {
                                Text(IceFormat.signedPercent(chg))
                                    .font(.footnote.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(chg >= 0 ? IcePalette.sage : IcePalette.coral)
                            }
                        }
                        .padding(12)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(IcePalette.hairline.opacity(0.9), lineWidth: 0.75)
                        )
                    }
                    .iceCrystallinePress()
                }
            }
        }
    }

    private func recentViewsSection(_ views: [StockResearchViewDTO]) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("机构公开观点摘要")

            VStack(spacing: 0) {
                ForEach(Array(views.prefix(5).enumerated()), id: \.element.id) { idx, v in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Text(v.org)
                                .font(.footnote.weight(.bold))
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
                            .lineSpacing(3)
                    }
                    .padding(.vertical, 12)

                    if idx < min(views.count, 5) - 1 {
                        IceHairline()
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(IcePalette.hairline.opacity(0.9), lineWidth: 0.75)
            )
        }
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
