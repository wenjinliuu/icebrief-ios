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

    @State private var showPushSheet = false
    @State private var flashFilter: FlashFilter = .all
    @State private var showFlashSheet = false
    @State private var activeFlashURL: IdentifiableURL?

    private var allFlashes: [FlashItemDTO] {
        if !store.flashes.isEmpty {
            return store.flashes
        }
        return store.today?.flashes ?? []
    }

    private var importantAlerts: [FlashItemDTO] {
        if let alerts = store.today?.importantAlerts, !alerts.isEmpty {
            return alerts
        }
        return Array(allFlashes.filter { $0.tier == "P0" || $0.resolvedSourceCount >= 2 }.prefix(2))
    }

    private var filteredFlashes: [FlashItemDTO] {
        let watchSet = Set(store.watchlist.map { $0.uppercased() })
        let segSet = Set(store.followedSegments)
        switch flashFilter {
        case .all:
            return allFlashes
        case .followed:
            return allFlashes.filter { item in
                item.inWatchlist
                    || item.inFollowedSegment == true
                    || item.tickers.contains(where: { watchSet.contains($0.uppercased()) })
                    || item.resolvedSegments.contains(where: { segSet.contains($0) })
            }
        case .p0:
            return allFlashes.filter { $0.tier == "P0" || $0.resolvedSourceCount >= 2 }
        case .official:
            return allFlashes.filter { $0.isOfficialPrimary }
        }
    }

    private var snapshot: IceIndexSnapshot {
        store.currentIceSnapshot
    }

    private var cryo: CryoMetricsDTO? {
        store.today?.iceIndex.cryoMetrics ?? store.iceLab?.iceIndex.cryoMetrics
    }

    private var reportChannels: [DailyReportChannelDTO] {
        if !store.dailyReports.isEmpty {
            return store.dailyReports
        }
        return store.today?.dailyReports ?? []
    }

    var body: some View {
        NavigationStack {
            ZStack {
                IceFrostBackground(temperature: snapshot.compositeTemperature)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 22) {
                        mastheadHeader

                        if store.todayState.isStale {
                            staleNotice
                        } else if let err = store.todayState.errorMessage, store.today == nil {
                            errorNotice(message: err)
                        }

                        // 1. 品牌灵魂舞台：活体冰核 Hero
                        livingIceHeroStage

                        // 2. 瑞士精密单行跨资产刻度带
                        CrossAssetInstrumentBar(assets: store.today?.crossAssets)

                        // 3. 高确定性 P0 冰裂急报（仅真实触发时浮出）
                        if !importantAlerts.isEmpty {
                            importantAlertsRibbon(importantAlerts)
                        }

                        // 4. 每日完整报告（横向杂志封面）
                        dailyReportsMagazineRail

                        // 5. 自选与行业联动（开放式刊物分节）
                        watchlistRadarSection

                        // 6. 冰脉冲 · 实时快讯（iOS 26 Liquid Glass 筛选轨 + 开放时间线）
                        flashFeedSection

                        // 7. 盘前焦点
                        if let focus = store.today?.premarketFocus {
                            premarketFocusSection(focus)
                        }

                        // 8. 期权异动雷达
                        if let option = store.today?.optionRadar {
                            optionRadarSection(option)
                        }

                        // 9. 外资公开评级速览
                        if let ratings = store.today?.ratingsBrief, !ratings.items.isEmpty {
                            ratingsBriefSection(ratings)
                        }

                        // 10. 宏观预测脉冲预览
                        if let macro = store.today?.macroPulsePreview, !macro.isEmpty {
                            macroPreviewSection(macro)
                        }

                        Text(store.today?.disclaimer ?? AppConfig.complianceDisclaimer)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkTertiary)
                            .lineSpacing(3)
                            .padding(.horizontal, 2)
                            .padding(.top, 4)
                            .padding(.bottom, 22)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 16)
                }
                .scrollIndicators(.hidden)
                .scrollEdgeEffectStyle(.soft, for: .all)
                .refreshable {
                    await store.loadToday(forceRefresh: true)
                    await store.loadFlashes(forceRefresh: true)
                    await store.loadReports(forceRefresh: true)
                }
            }
            .task {
                if store.today == nil {
                    await store.loadToday()
                }
                if store.flashes.isEmpty {
                    await store.loadFlashes()
                }
                if store.dailyReports.isEmpty {
                    await store.loadReports()
                }
            }
            .toolbarVisibility(.hidden, for: .navigationBar)
            .sheet(isPresented: $showPushSheet) {
                PushQuickSheet(store: store)
                    .presentationDetents([.medium])
                    .presentationCornerRadius(28)
            }
            .sheet(isPresented: $showFlashSheet) {
                FlashFeedSheet(store: store)
                    .presentationCornerRadius(28)
            }
            .sheet(item: $activeFlashURL) { item in
                SafariSheetView(url: item.url)
                    .ignoresSafeArea()
            }
        }
    }

    // MARK: - Editorial Masthead + Floating Liquid Glass Controls

    private var mastheadHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("冰块简报")
                    .font(.system(size: 28, weight: .bold, design: .default))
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

            // iOS 26 真 Liquid Glass 顶部功能浮岛
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    Button {
                        store.selectedTab = .watchlist
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(IcePalette.sky)
                            Text("\(store.watchlist.count)")
                                .font(.footnote.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.ink)
                                .contentTransition(.numericText(value: Double(store.watchlist.count)))
                        }
                        .padding(.horizontal, 12)
                        .frame(minHeight: 38)
                        .glassEffect(.regular.interactive(), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("自选 \(store.watchlist.count) 只")

                    Button {
                        showPushSheet = true
                    } label: {
                        Image(systemName: store.pushRules.enabled ? "bell.badge.fill" : "bell")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(store.pushRules.enabled ? IcePalette.sky : IcePalette.inkSecondary)
                            .symbolEffect(.bounce, value: store.pushRules.enabled)
                            .frame(width: 38, height: 38)
                            .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("推送设置")
                }
            }
        }
        .padding(.bottom, 2)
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
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(IcePalette.amber.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(IcePalette.coral.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - 1. Living Ice Core Hero Stage

    private var livingIceHeroStage: some View {
        let crackCount = store.today?.iceIndex.cracks.count ?? snapshot.cracks.count
        let thermalProgress = snapshot.compositeTemperature / IceIndexCalculator.maxTemperature
        let tempColor = IcePalette.thermalColor(for: snapshot.compositeTemperature)
        let depth = cryo?.iceDepth ?? 74
        let crackIdx = cryo?.crackIndex ?? 0

        return Button {
            store.showIceLab = true
        } label: {
            VStack(alignment: .leading, spacing: 16) {
                // 主视觉行：左侧大字号等宽冰温 + 右侧活体光学冰核
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Text("今日冰度")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(IcePalette.sky)
                            Text("·")
                                .foregroundStyle(IcePalette.inkTertiary)
                            Text("P\(snapshot.percentile90d)")
                                .font(.footnote.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkSecondary)
                        }

                        Text(IceFormat.temperature(snapshot.compositeTemperature, decimals: 1))
                            .font(.system(size: 46, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .tracking(-1.2)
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

                // 单行精炼冰象遥测（替代冗长说明文案）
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

                // 0°–35° 精密刻度轨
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

                IceHairline()

                // 6 维无框精密读数矩阵（3×2，宽列槽瑞士网格对齐）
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
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceHeroCard(cornerRadius: 26, padding: 20, accent: tempColor)
            .matchedTransitionSource(id: "living_ice_core", in: zoomNamespace)
        }
        .iceCrystallinePress(scale: 0.985)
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

    // MARK: - 3. High-Conviction P0 Alert Ribbon

    private func importantAlertsRibbon(_ alerts: [FlashItemDTO]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                IceLivePulseDot(color: IcePalette.coral, size: 6.5)
                Text("重点催化")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(IcePalette.coral)
                Spacer()
                Button {
                    flashFilter = .p0
                    showFlashSheet = true
                } label: {
                    HStack(spacing: 3) {
                        Text("全部快讯")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                }
                .buttonStyle(.plain)
            }

            VStack(spacing: 0) {
                ForEach(Array(alerts.prefix(2).enumerated()), id: \.element.id) { idx, item in
                    let headline = (store.newsLanguageMode == .original || !item.isEnglishSource)
                        ? item.headline
                        : (item.headlineZh ?? item.headline)
                    Button {
                        if let raw = item.url, let u = URL(string: raw) {
                            activeFlashURL = IdentifiableURL(u)
                        } else if let firstSym = item.tickers.first {
                            store.openStock(firstSym)
                        } else if let firstSeg = item.resolvedSegments.first {
                            store.openSegment(firstSeg)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                Text(item.resolvedSourceCount >= 2 ? "\(item.resolvedSourceCount) 源共振" : "P0")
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
                                Text(item.timeLabel)
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(IcePalette.inkTertiary)
                            }
                            Text(headline)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(IcePalette.ink)
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)
                        }
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)

                    if idx < min(alerts.count, 2) - 1 {
                        IceHairline()
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(IcePalette.coral.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(IcePalette.coral.opacity(0.18), lineWidth: 0.75)
        )
        .accessibilityIdentifier("today_important_alerts_card")
    }

    // MARK: - 4. Daily Reports Magazine Cover Rail

    private var dailyReportsMagazineRail: some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("今日完整报告", trailingTitle: "原版精排")

            ScrollView(.horizontal) {
                HStack(spacing: 11) {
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
                                        .frame(width: 30, height: 30)
                                        .background(accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                    Spacer()
                                    Text(ch?.latestDate.map { String($0.suffix(5)) } ?? "最新")
                                        .font(.caption.weight(.semibold))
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
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(accent)
                                }
                            }
                            .padding(14)
                            .frame(width: 162, alignment: .leading)
                            .background {
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [Color.white, accent.opacity(0.045)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .shadow(color: Color(red: 13 / 255, green: 48 / 255, blue: 88 / 255).opacity(0.04), radius: 10, x: 0, y: 4)
                            }
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(accent.opacity(0.20), lineWidth: 0.75)
                            )
                        }
                        .iceCrystallinePress()
                        .iceHorizontalCardScrollTransition()
                        .accessibilityIdentifier("daily_report_card_\(kind.rawValue)")
                    }
                }
                .padding(.vertical, 3)
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }

    // MARK: - 5. Watchlist & Followed Segment Radar (Open Editorial Section)

    private var watchlistRadarSection: some View {
        let items = store.today?.watchlistRadar ?? []
        return VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader(
                items.isEmpty ? "自选与行业雷达" : "自选与行业雷达 · \(items.count)",
                trailingTitle: "\(store.watchlist.count)股 · \(store.followedSegments.count)行业"
            ) {
                store.selectedTab = .watchlist
            }

            if items.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("关注标的或产业链环节触发快讯、盘前异动、期权放量或评级变更时，将自动汇总于此。")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(3)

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
                                    .iceSubTile(cornerRadius: 12)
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
                                    .iceSubTile(cornerRadius: 12)
                                }
                                .iceCrystallinePress()
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
                .iceGlassCard(cornerRadius: 20, padding: 16)
            } else {
                VStack(spacing: 0) {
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
                            IceHairline(insetLeading: 48)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(IcePalette.hairline.opacity(0.9), lineWidth: 0.75)
                )
            }
        }
        .accessibilityIdentifier("watchlist_radar_card")
    }

    // MARK: - 6. Ice Pulse Live Flash Stream (iOS 26 Liquid Glass Filter Rail)

    private var flashFeedSection: some View {
        let items = filteredFlashes
        return VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader(
                "冰脉冲快讯",
                trailingTitle: allFlashes.isEmpty ? "展开" : "全部 \(allFlashes.count)"
            ) {
                showFlashSheet = true
            }

            IceLiquidFilterStrip(
                items: FlashFilter.allCases,
                selection: $flashFilter,
                accent: IcePalette.sky
            ) { $0.rawValue }

            if items.isEmpty {
                Text(flashEmptyMessage)
                    .font(.footnote)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineSpacing(3)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(IcePalette.hairline.opacity(0.9), lineWidth: 0.75)
                    )
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(items.prefix(5).enumerated()), id: \.element.id) { idx, item in
                        FlashItemRow(
                            item: item,
                            mode: store.newsLanguageMode,
                            onSelectTicker: { sym in store.openStock(sym) },
                            onSelectSegment: { seg in store.openSegment(seg) },
                            onOpenURL: { url in activeFlashURL = IdentifiableURL(url) }
                        )
                        if idx < min(items.count, 5) - 1 {
                            IceHairline()
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(IcePalette.hairline.opacity(0.9), lineWidth: 0.75)
                )
            }
        }
        .accessibilityIdentifier("today_flash_card")
    }

    private var flashEmptyMessage: String {
        switch flashFilter {
        case .followed:
            return "近期自选股与关注行业暂无新触发事件，可在「探索」页点亮更多 AI 产业链环节。"
        case .p0:
            return "近期暂无 P0 或多源共振重磅事件，切回「全部」可查看常规官方与财经要闻。"
        case .official:
            return "近期暂无新增 SEC 8-K/6-K、官方通讯社或宏观政府公告。"
        case .all:
            return "一手官方公告与多源聚簇流正在同步中，下拉可刷新。"
        }
    }

    // MARK: - 7. Premarket Focus

    private func premarketFocusSection(_ focus: PremarketFocusDTO) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("盘前焦点 · \(focus.moveCount) 只异动", trailingTitle: "完整盘前") {
                store.openDailyReport(kind: .premarket, date: focus.date)
            }

            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 8) {
                    Text(focus.headline)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    if !focus.mood.isEmpty {
                        IcePillBadge(focus.mood, color: IcePalette.amber)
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
                                    .iceSubTile(cornerRadius: 12)
                                }
                                .iceCrystallinePress()
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }

                if !focus.news.isEmpty {
                    IceHairline()
                    VStack(alignment: .leading, spacing: 8) {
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
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 20, padding: 16)
        }
    }

    // MARK: - 8. Option Activity Radar

    private func optionRadarSection(_ radar: OptionRadarDTO) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("期权异动雷达", trailingTitle: "完整期权") {
                store.openDailyReport(kind: .option, date: radar.date)
            }

            VStack(alignment: .leading, spacing: 10) {
                if let cp = radar.marketCp {
                    HStack(spacing: 8) {
                        IcePillBadge(String(format: "大盘 CP %.2f", cp), color: IcePalette.wisteria)
                        if radar.strongCount > 0 {
                            IcePillBadge("强异动 \(radar.strongCount)（AI 链 \(radar.aiStrongCount)）", color: IcePalette.sky)
                        }
                    }
                }

                if radar.top.isEmpty {
                    Text("当前交易日暂无显著期权放量记录")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(radar.top.prefix(5).enumerated()), id: \.element.id) { idx, item in
                            OptionRadarRow(item: item) {
                                store.openStock(item.symbol)
                            }
                            if idx < min(radar.top.count, 5) - 1 {
                                IceHairline(insetLeading: 46)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 20, padding: 16)
        }
    }

    // MARK: - 9. Public Ratings Brief

    private func ratingsBriefSection(_ ratings: RatingsBriefDTO) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("外资公开评级速览", trailingTitle: "完整研报") {
                store.openDailyReport(kind: .research, date: ratings.day)
            }

            VStack(spacing: 0) {
                ForEach(Array(ratings.items.prefix(4).enumerated()), id: \.element.id) { idx, item in
                    RatingBriefRow(item: item) {
                        store.openStock(item.symbol)
                    }
                    if idx < min(ratings.items.count, 4) - 1 {
                        IceHairline(insetLeading: 44)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(IcePalette.hairline.opacity(0.9), lineWidth: 0.75)
            )
        }
    }

    // MARK: - 10. Macro Odds Preview

    private func macroPreviewSection(_ items: [MacroOddsPreviewDTO]) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("宏观预测脉冲", trailingTitle: "全部宏观") {
                store.activeExploreTab = 1
                store.selectedTab = .explore
            }

            VStack(spacing: 0) {
                ForEach(Array(items.prefix(3).enumerated()), id: \.element.id) { idx, ev in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(ev.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(IcePalette.ink)
                                .lineLimit(1)
                            Text(ev.summary)
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        if let prob = ev.leadProb {
                            Text(String(format: "%.0f%%", prob))
                                .font(.headline.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.indigo)
                                .contentTransition(.numericText(value: prob))
                        }
                    }
                    .padding(.vertical, 12)
                    if idx < min(items.count, 3) - 1 {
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

// MARK: - Swiss Tabular Cross-Asset Instrument Bar (单行精密跨资产刻度带)

private struct CrossAssetInstrumentBar: View, Equatable {
    let assets: [CrossAssetDTO]?

    private var resolvedAssets: [CrossAssetDTO] {
        assets ?? [
            CrossAssetDTO(key: "GOLD", name: "黄金", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "WTI", name: "原油", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "US10Y", name: "10Y 美债", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "VIX", name: "VIX", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
        ]
    }

    private func shortName(_ asset: CrossAssetDTO) -> String {
        switch asset.key.uppercased() {
        case "GOLD": return "现货黄金"
        case "WTI": return "WTI 原油"
        case "US10Y": return "10Y 美债"
        case "VIX": return "VIX"
        default: return asset.name
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 0) {
                let list = Array(resolvedAssets.prefix(4))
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
                            .minimumScaleFactor(0.78)
                        Text(asset.deltaText)
                            .font(.system(size: 11, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.toneColor(asset.tone))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 12)

                    if idx < list.count - 1 {
                        Rectangle()
                            .fill(IcePalette.hairline.opacity(0.85))
                            .frame(width: 0.75, height: 34)
                    }
                }
            }
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: Color(red: 13 / 255, green: 48 / 255, blue: 88 / 255).opacity(0.035), radius: 8, x: 0, y: 3)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(IcePalette.hairline.opacity(0.9), lineWidth: 0.75)
            )

            Text("公开延迟参考快照 · 非实时交易所报价")
                .font(.system(size: 11))
                .foregroundStyle(IcePalette.inkTertiary)
                .padding(.horizontal, 4)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cross_asset_strip")
    }
}

// MARK: - Editorial Row Components

private struct WatchlistRadarRow: View {
    let item: WatchlistRadarItemDTO
    let onTap: () -> Void

    private var isSegmentRow: Bool {
        item.matchKind == "followed_segment" || item.matchKind == "chain_ripple"
    }

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 11) {
                if isSegmentRow {
                    let accent = item.matchKind == "chain_ripple" ? IcePalette.amber : IcePalette.indigo
                    Image(systemName: item.matchKind == "chain_ripple" ? "arrow.triangle.branch" : "square.stack.3d.up.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(accent)
                        .frame(width: 36, height: 36)
                        .background(accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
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
            .padding(.vertical, 11)
        }
        .buttonStyle(.plain)
    }
}

private struct OptionRadarRow: View {
    let item: OptionRadarItemDTO
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 11) {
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
            .padding(.vertical, 11)
        }
        .buttonStyle(.plain)
    }
}

private struct RatingBriefRow: View {
    let item: RatingBriefItemDTO
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 11) {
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
            .padding(.vertical, 11)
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

    private var primaryHeadline: String {
        if !item.isEnglishSource || mode == .original { return item.headline }
        return item.headlineZh ?? item.headline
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
                    onOpenURL(u)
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
                                    .background(IcePalette.sky.opacity(0.09), in: Capsule(style: .continuous))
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
                                    .background(IcePalette.indigo.opacity(0.09), in: Capsule(style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(.vertical, 11)
    }
}

private struct FlashFeedSheet: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var filter: FlashFilter = .all
    @State private var activeURL: IdentifiableURL?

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
            ZStack {
                IceFrostBackground()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        IceLiquidFilterStrip(
                            items: FlashFilter.allCases,
                            selection: $filter,
                            accent: IcePalette.sky
                        ) { $0.rawValue }

                        if items.isEmpty {
                            ContentUnavailableView(
                                "暂无匹配快讯",
                                systemImage: "bolt.horizontal.circle",
                                description: Text("已聚合官方公告与一线权威财经快讯，下拉可手动同步最新条目。")
                            )
                            .padding(.vertical, 28)
                        } else {
                            VStack(spacing: 0) {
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
                                        IceHairline()
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(IcePalette.hairline.opacity(0.9), lineWidth: 0.75)
                            )
                        }

                        Text(AppConfig.complianceDisclaimer)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkTertiary)
                            .padding(.horizontal, 4)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                }
                .scrollIndicators(.hidden)
                .scrollEdgeEffectStyle(.soft, for: .all)
                .refreshable {
                    await store.loadFlashes(forceRefresh: true)
                }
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
            .sheet(item: $activeURL) { item in
                SafariSheetView(url: item.url)
                    .ignoresSafeArea()
            }
        }
    }
}
