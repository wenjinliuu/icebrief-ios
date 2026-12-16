import SwiftUI

enum FlashFilter: String, CaseIterable, Identifiable, Hashable {
    case all = "全部"
    case followed = "自选与行业"
    case p0 = "重要 P0"
    case official = "官方源"
    case macro = "宏观与监管"

    var id: String { rawValue }

    var scope: String {
        switch self {
        case .all: return "all"
        case .followed: return "followed"
        case .p0: return "p0"
        case .official: return "official"
        case .macro: return "macro"
        }
    }

    var label: String {
        switch self {
        case .all: return String(localized: "All")
        case .followed: return String(localized: "Following")
        case .p0: return String(localized: "Priority P0")
        case .official: return String(localized: "Official")
        case .macro: return String(localized: "Economy & policy")
        }
    }

    func apply(to items: [FlashItemDTO], watch: [String], segments: [String]) -> [FlashItemDTO] {
        switch self {
        case .all: return items
        case .followed:
            let symbols = Set(watch.map { $0.uppercased() })
            let followed = Set(segments)
            return items.filter { item in
                item.inWatchlist || item.inFollowedSegment == true
                    || item.tickers.contains { symbols.contains($0.uppercased()) }
                    || !followed.isDisjoint(with: item.resolvedSegments)
            }
        case .p0: return items.filter { $0.tier == "P0" }
        case .official: return items.filter(\.isOfficialPrimary)
        case .macro: return items.filter { $0.sourceKind == "macro" }
        }
    }
}

struct TodayRadarView: View {
    @Bindable var store: AppStore
    let zoomNamespace: Namespace.ID

    @State private var showPushSheet = false
    @State private var flashFilter: FlashFilter = .all
    @State private var showFlashSheet = false
    @State private var activeFlashURL: IdentifiableURL?

    private var allFlashes: [FlashItemDTO] {
        store.currentFlashes
    }

    private var importantAlerts: [FlashItemDTO] {
        if let alerts = store.today?.importantAlerts { return Array(alerts.prefix(3)) }
        return Array(allFlashes.filter { $0.tier == "P0" || $0.resolvedSourceCount >= 2 }.prefix(3))
    }

    private var streamFlashes: [FlashItemDTO] {
        guard flashFilter == .all else { return filteredFlashes }
        let pinnedIDs = Set(importantAlerts.map(\.id))
        let deduped = filteredFlashes.filter { !pinnedIDs.contains($0.id) }
        return deduped.isEmpty ? filteredFlashes : deduped
    }

    private var filteredFlashes: [FlashItemDTO] {
        flashFilter.apply(to: allFlashes, watch: store.watchlist, segments: store.followedSegments)
    }

    private var snapshot: IceIndexSnapshot {
        store.currentIceSnapshot
    }

    private var cryo: CryoMetricsDTO? {
        store.today?.iceIndex.cryoMetrics ?? store.iceLab?.iceIndex.cryoMetrics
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
                    } else if let err = store.todayState.errorMessage, store.today == nil {
                        errorNotice(message: err)
                    }

                    // 1. 纯白无框活体冰核主舞台
                    livingIceHeroStage

                    IceHairline()

                    // 2. 纯白无框横向 6 项跨资产刻度带
                    CrossAssetInstrumentBar(assets: store.today?.crossAssets)

                    // 3. 重点催化 + 冰脉冲实时快讯一体化板块（上固定高优催化，下可上下滚动实时快讯）
                    IceSectionBand()
                    unifiedFlashHubSection

                    // 4. 今日完整报告（横向精排封面）
                    IceSectionBand()
                    dailyReportsMagazineRail

                    // 5. 自选与行业联动
                    IceSectionBand()
                    watchlistRadarSection

                    // 6. 盘前焦点
                    if let focus = store.today?.premarketFocus {
                        IceSectionBand()
                        premarketFocusSection(focus)
                    }

                    // 7. 期权异动雷达
                    if let option = store.today?.optionRadar {
                        IceSectionBand()
                        optionRadarSection(option)
                    }

                    // 8. 外资公开评级速览
                    if let ratings = store.today?.ratingsBrief, !ratings.items.isEmpty {
                        IceSectionBand()
                        ratingsBriefSection(ratings)
                    }

                    // 9. 官方宏观日程与预测脉冲预览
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
                        .padding(.vertical, 20)
                }
            }
            .background(Color.white.ignoresSafeArea())
            .scrollIndicators(.hidden)
            .refreshable {
                await store.loadToday(forceRefresh: true)
                await store.loadFlashes(forceRefresh: true)
                await store.loadReports(forceRefresh: true)
            }
            .navigationDestination(for: StockRoute.self) { route in
                StockHubView(symbol: route.symbol, store: store)
            }
            .task {
                if store.today == nil { await store.loadToday() }
                await store.loadFlashes()
                if store.dailyReports.isEmpty { await store.loadReports() }
            }
            .toolbarVisibility(.hidden, for: .navigationBar)
            .sheet(isPresented: $showPushSheet) {
                PushQuickSheet(store: store)
                    .presentationDetents([.medium])
                    .presentationCornerRadius(24)
            }
            .sheet(isPresented: $showFlashSheet) {
                FlashFeedSheet(store: store, initialFilter: flashFilter)
                    .presentationCornerRadius(24)
            }
            .sheet(item: $activeFlashURL) { item in
                SafariSheetView(url: item.url)
                    .ignoresSafeArea()
            }
        }
    }

    // MARK: - Editorial Masthead + Floating Liquid Glass Search & Push

    private var mastheadHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("冰块简报")
                    .font(.system(size: 27, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(IcePalette.ink)

                HStack(spacing: 6) {
                    IceLivePulseDot(color: IcePalette.thermalColor(for: snapshot.compositeTemperature), size: 6)
                    Text(store.today?.sessionLabel ?? "公开市场快照 · 同步中")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            // 右上角悬浮 Liquid Glass 搜索 + 提醒圆钮
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    IceFloatingSearchButton {
                        store.showSearch = true
                    }

                    Button {
                        showPushSheet = true
                    } label: {
                        Image(systemName: store.pushRules.enabled ? "bell.badge.fill" : "bell")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(store.pushRules.enabled ? IcePalette.sky : IcePalette.ink)
                            .symbolEffect(.bounce, value: store.pushRules.enabled)
                            .frame(width: 38, height: 38)
                            .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("推送设置")
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(Color.white)
    }

    // MARK: - Subtle Status Notices

    private var staleNotice: some View {
        HStack(spacing: 8) {
            Image(systemName: "icloud.slash")
                .font(.footnote)
                .foregroundStyle(IcePalette.amber)
            Text("离线缓存快照，下拉同步最新公开数据")
                .font(.footnote)
                .foregroundStyle(IcePalette.ink)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(IcePalette.amber.opacity(0.08))
    }

    private func errorNotice(message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "wifi.exclamationmark")
                .foregroundStyle(IcePalette.coral)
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
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(IcePalette.coral.opacity(0.08))
    }

    // MARK: - 1. Frameless Pure-White Living Ice Core Stage

    private var livingIceHeroStage: some View {
        let crackCount = store.today?.iceIndex.cracks.count ?? snapshot.cracks.count
        let thermalProgress = snapshot.compositeTemperature / IceIndexCalculator.maxTemperature
        let tempColor = IcePalette.thermalColor(for: snapshot.compositeTemperature)
        let depth = cryo?.iceDepth ?? 74
        let crackIdx = cryo?.crackIndex ?? 0

        return Button {
            store.showIceLab = true
        } label: {
            VStack(alignment: .leading, spacing: 15) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Text("今日冰度")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(IcePalette.sky)
                            Text("·")
                                .foregroundStyle(IcePalette.inkTertiary)
                            Text("90日 P\(snapshot.percentile90d)")
                                .font(.footnote.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkSecondary)
                        }

                        Text(IceFormat.temperature(snapshot.compositeTemperature, decimals: 1))
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .tracking(-1.4)
                            .foregroundStyle(IcePalette.ink)
                            .contentTransition(.numericText(value: snapshot.compositeTemperature))

                        HStack(spacing: 6) {
                            IcePillBadge(snapshot.band.rawValue, color: tempColor)
                            if crackCount > 0 {
                                IcePillBadge("\(crackCount) 处冰裂", color: IcePalette.amber)
                            }
                        }
                    }

                    Spacer(minLength: 4)

                    LivingIceCoreView(
                        temperature: snapshot.compositeTemperature,
                        iceDepth: depth,
                        crackCount: crackCount,
                        crackIndex: crackIdx,
                        size: 108,
                        animated: true
                    )
                }

                if let cryo {
                    HStack(spacing: 14) {
                        cryoInlineStat("冰厚", "\(cryo.iceDepth)")
                        cryoInlineStat("冰裂", String(format: "%.1f°", cryo.crackIndex))
                        cryoInlineStat("AI 核", "\(cryo.coreConcentrationPct)%")
                        Spacer()
                        HStack(spacing: 3) {
                            Text("冰度全景")
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(IcePalette.sky)
                    }
                }

                VStack(spacing: 5) {
                    IceThermalTrackView(progress: thermalProgress, thumbColor: tempColor)
                    HStack {
                        Text("0° 极寒")
                        Spacer()
                        Text("9°")
                        Spacer()
                        Text("16° 微融")
                        Spacer()
                        Text("25°")
                        Spacer()
                        Text("35° 沸腾")
                    }
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.inkTertiary)
                }

                // 6 维宽槽瑞士网格（直铺纯白）
                let columns = Array(repeating: GridItem(.flexible(), spacing: 18), count: 3)
                LazyVGrid(columns: columns, spacing: 11) {
                    ForEach(snapshot.facets) { facet in
                        let c = IcePalette.thermalColor(for: facet.temperature)
                        HStack(spacing: 4.5) {
                            Circle()
                                .fill(c)
                                .frame(width: 5, height: 5)
                            Text(facet.kind.rawValue)
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.9)
                            Spacer(minLength: 4)
                            Text("\(Int(facet.temperature.rounded()))°")
                                .font(.footnote.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.ink)
                                .contentTransition(.numericText(value: facet.temperature))
                        }
                    }
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white)
            .matchedTransitionSource(id: "living_ice_core", in: zoomNamespace)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(flexibility: .solid, intensity: 0.45), trigger: store.showIceLab)
        .accessibilityIdentifier("ice_index_card")
    }

    private func cryoInlineStat(_ label: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(IcePalette.inkTertiary)
            Text(value)
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(IcePalette.ink)
        }
    }

    // MARK: - 3. Unified Pinned Catalysts + Scrollable Live Flash Stream

    private var unifiedFlashHubSection: some View {
        let alerts = flashFilter == .all ? importantAlerts : []
        let items = streamFlashes

        return VStack(alignment: .leading, spacing: 0) {
            IceSectionHeader(
                "重点催化 · 冰脉冲",
                trailingTitle: allFlashes.isEmpty ? "全屏" : "全屏 \(allFlashes.count)"
            ) {
                showFlashSheet = true
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 10)

            if store.flashesState.isStale {
                Text("Showing saved headlines. Pull to refresh.")
                    .font(.caption)
                    .foregroundStyle(IcePalette.amber)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
            }

            // 上半区：固定高优重点催化（按时效衰减轮排）
            if !alerts.isEmpty {
                pinnedAlertsBlock(alerts)
                IceHairline()
            }

            // 筛选条
            IceLiquidFilterStrip(
                items: FlashFilter.allCases,
                selection: $flashFilter,
                accent: IcePalette.ink
            ) { $0.label }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 8)

            // 下半区：支持上下滑动的实时快讯流（自动剔除已在上方置顶的条目）
            if items.isEmpty {
                Text(flashEmptyMessage)
                    .font(.footnote)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineSpacing(3)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 18)
            } else {
                let visibleItems = Array(items.prefix(24))
                let useBoundedScroll = visibleItems.count >= 4

                Group {
                    if useBoundedScroll {
                        ScrollView(.vertical) {
                            flashRowsStack(visibleItems)
                        }
                        .frame(height: 316)
                        .scrollIndicators(.visible)
                    } else {
                        flashRowsStack(visibleItems)
                    }
                }

                if items.count > 4 {
                    IceHairline()
                    HStack {
                        Text("上下滑动浏览实时快讯 · 共 \(items.count) 条")
                            .font(.caption2)
                            .foregroundStyle(IcePalette.inkTertiary)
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
                    .padding(.vertical, 9)
                }
            }
        }
        .padding(.bottom, 4)
        .background(Color.white)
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
                    onOpenURL: { url in activeFlashURL = IdentifiableURL(url) }
                )
                if idx < visibleItems.count - 1 {
                    IceHairline(insetLeading: 16)
                }
            }
        }
    }

    private func pinnedAlertsBlock(_ alerts: [FlashItemDTO]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                IceLivePulseDot(color: IcePalette.coral, size: 6)
                Text("每日重点催化")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(IcePalette.coral)
                Text("时效轮排")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(IcePalette.inkTertiary)
                Spacer()
                Button {
                    flashFilter = .p0
                } label: {
                    Text("仅看 P0")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.sky)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 4)

            ForEach(Array(alerts.prefix(3).enumerated()), id: \.element.id) { idx, item in
                let copy = item.presentation(mode: store.newsLanguageMode)
                let headline = copy.headline
                let summaryLine = copy.summary
                let subline = copy.originalHeadline

                Button {
                    if let raw = item.url, let u = URL(string: raw) {
                        activeFlashURL = IdentifiableURL(u)
                    } else if let firstSym = item.tickers.first {
                        store.openStock(firstSym)
                    } else if let firstSeg = item.resolvedSegments.first {
                        store.openSegment(firstSeg)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(item.resolvedSourceCount >= 2 ? "\(item.resolvedSourceCount) 源共振" : item.tier)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(IcePalette.coral)
                            Text(item.source)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(1)
                            if let seg = item.resolvedSegments.first {
                                Text("· \(seg)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(IcePalette.indigo)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            Text(item.publicationTime)
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                        Text(headline)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(IcePalette.ink)
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                        if let summaryLine {
                            Text(summaryLine)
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
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if idx < min(alerts.count, 3) - 1 {
                    IceHairline(insetLeading: 16)
                }
            }
        }
        .padding(.bottom, 2)
        .background(IcePalette.coral.opacity(0.035))
        .accessibilityIdentifier("today_important_alerts_card")
    }

    // MARK: - 4. Daily Reports Magazine Rail

    private var dailyReportsMagazineRail: some View {
        VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader("今日完整报告", trailingTitle: "原版精排")
                .padding(.horizontal, 16)

            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(DailyReportKind.allCases) { kind in
                        let ch = reportChannels.first(where: { $0.kind == kind.rawValue })
                        let accent = IcePalette.accentColor(kind.rawValue)
                        Button {
                            store.openDailyReport(kind: kind, date: ch?.latestDate)
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Image(systemName: kind.systemImage)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(accent)
                                        .frame(width: 28, height: 28)
                                        .background(accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    Spacer()
                                    Text(ch?.latestDate.map { String($0.suffix(5)) } ?? "最新")
                                        .font(.caption.weight(.medium))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.inkTertiary)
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
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(accent)
                                    Spacer()
                                    Image(systemName: "arrow.up.right")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(accent)
                                }
                            }
                            .padding(14)
                            .frame(width: 162, alignment: .leading)
                            .background(IcePalette.subSurface.opacity(0.65), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(IcePalette.hairline, lineWidth: 0.75)
                            )
                        }
                        .iceCrystallinePress()
                        .iceHorizontalCardScrollTransition()
                        .accessibilityIdentifier("daily_report_card_\(kind.rawValue)")
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.vertical, 16)
        .background(Color.white)
    }

    // MARK: - 5. Watchlist Radar (Frameless Pure-White List)

    private var watchlistRadarSection: some View {
        let items = store.today?.watchlistRadar ?? []
        return VStack(alignment: .leading, spacing: 0) {
            IceSectionHeader(
                items.isEmpty ? "自选与行业雷达" : "自选与行业雷达 · \(items.count)",
                trailingTitle: "\(store.watchlist.count)股 · \(store.followedSegments.count)行业"
            ) {
                store.selectedTab = .watchlist
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 8)

            if items.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("关注标的或产业链环节触发快讯、盘前异动、期权放量或评级变更时，将自动汇总于此。")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(3)
                        .padding(.horizontal, 16)

                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(store.watchlist.prefix(6), id: \.self) { sym in
                                Button {
                                    store.openStock(sym)
                                } label: {
                                    HStack(spacing: 6) {
                                        StockLogoView(symbol: sym, size: 22)
                                        Text(sym)
                                            .font(.footnote.weight(.bold))
                                            .foregroundStyle(IcePalette.ink)
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .iceSubTile(cornerRadius: 10)
                                }
                                .iceCrystallinePress()
                            }
                            ForEach(store.followedSegments.prefix(4), id: \.self) { seg in
                                Button {
                                    store.openSegment(seg)
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "star.fill")
                                            .font(.system(size: 10))
                                            .foregroundStyle(IcePalette.amber)
                                        Text(seg)
                                            .font(.footnote.weight(.semibold))
                                            .foregroundStyle(IcePalette.ink)
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .iceSubTile(cornerRadius: 10)
                                }
                                .iceCrystallinePress()
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .scrollIndicators(.hidden)
                }
                .padding(.bottom, 16)
            } else {
                ForEach(Array(items.prefix(6).enumerated()), id: \.element.id) { idx, item in
                    WatchlistRadarRow(item: item) {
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
        .background(Color.white)
        .accessibilityIdentifier("watchlist_radar_card")
    }

    private var flashEmptyMessage: String {
        switch flashFilter {
        case .followed:
            return "近期自选股与关注行业暂无新触发事件，可在「探索」页点亮更多 AI 产业链环节。"
        case .p0:
            return "近期暂无 P0 级事件，切回「全部」可查看常规官方与财经要闻。"
        case .official:
            return String(localized: "No recent SEC filings or government releases.")
        case .macro:
            return String(localized: "No recent economic or regulatory releases.")
        case .all:
            return "一手官方公告与多源聚簇流正在同步中，下拉可刷新。"
        }
    }

    // MARK: - 7. Premarket Focus

    private func premarketFocusSection(_ focus: PremarketFocusDTO) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader("盘前焦点 · \(focus.moveCount) 只异动", trailingTitle: "完整盘前") {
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
                    IcePillBadge(focus.mood, color: IcePalette.amber)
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
                                .iceSubTile(cornerRadius: 10)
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
                                .fill(IcePalette.amber)
                                .frame(width: 4.5, height: 4.5)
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
        .background(Color.white)
    }

    // MARK: - 8. Option Activity Radar

    private func optionRadarSection(_ radar: OptionRadarDTO) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            IceSectionHeader("期权异动雷达", trailingTitle: "完整期权") {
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
        .padding(.bottom, 6)
        .background(Color.white)
    }

    // MARK: - 9. Public Ratings Brief

    private func ratingsBriefSection(_ ratings: RatingsBriefDTO) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            IceSectionHeader("外资公开评级速览", trailingTitle: "完整研报") {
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
        .padding(.bottom, 6)
        .background(Color.white)
    }

    // MARK: - 9. Macro Calendar & Polymarket Preview

    private func macroPreviewSection(_ items: [MacroOddsPreviewDTO], calendar: [OfficialMacroCalendarEventDTO]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            IceSectionHeader("宏观日程与预测脉冲", trailingTitle: "全部宏观") {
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
                            HStack(spacing: 7) {
                                Text(ev.countdownLabel ?? ev.date)
                                    .font(.system(size: 10.5, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(ev.importance == "P0" ? IcePalette.coral : IcePalette.sky)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background((ev.importance == "P0" ? IcePalette.coral : IcePalette.sky).opacity(0.10), in: Capsule())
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
                            .padding(.vertical, 7)
                            .iceSubTile(cornerRadius: 10)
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

                        IceProgressBar(progress: prob, color: IcePalette.sky, height: 5)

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
        .padding(.bottom, 6)
        .background(Color.white)
    }
}

// MARK: - Frameless Swiss Tabular Cross-Asset Strip (6 Assets Horizontal Scroll)

private struct CrossAssetInstrumentBar: View, Equatable {
    let assets: [CrossAssetDTO]?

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

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    let list = Array(resolvedAssets.prefix(6))
                    ForEach(Array(list.enumerated()), id: \.element.id) { idx, asset in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(shortName(asset))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(IcePalette.inkTertiary)
                                .lineLimit(1)
                            Text(asset.displayValue)
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.76)
                            Text(asset.deltaText)
                                .font(.system(size: 11, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.toneColor(asset.tone))
                                .lineLimit(1)
                        }
                        .frame(width: 96, alignment: .leading)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 13)

                        if idx < list.count - 1 {
                            Rectangle()
                                .fill(IcePalette.hairline)
                                .frame(width: 0.5, height: 34)
                        }
                    }
                }
                .padding(.horizontal, 5)
            }
            .scrollIndicators(.hidden)
            .background(Color.white)

            Text("公开延迟参考快照 · 左右滑动查看 6 项跨资产 · 非实时交易所报价")
                .font(.system(size: 10.5))
                .foregroundStyle(IcePalette.inkTertiary)
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
        }
        .background(Color.white)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cross_asset_strip")
    }
}

// MARK: - Editorial Pure-White Row Components

private struct WatchlistRadarRow: View {
    let item: WatchlistRadarItemDTO
    let onTap: () -> Void

    private var isSegmentRow: Bool {
        item.matchKind == "followed_segment" || item.matchKind == "chain_ripple"
    }

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 12) {
                if isSegmentRow {
                    let accent = item.matchKind == "chain_ripple" ? IcePalette.amber : IcePalette.indigo
                    Image(systemName: item.matchKind == "chain_ripple" ? "arrow.triangle.branch" : "square.stack.3d.up.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(accent)
                        .frame(width: 36, height: 36)
                        .background(accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                } else {
                    StockLogoView(symbol: item.symbol, size: 36, accentTone: item.tone)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.headline)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(IcePalette.ink)
                        .lineLimit(1)
                    Text(item.detail)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 6)

                VStack(alignment: .trailing, spacing: 4) {
                    IcePillBadge(
                        item.badge,
                        color: isSegmentRow
                            ? (item.matchKind == "chain_ripple" ? IcePalette.amber : IcePalette.indigo)
                            : IcePalette.toneColor(item.tone)
                    )
                    if !item.timestampLabel.isEmpty {
                        Text(item.timestampLabel.count > 10 ? String(item.timestampLabel.prefix(10)) : item.timestampLabel)
                            .font(.system(size: 11))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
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
                    Toggle("开启自选雷达提醒", isOn: $store.pushRules.enabled)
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
    let onOpenURL: (URL) -> Void

    private var badgeColor: Color {
        if item.tier == "P0" { return IcePalette.coral }
        switch item.sourceKind {
        case "sec": return IcePalette.indigo
        case "macro": return IcePalette.amber
        case "pulse": return IcePalette.wisteria
        case "media": return IcePalette.aqua
        default: return IcePalette.sky
        }
    }

    private var badgeTitle: String {
        if item.tier == "P0" { return "P0 · \(item.sourceKindLabel)" }
        return item.sourceKindLabel
    }

    var body: some View {
        let copy = item.presentation(mode: mode)
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                IcePillBadge(badgeTitle, color: badgeColor)
                if item.resolvedSourceCount >= 2 {
                    IcePillBadge("\(item.resolvedSourceCount) 源共振", color: IcePalette.amber)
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
                if !item.publishedAt.isEmpty || !item.timeLabel.isEmpty {
                    Text(item.publicationTime)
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
                    onOpenURL(u)
                }
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(copy.headline)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(IcePalette.ink)
                        .multilineTextAlignment(.leading)
                        .lineLimit(3)

                    if let primarySummary = copy.summary {
                        Text(primarySummary)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .multilineTextAlignment(.leading)
                            .lineSpacing(2)
                            .lineLimit(2)
                    }

                    if let secondaryHeadline = copy.originalHeadline {
                        Text(secondaryHeadline)
                            .font(.caption2)
                            .foregroundStyle(IcePalette.inkTertiary)
                            .multilineTextAlignment(.leading)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .disabled(item.url == nil)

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
                                    .background(IcePalette.glacier, in: Capsule(style: .continuous))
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
                                    .background(IcePalette.indigo.opacity(0.08), in: Capsule(style: .continuous))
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

private struct FlashFeedSheet: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var filter: FlashFilter
    @State private var scopedItems: [FlashItemDTO]?
    @State private var scopedStale = false
    @State private var requestID = UUID()

    init(store: AppStore, initialFilter: FlashFilter) {
        self.store = store
        _filter = State(initialValue: initialFilter)
    }

    private func refresh(force: Bool = false) async {
        let id = UUID()
        requestID = id
        if filter == .all {
            await store.loadFlashes(forceRefresh: force)
            return
        }
        do {
            let response = try await store.api.fetchFlashes(
                watch: store.watchlist, segments: store.followedSegments,
                scope: filter.scope, forceRefresh: force
            )
            guard id == requestID, !Task.isCancelled else { return }
            scopedItems = response.value.items
            scopedStale = response.isStale
        } catch {
            guard id == requestID, !Task.isCancelled else { return }
            scopedStale = true
        }
    }

    @State private var activeURL: IdentifiableURL?

    private var items: [FlashItemDTO] {
        let base = store.currentFlashes
        return filter.apply(to: scopedItems ?? base, watch: store.watchlist, segments: store.followedSegments)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    IceLiquidFilterStrip(
                        items: FlashFilter.allCases,
                        selection: $filter,
                        accent: IcePalette.ink
                    ) { $0.label }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)

                    IceHairline()

                    if (filter == .all ? store.flashesState.isStale : scopedStale) {
                        Text("Showing saved headlines. Pull to refresh.")
                            .font(.caption)
                            .foregroundStyle(IcePalette.amber)
                            .padding(16)
                    }
                    if items.isEmpty {
                        ContentUnavailableView(
                            "暂无匹配快讯",
                            systemImage: "bolt.horizontal.circle",
                            description: Text("Pull to refresh or try a different filter.")
                        )
                        .padding(.vertical, 40)
                    } else {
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
                                onOpenURL: { url in activeURL = IdentifiableURL(url) }
                            )
                            if idx < items.count - 1 {
                                IceHairline(insetLeading: 16)
                            }
                        }
                    }

                    Text(AppConfig.complianceDisclaimer)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                        .padding(16)
                }
            }
            .background(Color.white.ignoresSafeArea())
            .scrollIndicators(.hidden)
            .task(id: filter) {
                scopedItems = nil
                scopedStale = false
                await refresh()
            }
            .refreshable { await refresh(force: true) }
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
            .sheet(item: $activeURL) { item in
                SafariSheetView(url: item.url)
                    .ignoresSafeArea()
            }
        }
    }
}
