import SwiftUI

private enum FlashFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case watchlist = "自选"
    case p0 = "重要 P0"

    var id: String { rawValue }
}

struct TodayRadarView: View {
    @Bindable var store: AppStore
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

    private var filteredFlashes: [FlashItemDTO] {
        let watchSet = Set(store.watchlist.map { $0.uppercased() })
        switch flashFilter {
        case .all:
            return allFlashes
        case .watchlist:
            return allFlashes.filter { $0.inWatchlist || $0.tickers.contains(where: { watchSet.contains($0.uppercased()) }) }
        case .p0:
            return allFlashes.filter { $0.tier == "P0" }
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
                IceFrostBackground()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        headerBar

                        if store.todayState.isStale {
                            staleBanner
                        } else if let err = store.todayState.errorMessage, store.today == nil {
                            errorBanner(message: err)
                        }

                        CrossAssetTilesStrip(assets: store.today?.crossAssets)

                        iceIndexCard

                        dailyReportsStrip

                        watchlistRadarCard

                        flashFeedCard

                        if let focus = store.today?.premarketFocus {
                            premarketFocusCard(focus)
                        }

                        if let option = store.today?.optionRadar {
                            optionRadarCard(option)
                        }

                        if let ratings = store.today?.ratingsBrief, !ratings.items.isEmpty {
                            ratingsBriefCard(ratings)
                        }

                        if let macro = store.today?.macroPulsePreview, !macro.isEmpty {
                            macroPreviewCard(macro)
                        }

                        Text(store.today?.disclaimer ?? AppConfig.complianceDisclaimer)
                            .font(.caption2)
                            .foregroundStyle(IcePalette.inkSecondary.opacity(0.85))
                            .padding(.horizontal, 4)
                            .padding(.bottom, 18)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                }
                .scrollIndicators(.hidden)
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
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showPushSheet) {
                PushQuickSheet(store: store)
                    .presentationDetents([.medium])
            }
            .sheet(isPresented: $showFlashSheet) {
                FlashFeedSheet(store: store)
            }
            .sheet(item: $activeFlashURL) { item in
                SafariSheetView(url: item.url)
                    .ignoresSafeArea()
            }
        }
    }

    // MARK: - Top Brand Header

    private var headerBar: some View {
        HStack(alignment: .center, spacing: 11) {
            IceCubeEmblem(size: 38)

            VStack(alignment: .leading, spacing: 1.5) {
                Text("冰块简报")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Text(store.today?.sessionLabel ?? "公开市场快照 · 同步中")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(IcePalette.inkSecondary)
            }

            Spacer()

            Button {
                store.selectedTab = .watchlist
            } label: {
                Text("已关注 \(store.watchlist.count)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.sky)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Color.white, in: Capsule(style: .continuous))
                    .overlay(Capsule(style: .continuous).strokeBorder(IcePalette.heroBorder, lineWidth: 0.9))
            }
            .buttonStyle(.plain)

            Button {
                showPushSheet = true
            } label: {
                Image(systemName: store.pushRules.enabled ? "bell.badge.fill" : "bell")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(store.pushRules.enabled ? IcePalette.sky : IcePalette.inkSecondary)
                    .frame(width: 34, height: 34)
                    .background(Color.white, in: Circle())
                    .overlay(Circle().strokeBorder(IcePalette.hairline, lineWidth: 0.9))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("推送设置")
        }
        .padding(.bottom, 2)
    }

    // MARK: - Banners

    private var staleBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "icloud.slash")
                .font(.caption)
                .foregroundStyle(IcePalette.amber)
            Text("当前展示缓存快照，下拉刷新最新公开统计")
                .font(.caption)
                .foregroundStyle(IcePalette.ink)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(IcePalette.amber.opacity(0.09), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func errorBanner(message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi.exclamationmark")
                .foregroundStyle(IcePalette.coral)
            Text(message)
                .font(.caption)
                .foregroundStyle(IcePalette.ink)
                .lineLimit(2)
            Spacer()
            Button("重试") {
                Task { await store.loadToday(forceRefresh: true) }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(IcePalette.sky)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(IcePalette.coral.opacity(0.09), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - 2. Flagship Glacier-Tint Ice Index Hero Card

    private var iceIndexCard: some View {
        let crackCount = store.today?.iceIndex.cracks.count ?? snapshot.cracks.count
        let thermalProgress = snapshot.compositeTemperature / IceIndexCalculator.maxTemperature
        let tempColor = IcePalette.thermalColor(for: snapshot.compositeTemperature)

        return Button {
            store.showIceLab = true
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Text("今日冰度 · 6 维合成")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(IcePalette.sky)
                    if crackCount > 0 {
                        IcePillBadge("\(crackCount) 处冰裂背离", color: IcePalette.amber)
                    }
                    Spacer()
                    HStack(spacing: 2) {
                        Text("展开全景")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                }

                // 3D 冰晶方块 + 冰温主读数 + 冰象微遥测
                HStack(alignment: .center, spacing: 12) {
                    IceCubeEmblem(size: 48)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(IceFormat.temperature(snapshot.compositeTemperature, decimals: 1))
                                .font(.system(size: 32, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.ink)
                            IcePillBadge("\(snapshot.band.rawValue) · P\(snapshot.percentile90d)", color: tempColor)
                        }
                        if let cryo {
                            Text("冰层厚度 \(cryo.iceDepth) (\(cryo.iceDepthLabel)) · 冰裂 \(String(format: "%.1f°", cryo.crackIndex)) · AI 核 \(cryo.coreConcentrationPct)%")
                                .font(.system(size: 10.5, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.88)
                        } else {
                            Text("客观合成 0°–35° 情绪温标 · 点击查看冰象全景")
                                .font(.system(size: 10.5))
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                    }
                }

                // 0°C – 35°C 零 GeometryReader 温标轨 + 分段刻度
                VStack(spacing: 4) {
                    IceThermalTrackView(progress: thermalProgress, thumbColor: tempColor)
                    HStack {
                        Text("极寒 0°")
                        Spacer()
                        Text("结冰 10°")
                        Spacer()
                        Text("微融 14°")
                        Spacer()
                        Text("躁动 25°")
                        Spacer()
                        Text("沸腾 35°+")
                    }
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(IcePalette.inkSecondary.opacity(0.85))
                }

                // 6 维语义微雾胶囊（3 × 2）
                let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(snapshot.facets) { facet in
                        let c = IcePalette.thermalColor(for: facet.temperature)
                        HStack(spacing: 4) {
                            Text(facet.kind.rawValue)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(IcePalette.ink.opacity(0.85))
                                .lineLimit(1)
                            Spacer(minLength: 2)
                            Text("\(Int(facet.temperature.rounded()))°")
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(c)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(c.opacity(0.085), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(c.opacity(0.20), lineWidth: 0.75)
                        )
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceHeroCard(cornerRadius: 20, padding: 15)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("ice_index_card")
    }

    // MARK: - 3. Full Daily Reports 3-Card Hub (完整盘前 / 期权 / 研报日报)

    private var dailyReportsStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "newspaper.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(IcePalette.sky)
                    Text("完整每日报告 · 原版精排")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                }
                Spacer()
                Text("盘前 · 期权 · 研报")
                    .font(.caption2)
                    .foregroundStyle(IcePalette.inkSecondary)
            }
            .padding(.horizontal, 2)

            HStack(spacing: 8) {
                ForEach(DailyReportKind.allCases) { kind in
                    let ch = reportChannels.first(where: { $0.kind == kind.rawValue })
                    let accent = IcePalette.accentColor(kind.rawValue)
                    Button {
                        store.openDailyReport(kind: kind, date: ch?.latestDate)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 4) {
                                Image(systemName: kind.systemImage)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(accent)
                                Text(kind.shortTitle)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                    .lineLimit(1)
                            }

                            Text(ch?.headline ?? "查看最新完整版")
                                .font(.system(size: 10.5))
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                                .frame(minHeight: 28, alignment: .topLeading)

                            HStack(spacing: 4) {
                                Text(ch?.latestDate.map { String($0.suffix(5)) } ?? "最新")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(accent)
                                Spacer(minLength: 2)
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(accent.opacity(0.85))
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background {
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [accent.opacity(0.08), Color.white],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .shadow(color: accent.opacity(0.07), radius: 7, x: 0, y: 3)
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .strokeBorder(accent.opacity(0.24), lineWidth: 0.9)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("daily_report_card_\(kind.rawValue)")
                }
            }
        }
    }

    // MARK: - 4. Watchlist Radar

    private var watchlistRadarCard: some View {
        let items = store.today?.watchlistRadar ?? []
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(IcePalette.sky)
                    Text(items.isEmpty ? "我的自选雷达" : "我的自选雷达 · \(items.count) 条触发")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                }
                Spacer()
                IcePillBadge(
                    store.pushRules.enabled ? "推送已开" : "页内聚合",
                    color: store.pushRules.enabled ? IcePalette.sage : IcePalette.sky
                )
            }

            if items.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("关注标的触发盘前异动、期权放量、公开目标价更新或关联冰析时，将第一时间聚合于此。")
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkSecondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(store.watchlist.prefix(6), id: \.self) { sym in
                                Button {
                                    store.openStock(sym)
                                } label: {
                                    HStack(spacing: 5) {
                                        StockLogoView(symbol: sym, size: 20)
                                        Text(sym)
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(IcePalette.ink)
                                    }
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .iceSubTile(cornerRadius: 10)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(items.prefix(5).enumerated()), id: \.element.id) { idx, item in
                        WatchlistRadarRow(item: item) {
                            store.openStock(item.symbol)
                        }
                        if idx < min(items.count, 5) - 1 {
                            Divider().overlay(IcePalette.hairline.opacity(0.65))
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
        .accessibilityIdentifier("watchlist_radar_card")
    }

    // MARK: - 4.5 Official Primary-Source Flash Stream (冰脉冲 · 官方一手快讯)

    private var flashFeedCard: some View {
        let items = filteredFlashes
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Circle().fill(IcePalette.aqua).frame(width: 7, height: 7)
                    Text("冰脉冲 · 官方快讯")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                }

                Spacer()

                Button {
                    showFlashSheet = true
                } label: {
                    Text(allFlashes.isEmpty ? "展开列表 →" : "全部 \(allFlashes.count) 条 →")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.sky)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 6) {
                ForEach(FlashFilter.allCases) { f in
                    let selected = flashFilter == f
                    Button {
                        flashFilter = f
                    } label: {
                        Text(f.rawValue)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(selected ? Color.white : IcePalette.inkSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4.5)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(selected ? IcePalette.sky : IcePalette.subSurface)
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(selected ? Color.clear : IcePalette.hairline, lineWidth: 0.75)
                            )
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Text("SEC · 通讯社 · 宏观")
                    .font(.system(size: 10))
                    .foregroundStyle(IcePalette.inkSecondary.opacity(0.85))
            }

            if items.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(flashEmptyMessage)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(2)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(items.prefix(5).enumerated()), id: \.element.id) { idx, item in
                        FlashItemRow(
                            item: item,
                            mode: store.newsLanguageMode,
                            onSelectTicker: { sym in store.openStock(sym) },
                            onOpenURL: { url in activeFlashURL = IdentifiableURL(url) }
                        )
                        if idx < min(items.count, 5) - 1 {
                            Divider().overlay(IcePalette.hairline.opacity(0.65))
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
        .accessibilityIdentifier("today_flash_card")
    }

    private var flashEmptyMessage: String {
        switch flashFilter {
        case .watchlist:
            return "近期待关注标的暂无新官方披露，已持续监听 SEC 8-K 与通讯社公告。"
        case .p0:
            return "近期暂无 P0 级重大官方事件，切回「全部」可查看常规公司与宏观公告。"
        case .all:
            return "官方一手快讯流已就绪（仅保留 SEC 8-K/6-K、美股官方通讯社与美联储/BLS/BEA/FDA 重要披露，拒绝杂讯刷屏）。"
        }
    }

    // MARK: - 5. Premarket Focus

    private func premarketFocusCard(_ focus: PremarketFocusDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Circle().fill(IcePalette.amber).frame(width: 7, height: 7)
                    Text("盘前焦点 · \(focus.moveCount) 只异动")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                }
                Spacer()
                Button {
                    store.openDailyReport(kind: .premarket, date: focus.date)
                } label: {
                    Text("完整盘前 →")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.sky)
                }
                .buttonStyle(.plain)
            }

            HStack(alignment: .top, spacing: 8) {
                Text(focus.headline)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer(minLength: 4)
                if !focus.mood.isEmpty {
                    IcePillBadge(focus.mood, color: IcePalette.amber)
                }
            }

            if !focus.summary.isEmpty {
                Text(focus.summary)
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineSpacing(2.5)
                    .lineLimit(3)
            }

            if !focus.highlights.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(focus.highlights) { item in
                            Button {
                                store.openStock(item.symbol)
                            } label: {
                                HStack(spacing: 6) {
                                    StockLogoView(symbol: item.symbol, size: 22)
                                    Text(item.symbol)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(IcePalette.ink)
                                    if let chg = item.changePct {
                                        Text(IceFormat.signedPercent(chg))
                                            .font(.caption.weight(.semibold))
                                            .monospacedDigit()
                                            .foregroundStyle(chg >= 0 ? IcePalette.sage : IcePalette.coral)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .iceSubTile(cornerRadius: 11)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            if !focus.news.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(focus.news.prefix(3)) { n in
                        HStack(alignment: .top, spacing: 6) {
                            Text("·")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(IcePalette.amber)
                            Text(n.text)
                                .font(.caption)
                                .foregroundStyle(IcePalette.ink.opacity(0.88))
                                .lineLimit(2)
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - 6. Option Activity Radar

    private func optionRadarCard(_ radar: OptionRadarDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Circle().fill(IcePalette.wisteria).frame(width: 7, height: 7)
                    Text("期权异动雷达 · Top \(min(radar.top.count, 5))")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                }
                Spacer()
                Button {
                    store.openDailyReport(kind: .option, date: radar.date)
                } label: {
                    Text("完整期权 →")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.sky)
                }
                .buttonStyle(.plain)
            }

            if let cp = radar.marketCp {
                HStack(spacing: 10) {
                    IcePillBadge(String(format: "大盘 CP %.2f", cp), color: IcePalette.wisteria)
                    if radar.strongCount > 0 {
                        IcePillBadge("强异动 \(radar.strongCount) 只（AI 链 \(radar.aiStrongCount)）", color: IcePalette.sky)
                    }
                }
            }

            if radar.top.isEmpty {
                Text("当前交易日暂无显著期权放量记录")
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkSecondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(radar.top.prefix(5).enumerated()), id: \.element.id) { idx, item in
                        OptionRadarRow(item: item) {
                            store.openStock(item.symbol)
                        }
                        if idx < min(radar.top.count, 5) - 1 {
                            Divider().overlay(IcePalette.hairline.opacity(0.65))
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - 7. Public Ratings Brief

    private func ratingsBriefCard(_ ratings: RatingsBriefDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Circle().fill(IcePalette.sky).frame(width: 7, height: 7)
                    Text("外资公开评级速览")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                }
                Spacer()
                Button {
                    store.openDailyReport(kind: .research, date: ratings.day)
                } label: {
                    Text("完整研报 →")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.sky)
                }
                .buttonStyle(.plain)
            }

            VStack(spacing: 0) {
                ForEach(Array(ratings.items.prefix(4).enumerated()), id: \.element.id) { idx, item in
                    RatingBriefRow(item: item) {
                        store.openStock(item.symbol)
                    }
                    if idx < min(ratings.items.count, 4) - 1 {
                        Divider().overlay(IcePalette.hairline.opacity(0.65))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - 8. Macro Odds Preview

    private func macroPreviewCard(_ items: [MacroOddsPreviewDTO]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 6) {
                    Circle().fill(IcePalette.indigo).frame(width: 7, height: 7)
                    Text("宏观预测脉冲")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                }
                Spacer()
                Button("全部宏观 →") {
                    store.activeExploreTab = 1
                    store.selectedTab = .explore
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(IcePalette.sky)
            }

            ForEach(items.prefix(2)) { ev in
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ev.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.ink)
                            .lineLimit(1)
                        Text(ev.summary)
                            .font(.caption2)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    if let prob = ev.leadProb {
                        IcePillBadge(String(format: "%.0f%%", prob), color: IcePalette.indigo)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }
}

// MARK: - Value-Type Subviews (高速结构 Diff，避免不必要重绘)

private struct CrossAssetTilesStrip: View, Equatable {
    let assets: [CrossAssetDTO]?

    private var resolvedAssets: [CrossAssetDTO] {
        assets ?? [
            CrossAssetDTO(key: "GOLD", name: "现货黄金", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "WTI", name: "WTI 原油", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "US10Y", name: "美债 10Y", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "VIX", name: "VIX 波动", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
        ]
    }

    private func accent(for key: String) -> Color {
        switch key.uppercased() {
        case "GOLD": return IcePalette.amber
        case "WTI": return IcePalette.coral
        case "US10Y": return IcePalette.indigo
        default: return IcePalette.sky
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 7) {
                ForEach(resolvedAssets.prefix(4)) { asset in
                    let tint = accent(for: asset.key)
                    VStack(alignment: .leading, spacing: 2.5) {
                        Text(asset.name)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(tint)
                            .lineLimit(1)
                        Text(asset.displayValue)
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(asset.deltaText)
                            .font(.system(size: 10, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.toneColor(asset.tone))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 9)
                    .background {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white)
                            .shadow(color: Color(red: 16 / 255, green: 62 / 255, blue: 112 / 255).opacity(0.05), radius: 7, x: 0, y: 3)
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(tint.opacity(0.20), lineWidth: 0.9)
                    )
                }
            }

            Text("公开延迟参考快照 · 非实时交易所报价")
                .font(.system(size: 10))
                .foregroundStyle(IcePalette.inkSecondary.opacity(0.8))
                .padding(.horizontal, 4)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cross_asset_strip")
    }
}

private struct WatchlistRadarRow: View {
    let item: WatchlistRadarItemDTO
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 10) {
                StockLogoView(symbol: item.symbol, size: 36, accentTone: item.tone)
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
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 4) {
                    IcePillBadge(item.badge, color: IcePalette.toneColor(item.tone))
                    if !item.timestampLabel.isEmpty {
                        Text(String(item.timestampLabel.suffix(5)))
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkSecondary.opacity(0.8))
                    }
                }
            }
            .padding(.vertical, 9)
        }
        .buttonStyle(.plain)
    }
}

private struct OptionRadarRow: View {
    let item: OptionRadarItemDTO
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                StockLogoView(
                    symbol: item.symbol,
                    size: 36,
                    accentTone: item.leanLabel.contains("Call") ? "bull" : item.leanLabel.contains("Put") ? "bear" : "flat"
                )
                VStack(alignment: .leading, spacing: 2.5) {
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
                        .font(.caption2)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 3) {
                    if let volX = item.volumeX {
                        Text(String(format: "异动 %.1fx", volX))
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.optionLeanColor(item.leanLabel))
                    }
                    IcePillBadge(item.biasDetail, color: IcePalette.optionLeanColor(item.leanLabel))
                }
            }
            .padding(.vertical, 9)
        }
        .buttonStyle(.plain)
    }
}

private struct RatingBriefRow: View {
    let item: RatingBriefItemDTO
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 10) {
                StockLogoView(symbol: item.symbol, size: 32)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("\(item.org) · \(item.symbol)")
                            .font(.caption.weight(.bold))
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
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(isUp ? IcePalette.sage : IcePalette.coral)
                        }
                    }
                    Text(item.view)
                        .font(.caption2)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineLimit(2)
                }
            }
            .padding(.vertical, 8)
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
            .navigationBarTitleDisplayMode(.inline)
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
    let onOpenURL: (URL) -> Void

    private var badgeColor: Color {
        if item.tier == "P0" { return IcePalette.coral }
        switch item.sourceKind {
        case "sec": return IcePalette.indigo
        case "macro": return IcePalette.amber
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
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                IcePillBadge(badgeTitle, color: badgeColor)
                Text(item.source)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineLimit(1)
                if item.inWatchlist {
                    Image(systemName: "star.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(IcePalette.amber)
                }
                Spacer(minLength: 4)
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
                    onOpenURL(u)
                }
            } label: {
                VStack(alignment: .leading, spacing: 3) {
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
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .disabled(item.url == nil)

            if !item.tickers.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(item.tickers.prefix(4), id: \.self) { sym in
                            Button {
                                onSelectTicker(sym)
                            } label: {
                                Text("$\(sym)")
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(IcePalette.sky)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(IcePalette.sky.opacity(0.10), in: Capsule(style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 9)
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
        switch filter {
        case .all:
            return base
        case .watchlist:
            return base.filter { $0.inWatchlist || $0.tickers.contains(where: { watchSet.contains($0.uppercased()) }) }
        case .p0:
            return base.filter { $0.tier == "P0" }
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                IceFrostBackground()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 6) {
                            ForEach(FlashFilter.allCases) { f in
                                let sel = filter == f
                                Button {
                                    filter = f
                                } label: {
                                    Text(f.rawValue)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(sel ? Color.white : IcePalette.inkSecondary)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 5)
                                        .background(Capsule(style: .continuous).fill(sel ? IcePalette.sky : Color.white))
                                        .overlay(Capsule(style: .continuous).strokeBorder(sel ? Color.clear : IcePalette.hairline, lineWidth: 0.75))
                                }
                                .buttonStyle(.plain)
                            }

                            Spacer()

                            HStack(spacing: 2) {
                                ForEach(NewsLanguageMode.allCases) { m in
                                    let sel = store.newsLanguageMode == m
                                    Button {
                                        store.newsLanguageMode = m
                                    } label: {
                                        Text(m.label)
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundStyle(sel ? Color.white : IcePalette.inkSecondary)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 4)
                                            .background(Capsule(style: .continuous).fill(sel ? IcePalette.sky : Color.clear))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(2)
                            .background(Color.white, in: Capsule(style: .continuous))
                            .overlay(Capsule(style: .continuous).strokeBorder(IcePalette.hairline, lineWidth: 0.75))
                        }

                        if items.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("暂无匹配的官方快讯")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(IcePalette.ink)
                                Text("仅聚合 SEC 8-K/6-K、美股官方通讯社与美联储/BLS/BEA/FDA 重要一手披露，下拉可手动同步。")
                                    .font(.caption)
                                    .foregroundStyle(IcePalette.inkSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .iceGlassCard()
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
                                        onOpenURL: { url in activeURL = IdentifiableURL(url) }
                                    )
                                    if idx < items.count - 1 {
                                        Divider().overlay(IcePalette.hairline.opacity(0.65))
                                    }
                                }
                            }
                            .iceGlassCard()
                        }

                        Text(AppConfig.complianceDisclaimer)
                            .font(.caption2)
                            .foregroundStyle(IcePalette.inkSecondary.opacity(0.85))
                            .padding(.horizontal, 4)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .refreshable {
                    await store.loadFlashes(forceRefresh: true)
                }
            }
            .navigationTitle("冰脉冲 · 官方快讯")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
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
