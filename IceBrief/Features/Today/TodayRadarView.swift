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
    @State private var showIceCardShare = false
    @State private var showMoreFlashesInline = false
    @State private var scrubbedHistoryPoint: IceHistoryPointDTO?
    @State private var activeFlashURL: IdentifiableURL?
    @State private var activeBriefItem: NewsBriefItem?

    private var allFlashes: [FlashItemDTO] {
        if !store.flashes.isEmpty { return store.flashes }
        return store.today?.flashes ?? []
    }

    private var importantAlerts: [FlashItemDTO] {
        if let alerts = store.today?.importantAlerts, !alerts.isEmpty { return Array(alerts.prefix(4)) }
        return Array(allFlashes.filter { $0.tier == "P0" || $0.resolvedSourceCount >= 2 }.prefix(4))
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
                LazyVStack(alignment: .leading, spacing: 20) {
                    mastheadHeader

                    if store.todayState.isStale {
                        staleNotice
                    } else if let err = store.todayState.errorMessage, store.today == nil {
                        errorNotice(message: err)
                    }

                    // 1. Frameless 3D Interactive Crystal Stage + Compact Collapsible Trend & 4-Telemetry Card
                    livingIceHeroStage

                    // 2. Crisp Pure-White Cross-Asset Live Tape
                    CrossAssetInstrumentBar(assets: store.today?.crossAssets) { asset in
                        store.openCrossAsset(asset)
                    }

                    // 3. Gen-Z Draggable Layered Catalyst Card Stack + Crisp Live Flash Stream
                    unifiedFlashHubSection

                    // 4. Clean Pure-White Market Structure Snapshot (Options Pulse × AI 8-Layer Thermal)
                    if store.today?.optionRadar != nil || store.today?.iceIndex.aiChainOverlay != nil {
                        marketStructureBentoGrid
                            .padding(.horizontal, 16)
                    }

                    // 5. Daily Reports Magazine Rail (Pure-White Editorial Covers)
                    dailyReportsMagazineRail

                    // 6. Watchlist & Industry Radar (Pure-White Grouped Card)
                    watchlistRadarSection

                    // 7. Premarket Focus (Pure-White Editorial Card)
                    if let focus = store.today?.premarketFocus {
                        premarketFocusSection(focus)
                    }

                    // 8. Poster-Grade Option Activity Radar (Market CP Deviation Card + 3-Col Stock Cards)
                    if let option = store.today?.optionRadar {
                        optionRadarSection(option)
                    }

                    // 9. Public Analyst Ratings Brief
                    if let ratings = store.today?.ratingsBrief, !ratings.items.isEmpty {
                        ratingsBriefSection(ratings)
                    }

                    // 10. Official Macro Calendar & Polymarket Optical Cards
                    let upcomingCalendar = store.today?.macroCalendar ?? []
                    let macro = store.today?.macroPulsePreview ?? []
                    if !macro.isEmpty || !upcomingCalendar.isEmpty {
                        macroPreviewSection(macro, calendar: upcomingCalendar)
                    }

                    Text(store.today?.disclaimer ?? AppConfig.complianceDisclaimer)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                        .lineSpacing(3)
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                        .padding(.bottom, 28)
                }
            }
            .background(IcePalette.canvas.ignoresSafeArea())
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
            .sheet(isPresented: $showIceCardShare) {
                let index = store.today?.iceIndex ?? store.iceLab?.iceIndex
                IceCardShareSheet(
                    snapshot: snapshot,
                    cryoMetrics: index?.cryoMetrics,
                    cracks: store.iceLab?.cracks ?? index?.cracks ?? [],
                    aiLayers: store.explore?.layers ?? [],
                    dateLabel: store.today?.date ?? index?.day ?? "TODAY"
                )
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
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

    // MARK: - Editorial Masthead + Liquid Glass Controls (冰签 / 提醒 / 设置)

    private var mastheadHeader: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("冰块简报")
                    .font(.system(size: 26, weight: .heavy))
                    .tracking(-0.7)
                    .foregroundStyle(IcePalette.ink)

                HStack(spacing: 5) {
                    IceLivePulseDot(color: IceHue.aqua.mark, size: 5.5)
                    Text(store.today?.sessionLabel ?? "公开市场快照 · 同步中")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 6)

            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    Button {
                        showIceCardShare = true
                    } label: {
                        Image(systemName: "sparkles.rectangle.stack")
                            .font(.system(size: 15, weight: .semibold))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(IcePalette.wisteria)
                            .frame(width: 40, height: 40)
                            .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("生成今日冰签分享卡")
                    .accessibilityIdentifier("home_ice_card_share_button")

                    Button {
                        showPushSheet = true
                    } label: {
                        Image(systemName: store.pushRules.enabled ? "bell.badge.fill" : "bell")
                            .font(.system(size: 16, weight: .semibold))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(store.pushRules.enabled ? IcePalette.sky : IcePalette.ink)
                            .symbolEffect(.bounce, value: store.pushRules.enabled)
                            .frame(width: 40, height: 40)
                            .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("推送设置")

                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 16.5, weight: .medium))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(IcePalette.ink)
                            .frame(width: 40, height: 40)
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
        .icePaperCard(cornerRadius: 16, padding: 12)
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
        .icePaperCard(cornerRadius: 16, padding: 12)
        .padding(.horizontal, 16)
    }

    // MARK: - 1. Frameless 3D Crystal Sculpture Stage + Compact Collapsible Trend Card

    private var livingIceHeroStage: some View {
        let index = store.today?.iceIndex ?? store.iceLab?.iceIndex
        let lab = store.iceLab.flatMap { $0.iceIndex.day == index?.day ? $0 : nil }
        let activeCracks = store.iceLab?.cracks ?? index?.cracks ?? []
        let heroAnimated = store.selectedTab == .today && !store.showIceLab
            && !showSettings && !store.showSearch && !showPushSheet && !showFlashSheet
            && !showGlossarySheet && !showIceCardShare && activeFlashURL == nil && activeBriefItem == nil

        return VStack(spacing: 12) {
            MarketIceHero(
                snapshot: snapshot,
                animated: heroAnimated,
                showTitle: false,
                interactiveCrystal: true,
                scrubbedPoint: scrubbedHistoryPoint,
                onOpenDetail: { store.showIceLab = true },
                onOpenGlossary: { showGlossarySheet = true }
            )
            .matchedTransitionSource(id: "living_ice_core", in: zoomNamespace)

            // Compact-first collapsible trend card (does NOT hog half the first screen!)
            MarketTrend(
                history: store.resolvedIceHistory,
                metrics: index?.cryoMetrics ?? lab?.iceIndex.cryoMetrics,
                bed: index?.macroIceBed ?? lab?.macroIceBed ?? lab?.iceIndex.macroIceBed,
                cracks: activeCracks,
                facets: snapshot.facets,
                animated: heroAnimated,
                defaultExpanded: false,
                onScrubPoint: { pt in
                    scrubbedHistoryPoint = pt
                }
            )
        }
        .padding(.horizontal, 16)
        .sensoryFeedback(.impact(flexibility: .solid, intensity: 0.45), trigger: store.showIceLab)
        .task(id: index?.day) {
            if index != nil, store.resolvedIceHistory.isEmpty {
                await store.loadIceLab()
            }
        }
    }

    // MARK: - 3. Gen-Z Draggable Layered Catalyst Deck + Crisp Flash Stream

    private var unifiedFlashHubSection: some View {
        let alerts = importantAlerts
        let items = streamFlashes

        return VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader(
                "重点催化 · 冰脉冲",
                accent: .sky,
                trailingTitle: allFlashes.isEmpty ? "全屏" : "全屏 \(allFlashes.count)"
            ) {
                showFlashSheet = true
            }
            .padding(.horizontal, 16)

            if !alerts.isEmpty {
                GenZCatalystStackView(
                    alerts: alerts,
                    languageMode: store.newsLanguageMode,
                    onOpenBrief: { flash in activeBriefItem = NewsBriefItem(flash: flash) },
                    onSelectTicker: { sym in store.openStock(sym) }
                )
                .padding(.horizontal, 16)
            }

            if items.isEmpty {
                if alerts.isEmpty {
                    Text("market.flashEmpty")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .icePaperCard(cornerRadius: 22, padding: 0)
                        .padding(.horizontal, 16)
                }
            } else {
                let limit = showMoreFlashesInline ? 12 : 5
                let visibleItems = Array(items.prefix(limit))
                VStack(alignment: .leading, spacing: 0) {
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
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color.white)
                        .shadow(color: IcePalette.cardShadow, radius: 12, x: 0, y: 4)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(IcePalette.cardBorder, lineWidth: 0.9)
                )
                .padding(.horizontal, 16)
            }
        }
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

    // MARK: - 4. Crisp Pure-White Market Structure Grid (Options Focus × AI 8-Layer Heat)

    private var marketStructureBentoGrid: some View {
        let option = store.today?.optionRadar
        let aiOverlay = store.today?.iceIndex.aiChainOverlay ?? store.iceLab?.aiChainOverlay
        let topOpt = option?.top.first

        return VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("今日结构速览", accent: .aqua)

            HStack(alignment: .top, spacing: 10) {
                if let option {
                    Button {
                        if let sym = topOpt?.symbol {
                            store.openStock(sym)
                        } else {
                            store.openDailyReport(kind: .option, date: option.date)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 9) {
                            HStack(spacing: 5) {
                                Circle().fill(IceHue.wisteria.iconGradient).frame(width: 7, height: 7)
                                Text("期权焦点")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(IcePalette.inkSecondary)
                                Spacer(minLength: 2)
                                if option.strongCount > 0 {
                                    Text("\(option.strongCount) 强异动")
                                        .font(IceTypography.microMono(9.5))
                                        .foregroundStyle(IcePalette.wisteria)
                                        .padding(.horizontal, 6.5)
                                        .padding(.vertical, 2.5)
                                        .background(IceHue.wisteria.pillFill, in: Capsule(style: .continuous))
                                }
                            }

                            if let topOpt {
                                let surgeMult = effectiveOptionMultiple(topOpt)
                                HStack(alignment: .firstTextBaseline, spacing: 5) {
                                    Text(topOpt.symbol)
                                        .font(.headline.weight(.heavy))
                                        .foregroundStyle(IcePalette.ink)
                                        .lineLimit(1)
                                    if let mult = surgeMult {
                                        Text(String(format: "%.1f×", mult))
                                            .font(IceTypography.metricNum(18))
                                            .monospacedDigit()
                                            .foregroundStyle(IcePalette.wisteria)
                                    }
                                    Spacer(minLength: 0)
                                    if let mult = surgeMult {
                                        OptionSurgeEnergyPips(multiple: mult, hue: .wisteria)
                                    }
                                }

                                let devPct: Double = {
                                    if let cp = topOpt.cp, let base = topOpt.cpBase, base > 0 {
                                        return ((cp - base) / base) * 100.0
                                    }
                                    return Double((topOpt.callSharePct ?? 50) - 50) * 1.4
                                }()
                                OptionCPDeviationBar(deviationPct: devPct, maxScalePct: 50.0, showLabel: false)

                                Text(topOpt.hotSummary ?? topOpt.biasDetail)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .lineLimit(1)
                            } else if let cp = option.marketCp {
                                Text(String(format: "CP %.2f", cp))
                                    .font(IceTypography.metricNum(22))
                                    .monospacedDigit()
                                    .foregroundStyle(IcePalette.wisteria)
                                Text("点击阅读完整期权日报")
                                    .font(.caption2)
                                    .foregroundStyle(IcePalette.inkSecondary)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
                        .icePaperCard(cornerRadius: 22, padding: 14)
                    }
                    .iceCrystallinePress(scale: 0.975)
                }

                if let ai = aiOverlay {
                    let aiHue = IcePalette.hue(forTemperature: ai.temperature)
                    Button {
                        store.activeExploreTab = 0
                        store.selectedTab = .explore
                    } label: {
                        VStack(alignment: .leading, spacing: 9) {
                            HStack(spacing: 5) {
                                Circle().fill(IceHue.aqua.iconGradient).frame(width: 7, height: 7)
                                Text("AI 8层热度")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(IcePalette.inkSecondary)
                                Spacer(minLength: 2)
                                Text(IceFormat.deltaTemperature(ai.spreadVsMarket, decimals: 0))
                                    .font(IceTypography.microMono(9.5))
                                    .foregroundStyle(aiHue.ink)
                                    .padding(.horizontal, 6.5)
                                    .padding(.vertical, 2.5)
                                    .background(aiHue.pillFill, in: Capsule(style: .continuous))
                            }

                            HStack(alignment: .firstTextBaseline, spacing: 5) {
                                Text(IceFormat.temperature(ai.temperature, decimals: 1))
                                    .font(IceTypography.metricNum(22))
                                    .monospacedDigit()
                                    .foregroundStyle(aiHue.ink)
                                Text(ai.band)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .lineLimit(1)
                            }

                            HStack(spacing: 5) {
                                if let hot = ai.hottestLayer ?? ai.hottestSegment {
                                    aiMiniHeatChip(title: hot, warm: true)
                                }
                                if let cold = ai.coldestLayer ?? ai.coldestSegment {
                                    aiMiniHeatChip(title: cold, warm: false)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
                        .icePaperCard(cornerRadius: 22, padding: 14)
                    }
                    .iceCrystallinePress(scale: 0.975)
                }
            }
        }
    }

    private func aiMiniHeatChip(title: String, warm: Bool) -> some View {
        let short: String = {
            switch title {
            case "应用与端侧": return "应用端侧"
            case "服务器与数据中心": return "服务器"
            case "算力租赁与云": return "算力云"
            case "网络与光通信": return "网络与光"
            default: return title.count > 5 ? String(title.prefix(5)) : title
            }
        }()
        let hue: IceHue = warm ? .coral : .sky
        return VStack(alignment: .leading, spacing: 2) {
            Text(warm ? "最热" : "最冷")
                .font(.system(size: 8.5, weight: .bold))
                .foregroundStyle(hue.ink)
            Text(short)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(IcePalette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 5.5)
        .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    // MARK: - 5. Daily Reports Magazine Rail (Pure-White Sculptural Covers)

    private var dailyReportsMagazineRail: some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("今日完整报告", accent: .orchid, trailingTitle: "三色刊物")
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
                                        .font(IceTypography.microMono(10.5))
                                        .foregroundStyle(IcePalette.inkSecondary)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3.5)
                                        .background(IcePalette.subSurface, in: Capsule(style: .continuous))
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
                            .frame(width: 160, alignment: .leading)
                            .icePaperCard(cornerRadius: 22, padding: 14)
                        }
                        .iceCrystallinePress()
                        .iceHorizontalCardScrollTransition()
                        .accessibilityIdentifier("daily_report_card_\(kind.rawValue)")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - 6. Watchlist Radar (Pure-White Card)

    private var watchlistRadarSection: some View {
        let items = store.today?.watchlistRadar ?? []
        return VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader(
                items.isEmpty ? "自选与行业雷达" : "自选与行业雷达 · \(items.count)",
                accent: .sky,
                trailingTitle: "\(store.watchlist.count)股 · \(store.followedSegments.count)行业"
            ) {
                store.selectedTab = .watchlist
            }
            .padding(.horizontal, 16)

            VStack(alignment: .leading, spacing: 0) {
                if items.isEmpty {
                    if store.watchlist.isEmpty {
                        Text("关注标的或产业链环节触发快讯、盘前异动、期权放量或评级变更时，将自动汇总于此。")
                            .font(.footnote)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineSpacing(3)
                            .padding(16)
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
                                .padding(.vertical, 12)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if idx < min(store.watchlist.count, 5) - 1 {
                                IceHairline(insetLeading: 64)
                            }
                        }
                    }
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
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: IcePalette.cardShadow, radius: 12, x: 0, y: 4)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(IcePalette.cardBorder, lineWidth: 0.9)
            )
            .padding(.horizontal, 16)
        }
        .accessibilityIdentifier("watchlist_radar_card")
    }

    // MARK: - 7. Premarket Focus (Pure-White Editorial Card)

    private func premarketFocusSection(_ focus: PremarketFocusDTO) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("盘前焦点 · \(focus.moveCount) 只异动", accent: .coral, trailingTitle: "完整盘前") {
                store.openDailyReport(kind: .premarket, date: focus.date)
            }
            .padding(.horizontal, 16)

            VStack(alignment: .leading, spacing: 12) {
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

                if !focus.summary.isEmpty {
                    Text(focus.summary)
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(3.5)
                        .lineLimit(3)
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
                    }
                    .scrollIndicators(.hidden)
                }

                if !focus.news.isEmpty {
                    IceHairline()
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
                }
            }
            .icePaperCard(cornerRadius: 22, padding: 16)
            .padding(.horizontal, 16)
        }
    }

    // MARK: - 8. Poster-Grade Option Activity Radar (Modeled Directly After Option Pro Report!)

    private func optionRadarSection(_ radar: OptionRadarDTO) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("期权异动雷达", accent: .wisteria, trailingTitle: "完整期权") {
                store.openDailyReport(kind: .option, date: radar.date)
            }
            .padding(.horizontal, 16)

            // Market-wide CP Deviation Card (`.kpis` + `.dev`)
            if radar.marketCp != nil {
                OptionMarketSummaryCard(radar: radar) {
                    store.openDailyReport(kind: .option, date: radar.date)
                }
                .padding(.horizontal, 16)
            }

            if radar.top.isEmpty {
                Text("当前交易日暂无显著期权放量记录")
                    .font(.footnote)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .icePaperCard(cornerRadius: 22, padding: 16)
                    .padding(.horizontal, 16)
            } else {
                VStack(spacing: 10) {
                    ForEach(radar.top.prefix(5)) { item in
                        OptionPosterStockCard(item: item) {
                            store.openStock(item.symbol)
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("today_option_radar_section")
    }

    // MARK: - 9. Public Ratings Brief (Pure-White Card)

    private func ratingsBriefSection(_ ratings: RatingsBriefDTO) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("外资公开评级速览", accent: .indigo, trailingTitle: "完整研报") {
                store.openDailyReport(kind: .research, date: ratings.day)
            }
            .padding(.horizontal, 16)

            VStack(spacing: 0) {
                ForEach(Array(ratings.items.prefix(4).enumerated()), id: \.element.id) { idx, item in
                    RatingBriefRow(item: item) {
                        store.openStock(item.symbol)
                    }
                    if idx < min(ratings.items.count, 4) - 1 {
                        IceHairline(insetLeading: 62)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: IcePalette.cardShadow, radius: 12, x: 0, y: 4)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(IcePalette.cardBorder, lineWidth: 0.9)
            )
            .padding(.horizontal, 16)
        }
    }

    // MARK: - 10. Macro Calendar & Polymarket Optical Cards

    private func macroPreviewSection(_ items: [MacroOddsPreviewDTO], calendar: [OfficialMacroCalendarEventDTO]) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("宏观日程与预测脉冲", accent: .aqua, trailingTitle: "全部宏观") {
                store.activeExploreTab = 1
                store.selectedTab = .explore
            }
            .padding(.horizontal, 16)

            if !calendar.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 9) {
                        ForEach(calendar.prefix(3)) { ev in
                            let hue: IceHue = ev.importance == "P0" ? .crimson : .sky
                            HStack(spacing: 8) {
                                Text(ev.countdownLabel ?? ev.date)
                                    .font(.system(size: 10.5, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(hue.ink)
                                    .padding(.horizontal, 7.5)
                                    .padding(.vertical, 3.5)
                                    .background(hue.pillFill, in: Capsule())
                                VStack(alignment: .leading, spacing: 1.5) {
                                    Text(ev.title)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(IcePalette.ink)
                                        .lineLimit(1)
                                    Text(ev.displayScheduleText)
                                        .font(.system(size: 10))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.inkTertiary)
                                }
                            }
                            .icePaperCard(cornerRadius: 16, padding: 11)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
            }

            if !items.isEmpty {
                VStack(spacing: 11) {
                    ForEach(items.prefix(3)) { ev in
                        PolymarketOpticalCard(
                            model: PolymarketCardModel(preview: ev),
                            compact: true
                        ) {
                            if let raw = ev.url, let u = URL(string: raw) {
                                activeFlashURL = IdentifiableURL(u)
                            } else {
                                store.activeExploreTab = 1
                                store.selectedTab = .explore
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }
}

// MARK: - V10 Gen-Z Draggable Layered Catalyst Card Stack (真实左右划卡切层 + 景深堆叠)

private struct GenZCatalystStackView: View {
    let alerts: [FlashItemDTO]
    let languageMode: NewsLanguageMode
    let onOpenBrief: (FlashItemDTO) -> Void
    let onSelectTicker: (String) -> Void

    @State private var activeIndex: Int = 0
    @State private var dragOffsetX: CGFloat = 0
    @State private var userPausedAutoAdvance = false
    @State private var flickHapticToken = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var cards: [FlashItemDTO] {
        Array(alerts.prefix(4))
    }

    private func cardHue(for item: FlashItemDTO, index: Int) -> IceHue {
        if item.tier == "P0" || item.resolvedSourceCount >= 3 { return .coral }
        switch index % 3 {
        case 0: return .coral
        case 1: return .sky
        default: return .wisteria
        }
    }

    private func advance(by delta: Int) {
        guard cards.count > 1 else { return }
        let count = cards.count
        withAnimation(reduceMotion ? nil : .spring(duration: 0.34, bounce: 0.16)) {
            activeIndex = (activeIndex + delta + count) % count
            dragOffsetX = 0
        }
        flickHapticToken += 1
    }

    var body: some View {
        let count = cards.count
        let safeCurrent = count > 0 ? (activeIndex % count) : 0
        let visibleLayers = min(count, 3)

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                IceGlyph(.sparkles, hue: .coral, container: .bare(15))
                Text("每日重点催化")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                IceLivePulseDot(color: IceHue.coral.mark, size: 5)
                Spacer()
                if count > 1 {
                    HStack(spacing: 6) {
                        Button {
                            userPausedAutoAdvance = true
                            advance(by: -1)
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(IcePalette.inkSecondary)
                                .frame(width: 24, height: 24)
                                .background(Color.white, in: Circle())
                                .overlay(Circle().strokeBorder(IcePalette.cardBorder, lineWidth: 0.7))
                        }
                        .buttonStyle(.plain)

                        Text("\(safeCurrent + 1)/\(count)")
                            .font(IceTypography.microMono(10.5))
                            .foregroundStyle(IcePalette.inkSecondary)
                            .frame(minWidth: 26)

                        Button {
                            userPausedAutoAdvance = true
                            advance(by: 1)
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(IcePalette.inkSecondary)
                                .frame(width: 24, height: 24)
                                .background(Color.white, in: Circle())
                                .overlay(Circle().strokeBorder(IcePalette.cardBorder, lineWidth: 0.7))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Layered 3D depth card stack
            ZStack(alignment: .top) {
                ForEach((0..<visibleLayers).reversed(), id: \.self) { depth in
                    let idx = (safeCurrent + depth) % count
                    let item = cards[idx]
                    let isFront = depth == 0
                    let swipeProgress = min(1.0, abs(dragOffsetX) / 140.0)
                    let scale = isFront
                        ? 1.0
                        : (1.0 - CGFloat(depth) * 0.042 + swipeProgress * 0.032)
                    let yShift = isFront
                        ? 0.0
                        : (CGFloat(depth) * 10.5 - swipeProgress * 6.0)
                    let opacity = isFront ? 1.0 : (depth == 1 ? 0.92 : 0.76)

                    stackCard(item, index: idx, isFront: isFront)
                        .scaleEffect(scale)
                        .offset(x: isFront ? dragOffsetX : 0, y: yShift)
                        .rotationEffect(.degrees(isFront ? Double(dragOffsetX / 26.0) : 0))
                        .opacity(opacity)
                        .zIndex(Double(visibleLayers - depth))
                        .allowsHitTesting(isFront)
                        .gesture(
                            isFront && count > 1
                                ? DragGesture(minimumDistance: 14)
                                    .onChanged { val in
                                        guard abs(val.translation.width) > abs(val.translation.height) else { return }
                                        userPausedAutoAdvance = true
                                        dragOffsetX = val.translation.width
                                    }
                                    .onEnded { val in
                                        let dx = val.translation.width
                                        let vx = val.predictedEndTranslation.width
                                        if dx < -64 || vx < -160 {
                                            advance(by: 1)
                                        } else if dx > 64 || vx > 160 {
                                            advance(by: -1)
                                        } else {
                                            withAnimation(reduceMotion ? nil : IceSpring.crisp) {
                                                dragOffsetX = 0
                                            }
                                        }
                                    }
                                : nil
                        )
                }
            }
            .padding(.bottom, count > 1 ? CGFloat(min(count - 1, 2)) * 10.5 : 0)
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.45), trigger: flickHapticToken)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("today_important_alerts_card")
        .task(id: cards.map(\.id)) {
            guard cards.count > 1, !reduceMotion, !IceSpring.forceStaticMotion else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(6.5))
                guard !Task.isCancelled, !userPausedAutoAdvance else { continue }
                await MainActor.run {
                    withAnimation(.spring(duration: 0.42, bounce: 0.14)) {
                        activeIndex = (activeIndex + 1) % max(1, cards.count)
                    }
                }
            }
        }
    }

    private func stackCard(_ item: FlashItemDTO, index: Int, isFront: Bool) -> some View {
        let hue = cardHue(for: item, index: index)
        let isEng = item.isEnglishSource
        let headline = (languageMode == .original || !isEng)
            ? item.headline
            : (item.headlineZh ?? item.headline)
        let previewLine = item.listPreviewLine(mode: languageMode)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text(item.resolvedSourceCount >= 2 ? "\(item.resolvedSourceCount) 源共振" : "P0 焦点")
                    .font(IceTypography.microMono(10))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8.5)
                    .padding(.vertical, 3.5)
                    .background(hue.solidPillGradient, in: Capsule(style: .continuous))

                if item.isUpdatedEvent {
                    Text("已更新")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(IcePalette.aqua)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(IceHue.aqua.pillFill, in: Capsule(style: .continuous))
                }

                Text(item.source)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Text(compactRelativeTime(item.timeLabel))
                    .font(IceTypography.microMono(10, weight: .semibold))
                    .foregroundStyle(IcePalette.inkTertiary)
            }

            Button {
                onOpenBrief(item)
            } label: {
                VStack(alignment: .leading, spacing: 5.5) {
                    Text(headline)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)

                    if let previewLine, !previewLine.isEmpty {
                        Text(previewLine)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .multilineTextAlignment(.leading)
                            .lineSpacing(2.5)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            HStack(spacing: 6) {
                ForEach(item.tickers.prefix(3), id: \.self) { sym in
                    Button {
                        onSelectTicker(sym)
                    } label: {
                        Text("$\(sym)")
                            .font(IceTypography.microMono(10.5))
                            .foregroundStyle(hue.ink)
                            .padding(.horizontal, 8.5)
                            .padding(.vertical, 4)
                            .background(hue.pillFill, in: Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                if let seg = item.resolvedSegments.first {
                    Text("#\(seg)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Button {
                    onOpenBrief(item)
                } label: {
                    HStack(spacing: 3) {
                        Text("速览")
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(hue.ink)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white)
                .shadow(color: IcePalette.cardShadow.opacity(isFront ? 1.25 : 0.7), radius: isFront ? 16 : 8, x: 0, y: isFront ? 6 : 3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(IcePalette.cardBorder, lineWidth: 0.95)
        )
    }
}

// MARK: - Crisp Pure-White Cross-Asset Carousel Cards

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
                                HStack(spacing: 4.5) {
                                    Circle()
                                        .fill(hue.iconGradient)
                                        .frame(width: 6, height: 6)
                                    Text(shortName(asset))
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(IcePalette.inkSecondary)
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 8.5, weight: .bold))
                                        .foregroundStyle(IcePalette.inkTertiary.opacity(0.6))
                                }

                                Text(asset.displayValue)
                                    .font(IceTypography.metricNum(17))
                                    .monospacedDigit()
                                    .tracking(-0.4)
                                    .foregroundStyle(IcePalette.ink)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)

                                CrossAssetOpticalWave(tone: asset.tone, changePct: asset.changePct)

                                Text(asset.deltaText)
                                    .font(IceTypography.microMono(10.5))
                                    .foregroundStyle(hue.ink)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2.5)
                                    .background(hue.pillFill, in: Capsule(style: .continuous))
                                    .lineLimit(1)
                            }
                            .frame(width: 110, alignment: .leading)
                            .icePaperCard(cornerRadius: 18, padding: 12)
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

// MARK: - Shared Brokerage Quote Trailing Pill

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

private struct RatingBriefRow: View {
    let item: RatingBriefItemDTO
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 12) {
                StockLogoView(symbol: item.symbol, size: 34)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .top, spacing: 6) {
                        VStack(alignment: .leading, spacing: 3) {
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
                            }
                            if !item.segment.isEmpty {
                                Text(item.segment)
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(IcePalette.inkTertiary)
                            }
                        }
                        Spacer(minLength: 4)
                        if let tpNew = item.tpNew {
                            RatingTargetShiftChip(
                                tpOld: item.tpOld,
                                tpNew: tpNew,
                                currency: item.currency
                            )
                        }
                    }
                    Text(item.view)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(2)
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
                                    .frame(minHeight: 34)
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

private func effectiveOptionMultiple(_ item: OptionRadarItemDTO) -> Double? {
    let candidates = [item.volumeX, item.premiumX].compactMap { $0 }.filter { $0.isFinite && $0 > 0 }
    return candidates.max()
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
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(IcePalette.cardBorder, lineWidth: 0.9))
                        .padding(.horizontal, 16)
                    }

                    Text(AppConfig.complianceDisclaimer)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 20)
                }
            }
            .background(IcePalette.canvas.ignoresSafeArea())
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
