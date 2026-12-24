import StoreKit
import SwiftUI

private enum WatchlistSegment: Int, CaseIterable, Identifiable {
    case stocks = 0
    case segments = 1
    case bookmarks = 2

    var id: Int { rawValue }
    var title: String {
        switch self {
        case .stocks: return "自选股"
        case .segments: return "关注行业"
        case .bookmarks: return "收藏冰析"
        }
    }
}

/// Counts correspond only to the changes shown in this watchlist, not a portfolio return.
struct WatchlistBreadth: Equatable {
    private(set) var up = 0
    private(set) var flat = 0
    private(set) var down = 0
    var total: Int { up + flat + down }

    init(changes: [Double?]) {
        for case let change? in changes where change.isFinite {
            if change > 0 { up += 1 }
            else if change < 0 { down += 1 }
            else { flat += 1 }
        }
    }
}

private struct BreadthStrip: View {
    let counts: WatchlistBreadth

    private var stripHue: IceHue {
        if counts.up > counts.down { return .jade }
        if counts.down > counts.up { return .crimson }
        return .sky
    }

    var body: some View {
        if counts.total > 1 {
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Label {
                        Text("watch.up \(counts.up)")
                    } icon: { Image(systemName: "arrow.up.right") }
                    .foregroundStyle(IcePalette.sage)
                    Text("watch.flat \(counts.flat)")
                        .foregroundStyle(IcePalette.inkSecondary)
                    Spacer(minLength: 0)
                    Label {
                        Text("watch.down \(counts.down)")
                    } icon: { Image(systemName: "arrow.down.right") }
                    .foregroundStyle(IcePalette.coral)
                }
                .font(.footnote.weight(.bold).monospacedDigit())
                .accessibilityElement(children: .combine)

                GeometryReader { proxy in
                    let unit = proxy.size.width / CGFloat(counts.total)
                    HStack(spacing: 3) {
                        if counts.up > 0 {
                            Capsule()
                                .fill(IceHue.jade.toneGradient)
                                .frame(width: max(8, unit * CGFloat(counts.up)))
                        }
                        if counts.flat > 0 {
                            Capsule()
                                .fill(IceHue.slate.soft)
                                .frame(width: max(8, unit * CGFloat(counts.flat)))
                        }
                        if counts.down > 0 {
                            Capsule()
                                .fill(IceHue.crimson.toneGradient)
                                .frame(width: max(8, unit * CGFloat(counts.down)))
                        }
                    }
                }
                .frame(height: 8.5)
                .accessibilityHidden(true)
            }
            .iceBentoTile(hue: stripHue, cornerRadius: 16, padding: 13)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }
}

struct WatchlistAndSettingsView: View {
    @Bindable var store: AppStore

    @State private var activeSegment: WatchlistSegment = .stocks
    @FocusState private var addingSymbol: Bool
    @State private var editingStocks = false
    private var inputIsBlank: Bool { newTickerInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    @State private var newTickerInput = ""
    @State private var statusBanner: String?
    @State private var addTickerPulse = 0

    private let segmentOptions: [IceLiquidSegmentedBar<WatchlistSegment>.Option] =
        WatchlistSegment.allCases.map { .init(id: $0, title: $0.title) }

    var body: some View {
        NavigationStack(path: $store.watchlistPath) {
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    IceLiquidSegmentedBar(selection: $activeSegment, options: segmentOptions)
                        .padding(.horizontal, 16)
                        .padding(.top, 6)
                        .padding(.bottom, 10)
                    IceHairline()
                }
                .background(IcePalette.canvas)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if let statusBanner {
                            HStack(spacing: 10) {
                                Image(systemName: "info.circle.fill")
                                    .symbolRenderingMode(.hierarchical)
                                    .foregroundStyle(IcePalette.sky)
                                Text(statusBanner)
                                    .font(.footnote)
                                    .foregroundStyle(IcePalette.ink)
                                Spacer()
                                Button("知道了") {
                                    withAnimation(IceSpring.crisp) {
                                        self.statusBanner = nil
                                    }
                                }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(IcePalette.sky)
                            }
                            .icePaperCard(cornerRadius: 16, padding: 12)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                        }

                        VStack(alignment: .leading, spacing: 0) {
                            switch activeSegment {
                            case .stocks:
                                watchlistStocksContent
                            case .segments:
                                followedSegmentsContent
                            case .bookmarks:
                                bookmarksContent
                            }
                        }
                        .padding(.bottom, 22)
                    }
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            .background(IcePalette.canvas.ignoresSafeArea())
            .navigationTitle("自选")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                if activeSegment == .stocks && !store.watchlist.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(editingStocks ? LocalizedStringKey("完成") : LocalizedStringKey("编辑")) {
                            addingSymbol = false
                            editingStocks.toggle()
                        }
                        .accessibilityIdentifier("watchlist_edit")
                    }
                }
            }
            .onChange(of: activeSegment) { editingStocks = false }
            .onChange(of: store.watchlist.isEmpty) { _, empty in if empty { editingStocks = false } }
            .navigationDestination(for: StockRoute.self) { route in
                StockHubView(symbol: route.symbol, store: store)
            }
            .navigationDestination(for: CrossAssetRoute.self) { route in
                CrossAssetDetailView(route: route, store: store)
            }
            .refreshable {
                await store.loadToday(forceRefresh: true)
                await store.refreshWatchlistLiveQuotes()
            }
            .task {
                if store.today == nil { await store.loadToday() }
                await store.refreshWatchlistLiveQuotes()
            }
        }
    }

    // MARK: - 1. Watchlist Stocks

    @ViewBuilder
    private var watchlistStocksContent: some View {
        // 快速添加栏（纯白直铺 + 轻雾输入槽）
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle.fill")
                    .font(.body.weight(.semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(IceHue.sky.mark)
                TextField("watch.addSymbol", text: $newTickerInput,
                          prompt: Text("watch.addSymbol").foregroundStyle(IcePalette.inkTertiary))
                    .font(.subheadline)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($addingSymbol)
                    .onSubmit(addTicker)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 42)
            .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(IcePalette.hairline, lineWidth: 0.7)
            )

            Button(action: addTicker) {
                Text("添加")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(inputIsBlank ? IcePalette.inkSecondary : .white)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 42)
                    .background {
                        if inputIsBlank {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(IcePalette.subSurface)
                        } else {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(IcePalette.primaryPillGradient)
                        }
                    }
            }
            .buttonStyle(.plain)
            .disabled(inputIsBlank)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 10)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: addTickerPulse)

        if store.watchlist.isEmpty {
            IceEmptyStateView(
                icon: .star,
                title: "暂无自选标的",
                description: "添加美股代码或中文简称后，将在「今日」雷达实时聚合异动、期权与目标价变化。",
                hue: .sky
            )
            .padding(.vertical, 56)
        } else {
            IceHairline()

            BreadthStrip(counts: WatchlistBreadth(changes: store.watchlist.map {
                store.resolvedQuote(for: $0).changePct
            }))

            IceSectionBand()

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("标的 · 共 \(store.watchlist.count) 只")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.inkTertiary)
                    Spacer()
                    Text("watch.priceChange")
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 8)

                IceHairline()

                ForEach(Array(store.watchlist.enumerated()), id: \.element) { idx, sym in
                    let snapshot = snapshotInfo(for: sym)
                    let quote = store.resolvedQuote(for: sym)
                    HStack(spacing: 10) {
                        Button {
                            store.openStock(sym)
                        } label: {
                            HStack(spacing: 12) {
                                StockLogoView(symbol: sym, size: 38)
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(sym)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(IcePalette.ink)
                                        if let badge = snapshot.badge {
                                            IcePillBadge(badge, color: snapshot.badgeColor)
                                        }
                                    }
                                    Text(snapshot.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(IcePalette.inkSecondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 6)
                                BrokerageQuoteTrailingView(
                                    price: quote.price,
                                    changePct: quote.changePct,
                                    isLive: quote.isLive
                                )
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if editingStocks {
                            Button(role: .destructive) {
                                store.toggleWatchlist(sym)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(IcePalette.coral)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("移除 \(sym)")
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)

                    if idx < store.watchlist.count - 1 {
                        IceHairline(insetLeading: 66)
                    }
                }
            }
        }
    }

    private func snapshotInfo(for symbol: String) -> (subtitle: String, badge: String?, badgeColor: Color) {
        let upper = symbol.uppercased()
        if let radar = store.today?.watchlistRadar.first(where: { $0.symbol.uppercased() == upper && $0.matchKind == "watchlist" }) {
            let sub = !radar.name.isEmpty && radar.name != upper ? "\(radar.name) · \(radar.segment)" : (radar.segment.isEmpty ? radar.detail : radar.segment)
            return (sub, radar.badge, IcePalette.toneColor(radar.tone))
        }
        if let hi = store.today?.premarketFocus.highlights.first(where: { $0.symbol.uppercased() == upper }) {
            return (hi.name.isEmpty ? hi.segment : hi.name, "盘前焦点", IcePalette.warmingInk)
        }
        if let opt = store.today?.optionRadar.top.first(where: { $0.symbol.uppercased() == upper }) {
            let text = opt.volumeX.map { String(format: "期权 %.1fx", $0) } ?? opt.biasDetail
            return (opt.name.isEmpty ? opt.segment : opt.name, text, IcePalette.optionLeanColor(opt.leanLabel))
        }
        return ("公开参考行情 · 点击看全屏 K 线", nil, IcePalette.sky)
    }

    private func addTicker() {
        guard let added = store.addWatchlistSymbol(newTickerInput) else {
            withAnimation(IceSpring.crisp) {
                statusBanner = "无法识别该股票代码，请输入美股代码或常见简称（如 NVDA / 2330）。"
            }
            return
        }
        newTickerInput = ""
        addingSymbol = false
        addTickerPulse += 1
        withAnimation(IceSpring.crisp) {
            statusBanner = "已加入自选：\(added)"
        }
    }

    // MARK: - 2. Followed AI Chain Segments

    @ViewBuilder
    private var followedSegmentsContent: some View {
        if store.followedSegments.isEmpty {
            IceEmptyStateView(
                icon: .layers,
                title: "尚未关注产业链环节",
                description: "在「探索」页点亮关注的 AI 产业链环节（如光模块、存储、晶圆代工），即可在首页联动提醒。",
                hue: .aqua,
                actionTitle: "前往探索页"
            ) {
                store.activeExploreTab = 0
                store.selectedTab = .explore
            }
            .padding(.vertical, 52)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("已关注 \(store.followedSegments.count) 个环节 · 实时联动今日雷达")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.inkTertiary)
                    Spacer()
                    Button("增选更多") {
                        store.activeExploreTab = 0
                        store.selectedTab = .explore
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 8)

                IceHairline()

                ForEach(Array(store.followedSegments.enumerated()), id: \.element) { idx, seg in
                    HStack(spacing: 12) {
                        Button {
                            store.openSegment(seg)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "star.fill")
                                    .font(.footnote)
                                    .symbolRenderingMode(.hierarchical)
                                    .foregroundStyle(IcePalette.sky)
                                Text(seg)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(IcePalette.ink)
                                Spacer()
                                Text("查看环节")
                                    .font(.caption)
                                    .foregroundStyle(IcePalette.inkTertiary)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(IcePalette.inkTertiary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            withAnimation(IceSpring.crisp) {
                                store.removeFollowedSegments(at: IndexSet(integer: idx))
                            }
                        } label: {
                            Image(systemName: "minus.circle")
                                .font(.subheadline)
                                .foregroundStyle(IcePalette.inkTertiary)
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("取消关注 \(seg)")
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)

                    if idx < store.followedSegments.count - 1 {
                        IceHairline(insetLeading: 16)
                    }
                }
            }
        }
    }

    // MARK: - 3. Bookmarked Digests

    @ViewBuilder
    private var bookmarksContent: some View {
        if store.bookmarkedSlugs.isEmpty {
            IceEmptyStateView(
                icon: .bookmark,
                title: "暂无收藏的冰析",
                description: "在「冰析」刊物阅读页点击收藏后，会同步保存在这里。",
                hue: .sky
            )
            .padding(.vertical, 56)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(store.bookmarkedSlugs.enumerated()), id: \.element) { idx, slug in
                    let digest = store.digestSummaryBySlug[slug]
                    Button {
                        store.openDigest(slug)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "bookmark.fill")
                                .font(.footnote)
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(IcePalette.sky)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(digest?.title ?? slug.replacingOccurrences(of: "-", with: " "))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(IcePalette.ink)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                if let digest {
                                    Text("\(digest.categoryLabel) · \(digest.date)")
                                        .font(.caption)
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.inkTertiary)
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if idx < store.bookmarkedSlugs.count - 1 {
                        IceHairline(insetLeading: 16)
                    }
                }
            }
        }
    }
}

// MARK: - StoreKit 2 Pro Subscription Paywall Sheet (Crystalline Mist Edition)

struct ProSubscriptionSheet: View {
    @Bindable var storeKit: StoreKitManager
    @State private var eligibleTrials: Set<String> = []
    let onOpenLegalURL: (URL) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            IcePillBadge("IceBrief Pro", color: IcePalette.sky)
                            Spacer()
                            LivingIceCoreView(band: .hardFrost, size: 66, animated: false)
                                .padding(4)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(IceHue.sky.cardBorder, lineWidth: 0.75)
                                )
                        }
                        Text("更深一层的冷静市场视角")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                        Text("完整解锁个股 30 日期权异动序列、外资公开目标价全历史、30 日冰层剖面走势与全部公开原创冰析 2× 长图导出。")
                            .font(.subheadline)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineSpacing(4)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .iceMistCard(hue: .sky, cornerRadius: 22, padding: 18)

                    VStack(alignment: .leading, spacing: 0) {
                        proPerkRow(
                            icon: .activitySparkles,
                            hue: .orchid,
                            title: "30 日期权异动序列",
                            subtitle: "追踪个股多空成交结构与量能放量轨迹"
                        )
                        IceHairline(insetLeading: 44)
                        proPerkRow(
                            icon: .target,
                            hue: .coral,
                            title: "外资公开目标价全历史",
                            subtitle: "叠加 K 线走势直观对比机构预期中位数"
                        )
                        IceHairline(insetLeading: 44)
                        proPerkRow(
                            icon: .layers,
                            hue: .sky,
                            title: "30 日冰层剖面走势",
                            subtitle: "完整回溯 6 维冰度因子与市场裂纹演变"
                        )
                        IceHairline(insetLeading: 44)
                        proPerkRow(
                            icon: .sparkles,
                            hue: .jade,
                            title: "2× 高清原版长图导出",
                            subtitle: "盘前、期权、AI 链研报与冰析一键保存分享"
                        )
                    }
                    .padding(.vertical, 2)

                    if storeKit.isLoading && storeKit.products.isEmpty {
                        ProgressView("正在读取 App Store 订阅方案…")
                            .font(.footnote)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 28)
                    } else if storeKit.products.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("plans.unavailable")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(IcePalette.ink)
                            Text("plans.retry")
                                .font(.footnote)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineSpacing(3)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .iceSubTile(cornerRadius: 16)
                    } else {
                        VStack(spacing: 10) {
                            ForEach(storeKit.products, id: \.id) { product in
                                Button {
                                    Task { await storeKit.purchase(product) }
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 4) {
                                            HStack(spacing: 6) {
                                                Text(product.displayName)
                                                    .font(.headline.weight(.bold))
                                                    .foregroundStyle(IcePalette.ink)
                                                if eligibleTrials.contains(product.id), let trial = storeKit.trialDescription(for: product) {
                                                    IcePillBadge(trial, color: IcePalette.sage)
                                                }
                                            }
                                            Text(product.description)
                                                .font(.caption)
                                                .foregroundStyle(IcePalette.inkSecondary)
                                        }
                                        Spacer()
                                        Text(product.displayPrice)
                                            .font(.headline.weight(.bold))
                                            .monospacedDigit()
                                            .foregroundStyle(IcePalette.sky)
                                    }
                                    .padding(16)
                                    .iceSubTile(cornerRadius: 16)
                                }
                                .iceCrystallinePress()
                                .disabled(storeKit.isLoading)
                            }
                        }
                    }

                    if let msg = storeKit.statusMessage {
                        Text(msg)
                            .font(.footnote)
                            .foregroundStyle(IcePalette.sky)
                            .padding(.horizontal, 4)
                    }

                    Button {
                        Task { await storeKit.restorePurchases() }
                    } label: {
                        Text("恢复购买")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 46)
                    }
                    .buttonStyle(.bordered)
                    .tint(IcePalette.sky)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("订阅确认后将由您的 Apple ID 账户扣款；若未在当前周期结束前至少 24 小时取消，订阅将自动续期。您可随时在设备「设置 → Apple ID → 订阅」中管理或取消。")
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkTertiary)
                            .lineSpacing(3)
                        HStack(spacing: 16) {
                            Button("隐私政策") { onOpenLegalURL(AppConfig.privacyPolicyURL) }
                            Button("服务条款") { onOpenLegalURL(AppConfig.termsOfServiceURL) }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.sky)
                    }
                    .padding(.horizontal, 4)
                }
                .padding(16)
            }
            .background(Color.white.ignoresSafeArea())
            .scrollIndicators(.hidden)
            .navigationTitle("IceBrief Pro")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .task {
                if storeKit.products.isEmpty, !storeKit.isLoading {
                    await storeKit.refreshProducts()
                }
            }
            .task(id: storeKit.products.map(\.id)) {
                var ids = Set<String>()
                for product in storeKit.products {
                    if let subscription = product.subscription, await subscription.isEligibleForIntroOffer {
                        ids.insert(product.id)
                    }
                }
                if !Task.isCancelled { eligibleTrials = ids }
            }
        }
    }

    private func proPerkRow(icon: IceIcon, hue: IceHue, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            IceGlyph(icon, hue: hue, container: .square(32))
            VStack(alignment: .leading, spacing: 2.5) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(IcePalette.ink)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 4)
        }
        .padding(.vertical, 10)
    }
}
