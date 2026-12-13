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

    // BYOK 状态（K 线与端侧公司媒体新闻各自独立降级）
    @State private var selectedRange: ChartTimeRange = .threeMonths
    @State private var byokProvider: BYOKProvider?
    @State private var byokBars: [OHLCBar] = []
    @State private var byokError: String?
    @State private var byokLoading = false
    @State private var byokNews: [StockNewsItemDTO] = []
    @State private var byokNewsLoading = false
    @State private var byokNewsError: String?
    @State private var showBYOKSheet = false
    @State private var activeNewsURL: IdentifiableURL?
    @State private var onDemandTranslations: [String: String] = [:]
    @State private var isTranslatingNews = false
    @State private var nativeTranslateText: String = ""
    @State private var showNativeTranslation = false

    private var canonicalSymbol: String {
        hub?.symbol ?? LocalSymbolResolver.resolve(symbol) ?? symbol.uppercased()
    }

    var body: some View {
        NavigationStack {
            ZStack {
                IceFrostBackground()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if loadState.isLoading && hub == nil {
                            ProgressView("正在加载 \(canonicalSymbol) 全息统计…")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 40)
                        } else if let err = loadState.errorMessage, hub == nil {
                            errorCard(err)
                        } else if let hub {
                            stockHeaderCard(hub)
                            chartOrSnapshotCard(hub)
                            stockNewsCard(mergedNews(for: hub))
                            targetPriceCard(hub.ratings, currentPrice: hub.quoteSnapshot?.price)
                            optionSeriesCard(hub.options)
                            if !hub.relatedDigests.isEmpty {
                                relatedDigestsCard(hub.relatedDigests)
                            }
                            if !hub.peers.isEmpty {
                                peersCard(hub.peers, segment: hub.primarySegment)
                            }
                            if !hub.ratings.recentViews.isEmpty {
                                recentViewsCard(hub.ratings.recentViews)
                            }
                            Text(hub.disclaimer)
                                .font(.caption2)
                                .foregroundStyle(IcePalette.inkSecondary.opacity(0.85))
                                .padding(.horizontal, 4)
                                .padding(.bottom, 12)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .scrollIndicators(.hidden)
                .refreshable {
                    await loadAll(forceRefresh: true)
                }
            }
            .navigationTitle(canonicalSymbol)
            .navigationBarTitleDisplayMode(.inline)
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
                    Button {
                        store.toggleWatchlist(canonicalSymbol)
                    } label: {
                        Image(systemName: store.isWatched(canonicalSymbol) ? "star.fill" : "star")
                            .foregroundStyle(store.isWatched(canonicalSymbol) ? IcePalette.amber : IcePalette.sky)
                    }
                    .accessibilityLabel(store.isWatched(canonicalSymbol) ? "移出自选" : "加入自选")
                }
            }
            .task(id: symbol) {
                await loadAll(forceRefresh: false)
            }
            .sheet(isPresented: $showBYOKSheet) {
                BYOKConfigSheet {
                    Task { await refreshBYOKIfConfigured() }
                }
                .presentationDetents([.medium])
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
        let cfg = await BYOKMarketClient.shared.currentConfig()
        byokProvider = cfg?.provider
        guard let cfg else {
            byokBars = []
            byokError = nil
            byokNews = []
            byokNewsError = nil
            return
        }

        // K 线与端侧媒体新闻并行拉取、各自独立降级（例如 Finnhub 免费档 K 线 403 不影响媒体新闻正常展示）
        byokLoading = true
        byokError = nil
        byokNewsLoading = cfg.provider.supportsCompanyNews
        byokNewsError = nil

        let sym = canonicalSymbol
        let range = selectedRange

        async let barsResult = loadBYOKBarsResult(symbol: sym, range: range)
        async let newsResult = loadBYOKNewsResult(symbol: sym, provider: cfg.provider)

        switch await barsResult {
        case .success(let bars):
            byokBars = bars
        case .failure(let error):
            byokBars = []
            if cfg.provider == .finnhub, case BYOKError.providerRejected(403) = error {
                byokError = "Finnhub 免费档暂不支持历史 K 线，端侧公司媒体新闻已自动启用；如需免费 K 线可切换 Massive。"
            } else {
                byokError = error.localizedDescription
            }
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
    }

    private func loadBYOKBarsResult(symbol: String, range: ChartTimeRange) async -> Result<[OHLCBar], Error> {
        do {
            return .success(try await BYOKMarketClient.shared.fetchBars(symbol: symbol, range: range))
        } catch {
            return .failure(error)
        }
    }

    private func loadBYOKNewsResult(symbol: String, provider: BYOKProvider) async -> Result<[StockNewsItemDTO], Error> {
        guard provider.supportsCompanyNews else { return .success([]) }
        do {
            return .success(try await BYOKMarketClient.shared.fetchCompanyNews(symbol: symbol))
        } catch {
            return .failure(error)
        }
    }

    private func errorCard(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("个股数据暂不可用", systemImage: "exclamationmark.triangle")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(IcePalette.coral)
            Text(message)
                .font(.caption)
                .foregroundStyle(IcePalette.inkSecondary)
            Button("重试") {
                Task { await loadAll(forceRefresh: true) }
            }
            .buttonStyle(.borderedProminent)
            .tint(IcePalette.sky)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - 1. Stock Header & AI Exposures

    private func stockHeaderCard(_ hub: StockHubResponseDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                StockLogoView(symbol: hub.symbol, size: 44)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(hub.symbol)
                            .font(.title3.weight(.heavy))
                            .foregroundStyle(IcePalette.ink)
                        Text(hub.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                    if let g = hub.globalCode {
                        Text("多地上市自动归一 · \(g) → \(hub.symbol)")
                            .font(.caption2)
                            .foregroundStyle(IcePalette.sky)
                    }
                }
                Spacer()
                if let url = AppConfig.appleStocksURL(for: hub.symbol) {
                    Link(destination: url) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up.right")
                                .font(.caption2.weight(.bold))
                            Text("Apple 股市")
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(IcePalette.sky)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(IcePalette.sky.opacity(0.12), in: Capsule(style: .continuous))
                    }
                }
            }

            if !hub.exposures.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(hub.exposures) { exp in
                            let tierText = exp.tier == "core" ? "核心" : exp.tier == "edge" ? "关联" : "跨界"
                            let color = exp.tier == "core" ? IcePalette.sky : exp.tier == "edge" ? IcePalette.aqua : IcePalette.wisteria
                            IcePillBadge("\(exp.layer) · \(exp.segment) (\(tierText))", color: color)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - 2. Price Snapshot OR BYOK Native Candlestick K-Line

    private func chartOrSnapshotCard(_ hub: StockHubResponseDTO) -> some View {
        let latestBar = byokBars.last
        let displayPrice = latestBar?.close ?? hub.quoteSnapshot?.price
        let displayChg: Double? = {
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

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(displayPrice.map { String(format: "$%.2f", $0) } ?? "—")
                            .font(.system(size: 30, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.ink)
                        if let chg = displayChg {
                            IcePillBadge(
                                IceFormat.signedPercent(chg, digits: 2),
                                color: chg >= 0 ? IcePalette.sage : IcePalette.coral
                            )
                        }
                    }
                    Text(byokProvider != nil ? "Swift Charts 原生绘制 · 端侧直连不经我方服务器" : "公开延迟参考快照 · 零行情月费模式")
                        .font(.caption2)
                        .foregroundStyle(IcePalette.inkSecondary)
                }

                Spacer()

                Button {
                    showBYOKSheet = true
                } label: {
                    IcePillBadge(
                        byokProvider.map { "BYOK · \($0.rawValue.uppercased())" } ?? "配置 BYOK K线",
                        color: byokProvider != nil ? IcePalette.aqua : IcePalette.sky
                    )
                }
                .buttonStyle(.plain)
            }

            if byokProvider != nil {
                if byokLoading {
                    ProgressView("端侧直连拉取 OHLCV…")
                        .frame(maxWidth: .infinity)
                        .frame(height: 170)
                } else if let byokError {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(byokError)
                            .font(.caption)
                            .foregroundStyle(IcePalette.coral)
                        Button("修改个人行情 Key") { showBYOKSheet = true }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.sky)
                    }
                    .padding(.vertical, 12)
                } else if !byokBars.isEmpty {
                    byokCandlestickChart(bars: byokBars, markers: markers)
                        .frame(height: 180)

                    if !markers.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(markers.suffix(4)) { m in
                                    IcePillBadge(
                                        "\(m.date.suffix(5)) \(m.label)",
                                        color: m.kind == .optionSurge ? IcePalette.sky : IcePalette.indigo
                                    )
                                }
                            }
                        }
                    }
                }

                HStack(spacing: 8) {
                    ForEach(ChartTimeRange.allCases) { r in
                        let sel = selectedRange == r
                        Button {
                            selectedRange = r
                            Task { await refreshBYOKIfConfigured() }
                        } label: {
                            Text(r.rawValue)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(sel ? Color.white : IcePalette.inkSecondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(sel ? IcePalette.sky : Color.white.opacity(0.7))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                }
            } else {
                HStack(spacing: 10) {
                    Image(systemName: "chart.xyaxis.line")
                        .font(.title3)
                        .foregroundStyle(IcePalette.sky)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("可选开启 BYOK 原生 K 线与媒体新闻")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.ink)
                        Text("填入个人免费 Massive / Finnhub / Twelve Data Key（仅存本机 Keychain），手机端直连拉取 K 线与扩展媒体要闻。")
                            .font(.caption2)
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(IcePalette.sky.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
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
                .lineStyle(StrokeStyle(lineWidth: 1.2))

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
                    .symbolSize(52)
                }
            }
        }
        .chartYScale(domain: minPrice...maxPrice)
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { val in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.6, dash: [3, 3]))
                    .foregroundStyle(IcePalette.hairline)
                AxisValueLabel {
                    if let d = val.as(Double.self) {
                        Text(String(format: "$%.0f", d))
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                }
            }
        }
    }

    // MARK: - 3. Public Target Price Distribution Bar

    private func targetPriceCard(_ ratings: StockRatingsDTO, currentPrice: Double?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("外资公开目标价分布")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                Text(ratings.count > 0 ? "\(ratings.count) 家公开机构更新" : "暂无公开目标价")
                    .font(.caption2)
                    .foregroundStyle(IcePalette.inkSecondary)
            }

            if let low = ratings.low, let high = ratings.high, let median = ratings.median {
                let medPos = TargetPriceGeometry.normalizedPosition(value: median, low: low, high: high)

                VStack(spacing: 8) {
                    Text("中位 \(IceFormat.currencyAmount(median, currency: ratings.currency))")
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.sky)

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule(style: .continuous)
                                .fill(IcePalette.hairline.opacity(0.8))
                                .frame(height: 8)
                            Capsule(style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [IcePalette.sky, IcePalette.aqua],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(12, geo.size.width * medPos), height: 8)
                            Circle()
                                .fill(Color.white)
                                .frame(width: 14, height: 14)
                                .overlay(Circle().strokeBorder(IcePalette.sky, lineWidth: 2.5))
                                .offset(x: max(0, geo.size.width * medPos - 7))
                        }
                    }
                    .frame(height: 14)

                    HStack {
                        Text("低 \(IceFormat.currencyAmount(low, currency: ratings.currency))")
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkSecondary)
                        Spacer()
                        if let cur = currentPrice, ratings.currency == "美元" {
                            Text("参考价 \(IceFormat.currencyAmount(cur, currency: "美元"))")
                                .font(.caption2.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.ink)
                            Spacer()
                        }
                        Text("高 \(IceFormat.currencyAmount(high, currency: ratings.currency))")
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                }

                if !ratings.targets.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ratings.targets.suffix(6)) { t in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(t.org)
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(IcePalette.ink)
                                    Text(IceFormat.currencyAmount(t.tp, currency: t.currency))
                                        .font(.caption.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.sky)
                                    Text(String(t.date.suffix(5)))
                                        .font(.system(size: 9))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.inkSecondary)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }
                    }
                }
            } else {
                Text("近期暂无同币种公开目标价区间记录。")
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - 4. 14 / 30-Day Option Activity Bar Chart

    private func optionSeriesCard(_ options: StockOptionsDTO) -> some View {
        let visible = Array(options.series30d.suffix(optionWindowDays))
        let summaryBadge: String = {
            var parts: [String] = []
            if let callPct = options.callSharePct { parts.append("Call \(callPct)%") }
            if let leap = options.leapTrendPct { parts.append("LEAP \(leap >= 0 ? "+" : "")\(leap)%") }
            return parts.isEmpty ? options.leanLabel : parts.joined(separator: " · ")
        }()

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("期权 \(optionWindowDays) 日异动强度")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                IcePillBadge(summaryBadge, color: IcePalette.optionLeanColor(options.leanLabel))
            }

            Picker("周期", selection: $optionWindowDays) {
                Text("14 日").tag(14)
                Text("30 日").tag(30)
            }
            .pickerStyle(.segmented)

            if visible.isEmpty || visible.allSatisfy({ !$0.present }) {
                Text("近 \(optionWindowDays) 个交易日未进入期权活跃统计榜。")
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkSecondary)
            } else {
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
                        .foregroundStyle(pt.present ? barColor : IcePalette.hairline.opacity(0.5))
                        .cornerRadius(4)
                    }
                }
                .chartXAxis(.hidden)
                .chartYAxis {
                    AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { val in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                            .foregroundStyle(IcePalette.hairline)
                        AxisValueLabel {
                            if let d = val.as(Double.self) {
                                Text(String(format: "%.1fx", d))
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(IcePalette.inkSecondary)
                            }
                        }
                    }
                }
                .frame(height: 110)

                HStack {
                    Text(options.activity)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(IcePalette.ink)
                    if let hot = options.hotSummary {
                        Text("· 最热 \(hot)")
                            .font(.caption2)
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                    Spacer()
                    if let d = options.latestDate {
                        Text("截至 \(d)")
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - 2.5 Important Stock News & Catalysts (双语 / 中文 / 原文切换 + 端云翻译)

    private func stockNewsCard(_ news: [StockNewsItemDTO]) -> some View {
        let mode = store.newsLanguageMode
        let hasEnglish = news.contains(where: \.isEnglishSource)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Circle().fill(IcePalette.sky).frame(width: 7, height: 7)
                    Text("重要新闻与催化")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                }

                Spacer()

                if hasEnglish {
                    HStack(spacing: 2) {
                        ForEach(NewsLanguageMode.allCases) { m in
                            let selected = mode == m
                            Button {
                                store.newsLanguageMode = m
                                if m != .original {
                                    Task { await translateMissingNewsIfNeeded(news) }
                                }
                            } label: {
                                Text(m.label)
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(selected ? Color.white : IcePalette.inkSecondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(selected ? IcePalette.sky : Color.clear)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(2.5)
                    .background(IcePalette.subSurface, in: Capsule(style: .continuous))
                    .overlay(Capsule(style: .continuous).strokeBorder(IcePalette.hairline, lineWidth: 0.75))
                    .accessibilityIdentifier("news_language_switcher")
                } else {
                    Text(news.isEmpty ? "官方一手源监听中" : "官方公开源 · \(news.count) 条")
                        .font(.caption2)
                        .foregroundStyle(IcePalette.inkSecondary)
                }
            }

            HStack(spacing: 6) {
                if let provider = byokProvider, provider.supportsCompanyNews {
                    IcePillBadge("已接 BYOK · \(provider.rawValue.uppercased())", color: IcePalette.aqua)
                } else {
                    Text("默认展示官方一手公告（SEC / 通讯社）与盘前期权催化")
                        .font(.system(size: 10.5))
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Button {
                    showBYOKSheet = true
                } label: {
                    Text(byokProvider?.supportsCompanyNews == true ? "切换 Key" : "+ 个人媒体源")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(IcePalette.sky)
                }
                .buttonStyle(.plain)
            }

            if byokNewsLoading {
                HStack(spacing: 6) {
                    ProgressView()
                        .scaleEffect(0.75)
                    Text("端侧直连拉取 BYOK 媒体要闻…")
                        .font(.caption2)
                        .foregroundStyle(IcePalette.aqua)
                }
            } else if let byokNewsError {
                Text("端侧媒体源提示：\(byokNewsError)")
                    .font(.caption2)
                    .foregroundStyle(IcePalette.amber)
            }

            if isTranslatingNews {
                HStack(spacing: 6) {
                    ProgressView()
                        .scaleEffect(0.75)
                    Text("正在同步中文双语译文…")
                        .font(.caption2)
                        .foregroundStyle(IcePalette.sky)
                }
            }

            if news.isEmpty {
                Text("该标的近期暂无新增官方公告或催化记录；可按需配置个人 Finnhub / Massive Key 端侧直连扩展财经媒体报道。")
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            }

            VStack(spacing: 0) {
                ForEach(Array(news.prefix(8).enumerated()), id: \.element.id) { idx, item in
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

                    let primaryHeadline: String = {
                        if !isEng || mode == .original { return item.headline }
                        return zhHeadline ?? item.headline
                    }()

                    let secondaryHeadline: String? = {
                        guard isEng, mode == .bilingual, let zh = zhHeadline, zh != item.headline else { return nil }
                        return item.headline
                    }()

                    let primarySummary: String = {
                        guard !item.summary.isEmpty else { return "" }
                        if !isEng || mode == .original { return item.summary }
                        return zhSummary ?? item.summary
                    }()

                    let secondarySummary: String? = {
                        guard isEng, mode == .bilingual, !item.summary.isEmpty,
                              let zh = zhSummary, zh != item.summary else { return nil }
                        return item.summary
                    }()

                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            IcePillBadge(item.tag, color: tagColor)
                            Text(item.source)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(1)
                            Spacer()
                            if isEng && zhHeadline == nil && mode != .original {
                                Button {
                                    nativeTranslateText = item.summary.isEmpty ? item.headline : "\(item.headline)\n\n\(item.summary)"
                                    showNativeTranslation = true
                                } label: {
                                    Text("译")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(IcePalette.sky)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(IcePalette.glacier, in: Capsule(style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                            if !item.timeLabel.isEmpty {
                                Text(item.timeLabel)
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(IcePalette.inkSecondary.opacity(0.85))
                            }
                            if item.url != nil {
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 9, weight: .bold))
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
                                        .font(.caption2)
                                        .foregroundStyle(IcePalette.inkSecondary.opacity(0.9))
                                        .multilineTextAlignment(.leading)
                                        .lineLimit(2)
                                }

                                if !primarySummary.isEmpty {
                                    Text(primarySummary)
                                        .font(.caption)
                                        .foregroundStyle(IcePalette.inkSecondary)
                                        .multilineTextAlignment(.leading)
                                        .lineLimit(3)
                                }

                                if let secondarySummary {
                                    Text(secondarySummary)
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(IcePalette.inkSecondary.opacity(0.75))
                                        .multilineTextAlignment(.leading)
                                        .lineLimit(2)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .disabled(item.url == nil)
                    }
                    .padding(.vertical, 9)

                    if idx < min(news.count, 8) - 1 {
                        Divider().overlay(IcePalette.hairline.opacity(0.65))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
        .task(id: "\(canonicalSymbol)-\(news.count)-\(mode.rawValue)") {
            if mode != .original {
                await translateMissingNewsIfNeeded(news)
            }
        }
        .accessibilityIdentifier("stock_news_card")
    }

    private func translateMissingNewsIfNeeded(_ news: [StockNewsItemDTO]) async {
        var missing: [String] = []
        // 仅对官方公开源缺失译文走后端翻译缓存；BYOK 端侧媒体新闻严格留在本机（点「译」调用 iOS 原生端侧翻译）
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

    // MARK: - 5. Related Digests & Same-Segment Peers

    private func relatedDigestsCard(_ digests: [DigestSummaryDTO]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("关联深度冰析")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(IcePalette.ink)
            ForEach(digests.prefix(3)) { d in
                Button {
                    if let onOpenDigestSlug {
                        onOpenDigestSlug(d.slug)
                    } else {
                        dismiss()
                        store.selectedTab = .digest
                    }
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(d.categoryLabel) · \(d.date)")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(IcePalette.sky)
                            Text(d.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(IcePalette.ink)
                                .lineLimit(2)
                        }
                        Spacer()
                        Image(systemName: "arrow.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(IcePalette.sky)
                    }
                    .padding(10)
                    .background(IcePalette.sky.opacity(0.09), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    private func peersCard(_ peers: [StockPeerDTO], segment: String?) -> some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("同环节对比\(segment.map { " · \($0)" } ?? "")")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                if let segment {
                    Button("查看整层 →") {
                        dismiss()
                        store.activeExploreTab = 0
                        store.activeExploreSegment = segment
                        store.selectedTab = .explore
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                }
            }

            LazyVGrid(columns: cols, spacing: 8) {
                ForEach(peers) { peer in
                    Button {
                        store.openStock(peer.symbol)
                    } label: {
                        HStack(spacing: 8) {
                            StockLogoView(symbol: peer.symbol, size: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(peer.symbol)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                Text(peer.name)
                                    .font(.caption2)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 2)
                            if let chg = peer.changePct {
                                Text(IceFormat.signedPercent(chg))
                                    .font(.caption.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(chg >= 0 ? IcePalette.sage : IcePalette.coral)
                            }
                        }
                        .padding(10)
                        .iceSubTile(cornerRadius: 12)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    private func recentViewsCard(_ views: [StockResearchViewDTO]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("机构公开观点摘要")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(IcePalette.ink)
            ForEach(Array(views.prefix(5).enumerated()), id: \.element.id) { idx, v in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(v.org)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                        if !v.ratingText.isEmpty || !v.rating.isEmpty {
                            IcePillBadge(v.ratingText.isEmpty ? v.rating : v.ratingText, color: IcePalette.indigo)
                        }
                        Spacer()
                        Text(v.date)
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                    Text(v.view)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkSecondary)
                }
                .padding(.vertical, 4)
                if idx < min(views.count, 5) - 1 {
                    Divider().opacity(0.45)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }
}

// MARK: - BYOK Keychain Configuration Sheet

struct BYOKConfigSheet: View {
    var onSaved: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var provider: BYOKProvider = .massive
    @State private var apiKeyInput: String = ""
    @State private var hasExistingKey = false

    var body: some View {
        NavigationStack {
            Form {
                Section("个人行情与新闻源（BYOK · 端侧直连）") {
                    Picker("数据商", selection: $provider) {
                        ForEach(BYOKProvider.allCases) { p in
                            Text(p.displayName).tag(p)
                        }
                    }
                    SecureField(provider.placeholderHint, text: $apiKeyInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Text(provider.capabilityHint)
                        .font(.caption)
                        .foregroundStyle(IcePalette.sky)
                }

                Section {
                    Text("您的个人免费 API Key 仅加密保存在本机 iOS Keychain，由本机直接向所选数据商请求 OHLCV K 线与公司媒体新闻，绝不会上传或经由冰块简报服务器转发。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if hasExistingKey {
                    Section {
                        Button("清除已保存的个人 Key", role: .destructive) {
                            Task {
                                await BYOKMarketClient.shared.clearConfig()
                                apiKeyInput = ""
                                hasExistingKey = false
                                onSaved?()
                                dismiss()
                            }
                        }
                    }
                }
            }
            .navigationTitle("BYOK 行情配置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        Task {
                            await BYOKMarketClient.shared.saveConfig(provider: provider, apiKey: apiKeyInput)
                            onSaved?()
                            dismiss()
                        }
                    }
                }
            }
            .task {
                if let cfg = await BYOKMarketClient.shared.currentConfig() {
                    provider = cfg.provider
                    apiKeyInput = cfg.apiKey
                    hasExistingKey = true
                }
            }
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
