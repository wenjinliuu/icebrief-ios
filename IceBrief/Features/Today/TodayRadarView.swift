import SwiftUI

private enum FlashFilter: String, CaseIterable, Identifiable, Hashable {
    case all = "全部"
    case followed = "自选与行业"
    case p0 = "重要 P0"
    case official = "官方源"

    var id: String { rawValue }
}

struct TodayRadarView: View {
    @Bindable var store: AppStore
    let zoomNamespace: Namespace.ID

    @State private var showSettings = false
    @State private var showPushSheet = false
    @State private var showFlashSheet = false
    @State private var showGlossarySheet = false
    @State private var showMoreFlashesInline = false
    @State private var activeFlashURL: IdentifiableURL?
    @State private var activeBriefItem: NewsBriefItem?

    private var allFlashes: [FlashItemDTO] {
        if !store.flashes.isEmpty { return store.flashes }
        return store.today?.flashes ?? []
    }

    private var importantAlerts: [FlashItemDTO] {
        if let alerts = store.today?.importantAlerts, !alerts.isEmpty { return Array(alerts.prefix(3)) }
        return Array(allFlashes.filter { $0.tier == "P0" || $0.resolvedSourceCount >= 2 }.prefix(3))
    }

    private var streamFlashes: [FlashItemDTO] {
        let pinnedIDs = Set(importantAlerts.map(\.id))
        return allFlashes.filter { !pinnedIDs.contains($0.id) }
    }

    private var snapshot: IceIndexSnapshot {
        store.currentIceSnapshot
    }

    private var reportChannels: [DailyReportChannelDTO] {
        if !store.dailyReports.isEmpty { return store.dailyReports }
        return store.today?.dailyReports ?? []
    }

    var body: some View {
        NavigationStack(path: $store.todayPath) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    mastheadHeader

                    if store.todayState.isStale {
                        staleNotice
                            .padding(.bottom, 10)
                    } else if let err = store.todayState.errorMessage, store.today == nil {
                        errorNotice(message: err)
                            .padding(.bottom, 10)
                    }

                    // 1. 活体冰核 + 多周期冰度走势 + 四维遥测（全白无框直铺，3D 冰块与纯白画布无缝相融）
                    livingIceHeroStage

                    // 2. 6 项跨资产精致横带（轻雾微底，轻点全屏查看多周期 K 线）
                    CrossAssetInstrumentBar(assets: store.today?.crossAssets) { asset in
                        store.openCrossAsset(asset)
                    }
                    .padding(.top, 12)
                    .padding(.bottom, 16)

                    IceSectionBand()

                    // 3. 重点催化（单层同色浅雾聚焦块）+ 冰脉冲实时快讯直铺流
                    unifiedFlashHubSection

                    IceSectionBand()

                    // 4. 今日完整报告（珊瑚橙 / 柔薰衣紫 / 冰蓝 三色雾光封面横滑）
                    dailyReportsMagazineRail
                        .padding(.vertical, 16)

                    IceSectionBand()

                    // 5. 自选与行业雷达（纯白直铺）
                    watchlistRadarSection

                    // 6. 盘前焦点（纯白直铺）
                    if let focus = store.today?.premarketFocus {
                        IceSectionBand()
                        premarketFocusSection(focus)
                    }

                    // 7. 期权异动雷达（纯白直铺）
                    if let option = store.today?.optionRadar {
                        IceSectionBand()
                        optionRadarSection(option)
                    }

                    // 8. 外资公开评级速览（纯白直铺）
                    if let ratings = store.today?.ratingsBrief, !ratings.items.isEmpty {
                        IceSectionBand()
                        ratingsBriefSection(ratings)
                    }

                    // 9. 官方宏观日程与预测脉冲预览（纯白直铺）
                    let upcomingCalendar = store.today?.macroCalendar ?? []
                    let macro = store.today?.macroPulsePreview ?? []
                    if !macro.isEmpty || !upcomingCalendar.isEmpty {
                        IceSectionBand()
                        macroPreviewSection(macro, calendar: upcomingCalendar)
                    }

                    Text(store.today?.disclaimer ?? AppConfig.complianceDisclaimer)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                        .lineSpacing(3)
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .padding(.bottom, 24)
                }
            }
            .background(Color.white.ignoresSafeArea())
            .scrollIndicators(.hidden)
            .refreshable {
                await store.loadToday(forceRefresh: true)
                await store.loadIceLab(forceRefresh: true)
                await store.loadFlashes(forceRefresh: true)
                await store.loadReports(forceRefresh: true)
            }
            .navigationDestination(for: StockRoute.self) { route in
                StockHubView(symbol: route.symbol, store: store)
            }
            .navigationDestination(for: CrossAssetRoute.self) { route in
                CrossAssetDetailView(route: route, store: store)
            }
            .task {
                if store.today == nil { await store.loadToday() }
                if store.flashes.isEmpty { await store.loadFlashes() }
                if store.dailyReports.isEmpty { await store.loadReports() }
            }
            .toolbarVisibility(.hidden, for: .navigationBar)
            .sheet(isPresented: $showSettings) {
                SettingsView(store: store)
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showPushSheet) {
                PushQuickSheet(store: store)
                    .presentationDetents([.medium, .large])
                    .presentationCornerRadius(24)
            }
            .sheet(isPresented: $showFlashSheet) {
                FlashFeedSheet(store: store)
                    .presentationCornerRadius(24)
            }
            .sheet(isPresented: $showGlossarySheet) {
                let entries: [IceGlossaryEntry] = {
                    if let server = store.iceLab?.glossary, !server.isEmpty {
                        return server.map {
                            IceGlossaryEntry(key: $0.key, term: $0.term, plainTitle: $0.plainTitle, summary: $0.summary, scaleHint: $0.scaleHint)
                        }
                    }
                    return IceGlossaryEntry.defaultEntries
                }()
                IceGlossarySheet(entries: entries)
                    .presentationDetents([.large])
                    .presentationCornerRadius(24)
            }
            .sheet(item: $activeFlashURL) { item in
                SafariSheetView(url: item.url)
                    .ignoresSafeArea()
            }
            .sheet(item: $activeBriefItem) { brief in
                FlashBriefSheet(
                    brief: brief,
                    languageMode: $store.newsLanguageMode,
                    quoteProvider: { sym in store.resolvedQuote(for: sym) },
                    onSelectTicker: { sym in store.openStock(sym) },
                    onSelectSegment: { seg in store.openSegment(seg) }
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(24)
            }
        }
    }

    // MARK: - Editorial Masthead + Liquid Glass Controls

    private var mastheadHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("冰块简报")
                    .font(.system(size: 28, weight: .bold))
                    .tracking(-0.6)
                    .foregroundStyle(IcePalette.ink)

                HStack(spacing: 6) {
                    IceLivePulseDot(color: IceHue.aqua.mark, size: 6)
                    Text(store.today?.sessionLabel ?? "公开市场快照 · 同步中")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            GlassEffectContainer(spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        showPushSheet = true
                    } label: {
                        Image(systemName: store.pushRules.enabled ? "bell.badge.fill" : "bell")
                            .font(.system(size: 17, weight: .semibold))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(store.pushRules.enabled ? IcePalette.sky : IcePalette.ink)
                            .symbolEffect(.bounce, value: store.pushRules.enabled)
                            .frame(width: 44, height: 44)
                            .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("推送设置")

                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 18, weight: .medium))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(IcePalette.ink)
                            .frame(width: 44, height: 44)
                            .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("设置")
                    .accessibilityIdentifier("home_settings_button")
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    // MARK: - Subtle Status Notices

    private var staleNotice: some View {
        HStack(spacing: 8) {
            IceGlyph(.cloudOff, hue: .coral, container: .bare(17))
            Text("离线缓存快照，下拉同步最新公开数据")
                .font(.footnote)
                .foregroundStyle(IcePalette.ink)
            Spacer()
        }
        .iceMistCard(hue: .coral, cornerRadius: 14, padding: 12)
        .padding(.horizontal, 16)
    }

    private func errorNotice(message: String) -> some View {
        HStack(spacing: 10) {
            IceGlyph(.wifiAlert, hue: .crimson, container: .bare(18))
            Text(message)
                .font(.footnote)
                .foregroundStyle(IcePalette.ink)
                .lineLimit(2)
            Spacer()
            Button("重试") {
                Task { await store.loadToday(forceRefresh: true) }
            }
            .font(.footnote.weight(.bold))
            .foregroundStyle(IcePalette.sky)
        }
        .iceMistCard(hue: .crimson, cornerRadius: 14, padding: 12)
        .padding(.horizontal, 16)
    }

    // MARK: - 1. Pure-White Living Ice Core Stage Card

    private var livingIceHeroStage: some View {
        let index = store.today?.iceIndex ?? store.iceLab?.iceIndex
        let lab = store.iceLab.flatMap { $0.iceIndex.day == index?.day ? $0 : nil }
        let activeCracks = store.iceLab?.cracks ?? index?.cracks ?? []
        let heroAnimated = store.selectedTab == .today && !store.showIceLab
            && !showSettings && !store.showSearch && !showPushSheet && !showFlashSheet && !showGlossarySheet && activeFlashURL == nil && activeBriefItem == nil

        return VStack(spacing: 10) {
            // 顶部独立标题与「指标说明」入口（不嵌套在 ice_index_card 按钮内，确保点击与无障碍完全独立）
            HStack(spacing: 8) {
                Capsule(style: .continuous)
                    .fill(IceHue.sky.verticalBarGradient)
                    .frame(width: 3.5, height: 16)
                    .accessibilityHidden(true)

                Text("market.temperature")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)

                Button {
                    showGlossarySheet = true
                } label: {
                    HStack(spacing: 3.5) {
                        Image(systemName: "info.circle")
                            .font(.system(size: 11, weight: .semibold))
                            .symbolRenderingMode(.hierarchical)
                        Text("指标说明")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(IcePalette.sky)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(IceHue.sky.pillFill, in: Capsule(style: .continuous))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(IceHue.sky.pillBorder, lineWidth: 0.7)
                    )
                    .frame(minHeight: 38)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("冰度指标说明")
                .accessibilityIdentifier("home_glossary_button")

                Spacer(minLength: 4)

                Button {
                    store.showIceLab = true
                } label: {
                    HStack(spacing: 3.5) {
                        Text("market.panorama")
                        Image(systemName: "arrow.up.right")
                            .font(.caption2.bold())
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                    .frame(minHeight: 38)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            Button {
                store.showIceLab = true
            } label: {
                MarketIceHero(snapshot: snapshot, animated: heroAnimated, showTitle: false)
                    .contentShape(Rectangle())
                    .matchedTransitionSource(id: "living_ice_core", in: zoomNamespace)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("ice_index_card")

            IceHairline()

            MarketTrend(
                history: store.resolvedIceHistory,
                metrics: index?.cryoMetrics ?? lab?.iceIndex.cryoMetrics,
                bed: index?.macroIceBed ?? lab?.macroIceBed ?? lab?.iceIndex.macroIceBed,
                cracks: activeCracks,
                facets: snapshot.facets,
                animated: heroAnimated
            )
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 6)
        .sensoryFeedback(.impact(flexibility: .solid, intensity: 0.45), trigger: store.showIceLab)
        .task(id: index?.day) {
            if index != nil, store.resolvedIceHistory.isEmpty {
                await store.loadIceLab()
            }
        }
    }

    // MARK: - 3. Unified Pinned Catalysts (Same-Hue Mist Box) + Live Flash Stream

    private var unifiedFlashHubSection: some View {
        let alerts = importantAlerts
        let items = streamFlashes

        return VStack(alignment: .leading, spacing: 0) {
            IceSectionHeader(
                "重点催化 · 冰脉冲",
                accent: .sky,
                trailingTitle: allFlashes.isEmpty ? "全屏" : "全屏 \(allFlashes.count)"
            ) {
                showFlashSheet = true
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 12)

            if !alerts.isEmpty {
                pinnedAlertsBlock(alerts)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 6)
            }

            if items.isEmpty {
                if alerts.isEmpty {
                    Text("market.flashEmpty")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .padding(16)
                }
            } else {
                let limit = showMoreFlashesInline ? 12 : 5
                let visibleItems = Array(items.prefix(limit))
                flashRowsStack(visibleItems)

                if items.count > 5 {
                    IceHairline(insetLeading: 16)
                    HStack(spacing: 12) {
                        Button {
                            withAnimation(IceSpring.crisp) {
                                showMoreFlashesInline.toggle()
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(showMoreFlashesInline ? "收起快讯" : "展开更多快讯（共 \(items.count) 条）")
                                Image(systemName: showMoreFlashesInline ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 9.5, weight: .bold))
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.inkSecondary)
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Button {
                            showFlashSheet = true
                        } label: {
                            HStack(spacing: 3) {
                                Text("全屏检索")
                                Image(systemName: "arrow.up.left.and.arrow.down.right")
                                    .font(.system(size: 9.5, weight: .semibold))
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.sky)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
        }
        .padding(.bottom, 6)
        .accessibilityIdentifier("today_flash_card")
    }

    private func flashRowsStack(_ visibleItems: [FlashItemDTO]) -> some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Array(visibleItems.enumerated()), id: \.element.id) { idx, item in
                FlashItemRow(
                    item: item,
                    mode: store.newsLanguageMode,
                    onSelectTicker: { sym in store.openStock(sym) },
                    onSelectSegment: { seg in store.openSegment(seg) },
                    onOpenBrief: { flash in activeBriefItem = NewsBriefItem(flash: flash) }
                )
                if idx < visibleItems.count - 1 {
                    IceHairline(insetLeading: 16)
                }
            }
        }
    }

    private func pinnedAlertsBlock(_ alerts: [FlashItemDTO]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                IceGlyph(.sparkles, hue: .sky, container: .bare(15))
                Text("每日重点催化")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(IcePalette.sky)
                IceLivePulseDot(color: IceHue.sky.mark, size: 5.5)
                Spacer()
                Text("高优共振")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(IcePalette.sky.opacity(0.8))
            }
            .padding(.bottom, 8)

            ForEach(Array(alerts.prefix(3).enumerated()), id: \.element.id) { idx, item in
                let isEng = item.isEnglishSource
                let headline = (store.newsLanguageMode == .original || !isEng)
                    ? item.headline
                    : (item.headlineZh ?? item.headline)
                let previewLine = item.listPreviewLine(mode: store.newsLanguageMode)
                let subline: String? = (isEng && store.newsLanguageMode == .bilingual && item.headlineZh != nil && item.headlineZh != item.headline)
                    ? item.headline
                    : nil

                Button {
                    activeBriefItem = NewsBriefItem(flash: item)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(item.resolvedSourceCount >= 2 ? "\(item.resolvedSourceCount) 源共振" : "P0")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(IcePalette.warmingInk)
                                .fixedSize()
                            if item.isUpdatedEvent {
                                Text("已更新")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(IcePalette.aqua)
                                    .fixedSize()
                            }
                            Text(item.source)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(1)
                                .layoutPriority(-1)
                            if let seg = item.resolvedSegments.first {
                                Text("· \(seg)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(IcePalette.indigo)
                                    .lineLimit(1)
                                    .layoutPriority(-1)
                            }
                            Spacer(minLength: 4)
                            if item.resolvedKeyPoints.count >= 2 {
                                Text("\(item.resolvedKeyPoints.count)要点")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(IcePalette.sky)
                                    .fixedSize()
                            }
                            Text(compactRelativeTime(item.timeLabel))
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                                .lineLimit(1)
                                .fixedSize()
                        }
                        Text(headline)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(IcePalette.ink)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                        if let previewLine {
                            Text(previewLine)
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)
                        }
                        if let subline {
                            Text(subline)
                                .font(.caption2)
                                .foregroundStyle(IcePalette.inkTertiary)
                                .multilineTextAlignment(.leading)
                                .lineLimit(1)
                        }
                    }
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if idx < min(alerts.count, 3) - 1 {
                    Rectangle()
                        .fill(IceHue.sky.cardBorder.opacity(0.7))
                        .frame(height: 0.65)
                }
            }
        }
        .iceMistCard(hue: .sky, cornerRadius: 16, padding: 13)
        .accessibilityIdentifier("today_important_alerts_card")
    }

    // MARK: - 4. Daily Reports Magazine Rail (Same-Hue Mist Cards: Coral / Wisteria / Sky)

    private var dailyReportsMagazineRail: some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("今日完整报告", accent: .orchid, trailingTitle: "原版精排")
                .padding(.horizontal, 16)

            ScrollView(.horizontal) {
                HStack(spacing: 11) {
                    ForEach(DailyReportKind.allCases) { kind in
                        let ch = reportChannels.first(where: { $0.kind == kind.rawValue })
                        let hue = IcePalette.hue(forReport: kind)
                        Button {
                            store.openDailyReport(kind: kind, date: ch?.latestDate)
                        } label: {
                            VStack(alignment: .leading, spacing: 11) {
                                HStack {
                                    ReportGlyph(kind: kind)
                                    Spacer()
                                    Text(ch?.latestDate.map { String($0.suffix(5)) } ?? "最新")
                                        .font(.caption.weight(.semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(hue.ink)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Color.white.opacity(0.88), in: Capsule(style: .continuous))
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(kind.shortTitle)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(IcePalette.ink)
                                    Text(ch?.headline ?? "阅读最新完整版")
                                        .font(.caption)
                                        .foregroundStyle(IcePalette.inkSecondary)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                        .frame(minHeight: 32, alignment: .topLeading)
                                }

                                HStack(spacing: 4) {
                                    Text("阅读原版")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(hue.ink)
                                    Spacer()
                                    Image(systemName: "arrow.up.right")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(hue.ink)
                                }
                            }
                            .frame(width: 152, alignment: .leading)
                            .iceMistCard(hue: hue, cornerRadius: 18, padding: 14)
                            .shadow(color: IcePalette.cardShadow, radius: 8, x: 0, y: 2)
                        }
                        .iceCrystallinePress()
                        .iceHorizontalCardScrollTransition()
                        .accessibilityIdentifier("daily_report_card_\(kind.rawValue)")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - 5. Watchlist Radar

    private var watchlistRadarSection: some View {
        let items = store.today?.watchlistRadar ?? []
        return VStack(alignment: .leading, spacing: 0) {
            IceSectionHeader(
                items.isEmpty ? "自选与行业雷达" : "自选与行业雷达 · \(items.count)",
                accent: .sky,
                trailingTitle: "\(store.watchlist.count)股 · \(store.followedSegments.count)行业"
            ) {
                store.selectedTab = .watchlist
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 8)

            if items.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    if store.watchlist.isEmpty {
                        Text("关注标的或产业链环节触发快讯、盘前异动、期权放量或评级变更时，将自动汇总于此。")
                            .font(.footnote)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineSpacing(3)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 16)
                    } else {
                        ForEach(Array(store.watchlist.prefix(5).enumerated()), id: \.element) { idx, sym in
                            let q = store.resolvedQuote(for: sym)
                            Button {
                                store.openStock(sym)
                            } label: {
                                HStack(spacing: 12) {
                                    StockLogoView(symbol: sym, size: 36)
                                    VStack(alignment: .leading, spacing: 2.5) {
                                        Text(sym)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(IcePalette.ink)
                                        Text("自选跟踪中 · 暂无新触发")
                                            .font(.caption)
                                            .foregroundStyle(IcePalette.inkSecondary)
                                    }
                                    Spacer(minLength: 6)
                                    BrokerageQuoteTrailingView(price: q.price, changePct: q.changePct, isLive: q.isLive)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 11)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if idx < min(store.watchlist.count, 5) - 1 {
                                IceHairline(insetLeading: 64)
                            }
                        }
                    }
                }
                .padding(.bottom, 6)
            } else {
                ForEach(Array(items.prefix(6).enumerated()), id: \.element.id) { idx, item in
                    let resolved = (item.matchKind == "followed_segment" || item.matchKind == "chain_ripple")
                        ? (price: Double?.none, changePct: Double?.none, isLive: false)
                        : store.resolvedQuote(for: item.symbol)
                    let displayPrice = resolved.price ?? item.price
                    let displayChg = resolved.changePct ?? item.changePct

                    WatchlistRadarRow(
                        item: item,
                        price: displayPrice,
                        changePct: displayChg,
                        isLiveQuote: resolved.isLive
                    ) {
                        if item.matchKind == "followed_segment" || item.matchKind == "chain_ripple" {
                            if let raw = item.url, let u = URL(string: raw) {
                                activeFlashURL = IdentifiableURL(u)
                            } else if let seg = item.segmentMatch {
                                store.openSegment(seg)
                            } else if !item.symbol.isEmpty {
                                store.openStock(item.symbol)
                            }
                        } else {
                            store.openStock(item.symbol)
                        }
                    }
                    if idx < min(items.count, 6) - 1 {
                        IceHairline(insetLeading: 64)
                    }
                }
                .padding(.bottom, 6)
            }
        }
        .padding(.bottom, 6)
        .accessibilityIdentifier("watchlist_radar_card")
    }

    // MARK: - 6. Premarket Focus

    private func premarketFocusSection(_ focus: PremarketFocusDTO) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader("盘前焦点 · \(focus.moveCount) 只异动", accent: .coral, trailingTitle: "完整盘前") {
                store.openDailyReport(kind: .premarket, date: focus.date)
            }
            .padding(.horizontal, 16)

            HStack(alignment: .top, spacing: 8) {
                Text(focus.headline)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if !focus.mood.isEmpty {
                    IcePillBadge(focus.mood, color: IcePalette.warmingInk)
                }
            }
            .padding(.horizontal, 16)

            if !focus.summary.isEmpty {
                Text(focus.summary)
                    .font(.footnote)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineSpacing(3.5)
                    .lineLimit(3)
                    .padding(.horizontal, 16)
            }

            if !focus.highlights.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(focus.highlights) { item in
                            Button {
                                store.openStock(item.symbol)
                            } label: {
                                HStack(spacing: 6) {
                                    StockLogoView(symbol: item.symbol, size: 22)
                                    Text(item.symbol)
                                        .font(.footnote.weight(.bold))
                                        .foregroundStyle(IcePalette.ink)
                                    if let chg = item.changePct {
                                        Text(IceFormat.signedPercent(chg))
                                            .font(.footnote.weight(.semibold))
                                            .monospacedDigit()
                                            .foregroundStyle(chg >= 0 ? IcePalette.sage : IcePalette.coral)
                                    }
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .iceSubTile(cornerRadius: 11)
                            }
                            .iceCrystallinePress()
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .scrollIndicators(.hidden)
            }

            if !focus.news.isEmpty {
                IceHairline(insetLeading: 16)
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(focus.news.prefix(3)) { n in
                        HStack(alignment: .top, spacing: 8) {
                            Circle()
                                .fill(IceHue.coral.iconGradient)
                                .frame(width: 5.5, height: 5.5)
                                .padding(.top, 6)
                            Text(n.text)
                                .font(.footnote)
                                .foregroundStyle(IcePalette.ink.opacity(0.9))
                                .lineLimit(2)
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
        .padding(.vertical, 16)
    }

    // MARK: - 7. Option Activity Radar

    private func optionRadarSection(_ radar: OptionRadarDTO) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            IceSectionHeader("期权异动雷达", accent: .wisteria, trailingTitle: "完整期权") {
                store.openDailyReport(kind: .option, date: radar.date)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 8)

            if let cp = radar.marketCp {
                HStack(spacing: 8) {
                    IcePillBadge(String(format: "大盘 CP %.2f", cp), color: IcePalette.wisteria)
                    if radar.strongCount > 0 {
                        IcePillBadge("强异动 \(radar.strongCount)（AI 链 \(radar.aiStrongCount)）", color: IcePalette.sky)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 6)
            }

            if radar.top.isEmpty {
                Text("当前交易日暂无显著期权放量记录")
                    .font(.footnote)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
            } else {
                ForEach(Array(radar.top.prefix(5).enumerated()), id: \.element.id) { idx, item in
                    OptionRadarRow(item: item) {
                        store.openStock(item.symbol)
                    }
                    if idx < min(radar.top.count, 5) - 1 {
                        IceHairline(insetLeading: 64)
                    }
                }
            }
        }
        .padding(.bottom, 8)
    }

    // MARK: - 8. Public Ratings Brief

    private func ratingsBriefSection(_ ratings: RatingsBriefDTO) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            IceSectionHeader("外资公开评级速览", accent: .indigo, trailingTitle: "完整研报") {
                store.openDailyReport(kind: .research, date: ratings.day)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 6)

            ForEach(Array(ratings.items.prefix(4).enumerated()), id: \.element.id) { idx, item in
                RatingBriefRow(item: item) {
                    store.openStock(item.symbol)
                }
                if idx < min(ratings.items.count, 4) - 1 {
                    IceHairline(insetLeading: 62)
                }
            }
        }
        .padding(.bottom, 8)
    }

    // MARK: - 9. Macro Calendar & Polymarket Preview

    private func macroPreviewSection(_ items: [MacroOddsPreviewDTO], calendar: [OfficialMacroCalendarEventDTO]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            IceSectionHeader("宏观日程与预测脉冲", accent: .aqua, trailingTitle: "全部宏观") {
                store.activeExploreTab = 1
                store.selectedTab = .explore
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 8)

            if !calendar.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(calendar.prefix(3)) { ev in
                            let hue: IceHue = ev.importance == "P0" ? .crimson : .sky
                            HStack(spacing: 7) {
                                Text(ev.countdownLabel ?? ev.date)
                                    .font(.system(size: 10.5, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(hue.ink)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(hue.pillFill, in: Capsule())
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(ev.title)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(IcePalette.ink)
                                        .lineLimit(1)
                                    Text(ev.displayScheduleText)
                                        .font(.system(size: 10))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.inkTertiary)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .iceSubTile(cornerRadius: 11)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .scrollIndicators(.hidden)
                .padding(.bottom, items.isEmpty ? 12 : 10)
            }

            if !calendar.isEmpty && !items.isEmpty {
                IceHairline(insetLeading: 16)
            }

            ForEach(Array(items.prefix(3).enumerated()), id: \.element.id) { idx, ev in
                let prob = min(max((ev.leadProb ?? 0) / 100.0, 0), 1)
                Button {
                    if let raw = ev.url, let u = URL(string: raw) {
                        activeFlashURL = IdentifiableURL(u)
                    } else {
                        store.activeExploreTab = 1
                        store.selectedTab = .explore
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(ev.displayTitle)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(IcePalette.ink)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 6)
                            if let p = ev.leadProb {
                                HStack(spacing: 4) {
                                    Text(String(format: "%.0f%%", p))
                                        .font(.headline.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.indigo)
                                        .contentTransition(.numericText(value: p))
                                    if let chg = ev.chg24h, abs(chg) >= 0.3 {
                                        Text("\(chg >= 0 ? "↗" : "↘")\(String(format: "%.1f", abs(chg)))")
                                            .font(.system(size: 11, weight: .bold))
                                            .monospacedDigit()
                                            .foregroundStyle(chg >= 0 ? IcePalette.sage : IcePalette.coral)
                                    }
                                }
                            }
                        }

                        IceProgressBar(progress: prob, hue: .indigo, height: 6)

                        HStack(spacing: 6) {
                            if !ev.displayLeadLabel.isEmpty {
                                IcePillBadge("领跑: \(ev.displayLeadLabel)", color: IcePalette.indigo)
                            }
                            if !ev.displaySummary.isEmpty {
                                Text(ev.displaySummary)
                                    .font(.caption)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if idx < min(items.count, 3) - 1 {
                    IceHairline(insetLeading: 16)
                }
            }
        }
        .padding(.bottom, 8)
    }
}

// MARK: - Refined Cross-Asset Carousel Cards (6 Assets Horizontal Scroll)

private struct CrossAssetInstrumentBar: View {
    let assets: [CrossAssetDTO]?
    let onSelect: (CrossAssetDTO) -> Void

    private var resolvedAssets: [CrossAssetDTO] {
        assets ?? [
            CrossAssetDTO(key: "GOLD", name: "黄金", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "WTI", name: "原油", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "US10Y", name: "10Y 美债", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "VIX", name: "VIX", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "BTC", name: "比特币", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "USD", name: "美元指数", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
        ]
    }

    private func shortName(_ asset: CrossAssetDTO) -> String {
        switch asset.key.uppercased() {
        case "GOLD": return "现货黄金"
        case "WTI": return "WTI 原油"
        case "US10Y": return "10Y 美债"
        case "VIX": return "VIX"
        case "BTC": return "比特币"
        case "USD": return "美元指数"
        default: return asset.name
        }
    }

    private func cardHue(for asset: CrossAssetDTO) -> IceHue {
        switch asset.tone.lowercased() {
        case "bull", "up": return .jade
        case "bear", "down": return .crimson
        case "warn", "hot", "amber": return .coral
        default: return .sky
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal) {
                HStack(spacing: 9) {
                    let list = Array(resolvedAssets.prefix(6))
                    ForEach(list) { asset in
                        let hue = cardHue(for: asset)
                        Button {
                            onSelect(asset)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(hue.iconGradient)
                                        .frame(width: 6.5, height: 6.5)
                                    Text(shortName(asset))
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(IcePalette.inkSecondary)
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 8.5, weight: .bold))
                                        .foregroundStyle(IcePalette.inkTertiary.opacity(0.65))
                                }

                                Text(asset.displayValue)
                                    .font(.system(size: 17, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(IcePalette.ink)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)

                                Text(asset.deltaText)
                                    .font(.system(size: 11, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(hue.ink)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2.5)
                                    .background(hue.pillFill, in: Capsule(style: .continuous))
                                    .lineLimit(1)
                            }
                            .frame(width: 102, alignment: .leading)
                            .padding(11)
                            .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(IcePalette.hairline, lineWidth: 0.7)
                            )
                            .contentShape(Rectangle())
                        }
                        .iceCrystallinePress(scale: 0.96)
                        .accessibilityIdentifier("cross_asset_\(asset.key)")
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.viewAligned)

            Text("assets.delay")
                .font(.system(size: 10.5))
                .foregroundStyle(IcePalette.inkTertiary)
                .padding(.horizontal, 16)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cross_asset_strip")
    }
}

// MARK: - Shared Brokerage Quote Trailing Pill (等宽现价 + 同色渐变涨跌幅胶囊)

struct BrokerageQuoteTrailingView: View {
    let price: Double?
    let changePct: Double?
    var isLive: Bool = false

    var body: some View {
        VStack(alignment: .trailing, spacing: 3.5) {
            if let price {
                HStack(spacing: 3.5) {
                    if isLive {
                        Circle()
                            .fill(IceHue.jade.mark)
                            .frame(width: 5.5, height: 5.5)
                    }
                    Text(price >= 1000 ? String(format: "$%.1f", price) : String(format: "$%.2f", price))
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.ink)
                        .contentTransition(.numericText(value: price))
                }
            }
            if let chg = changePct, chg.isFinite {
                Text(IceFormat.signedPercent(chg, digits: 2))
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(Color.white)
                    .frame(minWidth: 74, minHeight: 26)
                    .background(
                        IcePalette.changeBadgeGradient(chg),
                        in: RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    )
            } else if price == nil {
                Text("查看详情")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
            }
        }
        .frame(minWidth: 70, alignment: .trailing)
    }
}

// MARK: - Editorial Row Components

private struct WatchlistRadarRow: View {
    let item: WatchlistRadarItemDTO
    let price: Double?
    let changePct: Double?
    let isLiveQuote: Bool
    let onTap: () -> Void

    private var isSegmentRow: Bool {
        item.matchKind == "followed_segment" || item.matchKind == "chain_ripple"
    }

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .center, spacing: 11) {
                if isSegmentRow {
                    let hue: IceHue = item.matchKind == "chain_ripple" ? .coral : .indigo
                    Image(systemName: item.matchKind == "chain_ripple" ? "arrow.triangle.branch" : "square.stack.3d.up.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(hue.iconGradient, in: RoundedRectangle(cornerRadius: 10.5, style: .continuous))
                } else {
                    StockLogoView(symbol: item.symbol, size: 36, accentTone: item.tone)
                }

                VStack(alignment: .leading, spacing: 3.5) {
                    HStack(spacing: 5) {
                        if !isSegmentRow {
                            Text(item.symbol)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(IcePalette.ink)
                            if !item.name.isEmpty && item.name != item.symbol {
                                Text(item.name)
                                    .font(.caption)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .lineLimit(1)
                            }
                            IcePillBadge(
                                item.badge,
                                color: IcePalette.toneColor(item.tone)
                            )
                        } else {
                            Text(item.headline)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(IcePalette.ink)
                                .lineLimit(1)
                        }
                    }

                    Text(item.detail)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 6)

                if isSegmentRow {
                    VStack(alignment: .trailing, spacing: 4) {
                        IcePillBadge(
                            item.badge,
                            color: item.matchKind == "chain_ripple" ? IcePalette.warmingInk : IcePalette.indigo
                        )
                        if !item.timestampLabel.isEmpty {
                            Text(item.timestampLabel.count > 10 ? String(item.timestampLabel.prefix(10)) : item.timestampLabel)
                                .font(.system(size: 10.5))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                    }
                } else {
                    BrokerageQuoteTrailingView(
                        price: price,
                        changePct: changePct,
                        isLive: isLiveQuote
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct OptionRadarRow: View {
    let item: OptionRadarItemDTO
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                StockLogoView(
                    symbol: item.symbol,
                    size: 36,
                    accentTone: item.leanLabel.contains("Call") ? "bull" : item.leanLabel.contains("Put") ? "bear" : "flat"
                )
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(item.symbol)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                        Text(item.name)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineLimit(1)
                    }
                    Text([item.segment, item.leapLabel, item.hotSummary].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                VStack(alignment: .trailing, spacing: 4) {
                    if let volX = item.volumeX {
                        Text(String(format: "%.1fx", volX))
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.optionLeanColor(item.leanLabel))
                    }
                    IcePillBadge(item.biasDetail, color: IcePalette.optionLeanColor(item.leanLabel))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct RatingBriefRow: View {
    let item: RatingBriefItemDTO
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 12) {
                StockLogoView(symbol: item.symbol, size: 34)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("\(item.org) · \(item.symbol)")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                        if !item.ratingText.isEmpty || !item.rating.isEmpty {
                            IcePillBadge(
                                item.ratingText.isEmpty ? item.rating : item.ratingText,
                                color: IcePalette.indigo
                            )
                        }
                        Spacer()
                        if let tpNew = item.tpNew {
                            let tpOldText = item.tpOld.map { "\(IceFormat.currencyAmount($0, currency: item.currency)) → " } ?? ""
                            let isUp = (item.tpOld ?? tpNew) <= tpNew
                            Text("\(tpOldText)\(IceFormat.currencyAmount(tpNew, currency: item.currency))")
                                .font(.footnote.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(isUp ? IcePalette.sage : IcePalette.coral)
                        }
                    }
                    Text(item.view)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineLimit(2)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct PushQuickSheet: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("自选雷达提醒规则") {
                    RadarNotificationToggle(store: store)
                    Toggle("盘前焦点异动提醒", isOn: $store.pushRules.premarketDigest)
                        .disabled(!store.pushRules.enabled)
                    Toggle("期权强异动放量提醒", isOn: $store.pushRules.optionSurge)
                        .disabled(!store.pushRules.enabled)
                    Toggle("外资公开目标价调整提醒", isOn: $store.pushRules.ratingChange)
                        .disabled(!store.pushRules.enabled)
                }
                Section {
                    Text("远程推送设备令牌将在系统通知授权后匿名注册，也可登录 Apple / Google 账号跨设备同步规则。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .tint(IcePalette.sky)
            .navigationTitle("雷达提醒")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}

private struct FlashItemRow: View {
    let item: FlashItemDTO
    let mode: NewsLanguageMode
    let onSelectTicker: (String) -> Void
    let onSelectSegment: (String) -> Void
    let onOpenBrief: (FlashItemDTO) -> Void

    private var badgeColor: Color {
        if item.tier == "P0" { return IcePalette.coral }
        switch item.sourceKind {
        case "sec": return IcePalette.indigo
        case "macro": return IcePalette.warmingInk
        case "pulse": return IcePalette.wisteria
        case "media": return IcePalette.aqua
        default: return IcePalette.sky
        }
    }

    private var badgeTitle: String {
        if item.tier == "P0" { return "P0 · \(item.sourceKindLabel)" }
        return item.sourceKindLabel
    }

    private var primaryHeadline: String {
        if !item.isEnglishSource || mode == .original { return item.headline }
        return item.headlineZh ?? item.headline
    }

    private var primarySummary: String? {
        item.listPreviewLine(mode: mode)
    }

    private var secondaryHeadline: String? {
        guard item.isEnglishSource, mode == .bilingual,
              let zh = item.headlineZh, !zh.isEmpty, zh != item.headline else { return nil }
        return item.headline
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                IcePillBadge(badgeTitle, color: badgeColor)
                if item.resolvedSourceCount >= 2 {
                    IcePillBadge("\(item.resolvedSourceCount) 源共振", color: IcePalette.warmingInk)
                }
                if item.isUpdatedEvent {
                    IcePillBadge("已更新", color: IcePalette.aqua)
                }
                Text(item.source)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineLimit(1)
                if item.inWatchlist || item.inFollowedSegment == true {
                    Image(systemName: "star.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(IcePalette.amber)
                }
                Spacer(minLength: 4)
                if item.resolvedKeyPoints.count >= 2 {
                    Text("\(item.resolvedKeyPoints.count)要点")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(IcePalette.sky)
                        .fixedSize()
                }
                if !item.timeLabel.isEmpty {
                    Text(compactRelativeTime(item.timeLabel))
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.inkTertiary)
                        .lineLimit(1)
                        .fixedSize()
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(IcePalette.inkTertiary.opacity(0.7))
            }

            Button {
                onOpenBrief(item)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(primaryHeadline)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(IcePalette.ink)
                        .multilineTextAlignment(.leading)
                        .lineLimit(3)

                    if let primarySummary {
                        Text(primarySummary)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .multilineTextAlignment(.leading)
                            .lineSpacing(2)
                            .lineLimit(2)
                    }

                    if let secondaryHeadline {
                        Text(secondaryHeadline)
                            .font(.caption2)
                            .foregroundStyle(IcePalette.inkTertiary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if !item.tickers.isEmpty || !item.resolvedSegments.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(item.tickers.prefix(4), id: \.self) { sym in
                            Button {
                                onSelectTicker(sym)
                            } label: {
                                Text("$\(sym)")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(IcePalette.sky)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(IceHue.sky.pillFill, in: Capsule(style: .continuous))
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .strokeBorder(IceHue.sky.pillBorder, lineWidth: 0.65)
                                    )
                                    .frame(minHeight: 36)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                        ForEach(item.resolvedSegments.prefix(3), id: \.self) { seg in
                            Button {
                                onSelectSegment(seg)
                            } label: {
                                Text("#\(seg)")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(IcePalette.indigo)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(IceHue.indigo.pillFill, in: Capsule(style: .continuous))
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .strokeBorder(IceHue.indigo.pillBorder, lineWidth: 0.65)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

private func compactRelativeTime(_ raw: String) -> String {
    if let range = raw.range(of: " · ") {
        return String(raw[..<range.lowerBound])
    }
    return raw
}

private struct FlashFeedSheet: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var filter: FlashFilter = .all
    @State private var activeBriefItem: NewsBriefItem?

    private var items: [FlashItemDTO] {
        let base = !store.flashes.isEmpty ? store.flashes : (store.today?.flashes ?? [])
        let watchSet = Set(store.watchlist.map { $0.uppercased() })
        let segSet = Set(store.followedSegments)
        switch filter {
        case .all:
            return base
        case .followed:
            return base.filter { item in
                item.inWatchlist
                    || item.inFollowedSegment == true
                    || item.tickers.contains(where: { watchSet.contains($0.uppercased()) })
                    || item.resolvedSegments.contains(where: { segSet.contains($0) })
            }
        case .p0:
            return base.filter { $0.tier == "P0" || $0.resolvedSourceCount >= 2 }
        case .official:
            return base.filter { $0.isOfficialPrimary }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    IceLiquidFilterStrip(
                        items: FlashFilter.allCases,
                        selection: $filter,
                        accent: IcePalette.sky
                    ) { $0.rawValue }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                    if items.isEmpty {
                        IceEmptyStateView(
                            icon: .sparkles,
                            title: "暂无匹配快讯",
                            description: "已聚合官方公告与一线权威财经快讯，下拉可手动同步最新条目。",
                            hue: .sky
                        )
                        .padding(.vertical, 48)
                    } else {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                                FlashItemRow(
                                    item: item,
                                    mode: store.newsLanguageMode,
                                    onSelectTicker: { sym in
                                        dismiss()
                                        store.openStock(sym)
                                    },
                                    onSelectSegment: { seg in
                                        dismiss()
                                        store.openSegment(seg)
                                    },
                                    onOpenBrief: { flash in activeBriefItem = NewsBriefItem(flash: flash) }
                                )
                                if idx < items.count - 1 {
                                    IceHairline(insetLeading: 16)
                                }
                            }
                        }
                    }

                    Text(AppConfig.complianceDisclaimer)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 20)
                }
            }
            .background(Color.white.ignoresSafeArea())
            .scrollIndicators(.hidden)
            .refreshable {
                await store.loadFlashes(forceRefresh: true)
            }
            .navigationTitle("冰脉冲快讯")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        ForEach(NewsLanguageMode.allCases) { m in
                            Button {
                                store.newsLanguageMode = m
                            } label: {
                                if store.newsLanguageMode == m {
                                    Label(m.label, systemImage: "checkmark")
                                } else {
                                    Text(m.label)
                                }
                            }
                        }
                    } label: {
                        Label(store.newsLanguageMode.label, systemImage: "character.book.closed")
                            .font(.footnote.weight(.semibold))
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .sheet(item: $activeBriefItem) { brief in
                FlashBriefSheet(
                    brief: brief,
                    languageMode: $store.newsLanguageMode,
                    quoteProvider: { sym in store.resolvedQuote(for: sym) },
                    onSelectTicker: { sym in
                        dismiss()
                        store.openStock(sym)
                    },
                    onSelectSegment: { seg in
                        dismiss()
                        store.openSegment(seg)
                    }
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(24)
            }
        }
    }
}
