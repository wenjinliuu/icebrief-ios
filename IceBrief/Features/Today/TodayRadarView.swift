import SwiftUI

struct TodayRadarView: View {
    @Bindable var store: AppStore
    @State private var showPushSheet = false

    private var snapshot: IceIndexSnapshot {
        store.currentIceSnapshot
    }

    private var cryo: CryoMetricsDTO? {
        store.today?.iceIndex.cryoMetrics ?? store.iceLab?.iceIndex.cryoMetrics
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    headerBar

                    if store.todayState.isStale {
                        staleBanner
                    } else if let err = store.todayState.errorMessage, store.today == nil {
                        errorBanner(message: err)
                    }

                    crossAssetStrip
                    iceIndexCard
                    watchlistRadarCard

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
                        .padding(.bottom, 16)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 10)
            }
            .background(IceFrostBackground())
            .refreshable {
                await store.loadToday(forceRefresh: true)
            }
            .task {
                if store.today == nil {
                    await store.loadToday()
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showPushSheet) {
                PushQuickSheet(store: store)
                    .presentationDetents([.medium])
            }
        }
    }

    // MARK: - Top Minimalist Header

    private var headerBar: some View {
        HStack(alignment: .center, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(IcePalette.subSurface)
                    .frame(width: 36, height: 36)
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(IcePalette.hairline, lineWidth: 1)
                    )
                Image(systemName: "cube.transparent")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(IcePalette.sky)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("冰块简报")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Text(store.today?.sessionLabel ?? "公开市场快照 · 同步中")
                    .font(.caption2)
                    .foregroundStyle(IcePalette.inkSecondary)
            }

            Spacer()

            Button {
                store.selectedTab = .watchlist
            } label: {
                Text("自选 \(store.watchlist.count)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.sky)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(IcePalette.subSurface, in: Capsule(style: .continuous))
                    .overlay(Capsule(style: .continuous).strokeBorder(IcePalette.hairline, lineWidth: 0.9))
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
                    .overlay(Circle().strokeBorder(IcePalette.hairline, lineWidth: 1))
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
        .background(IcePalette.amber.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
        .background(IcePalette.coral.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - 1. Clean 4-Column Cross-Asset Ice Bar

    private var crossAssetStrip: some View {
        let assets: [CrossAssetDTO] = store.today?.crossAssets ?? [
            CrossAssetDTO(key: "GOLD", name: "现货黄金", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "WTI", name: "WTI 原油", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "US10Y", name: "美债 10Y", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "VIX", name: "VIX 波动", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
        ]

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 0) {
                ForEach(Array(assets.prefix(4).enumerated()), id: \.element.id) { idx, asset in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(asset.name)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineLimit(1)
                        Text(asset.displayValue)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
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

                    if idx < min(assets.count, 4) - 1 {
                        Rectangle()
                            .fill(IcePalette.hairline)
                            .frame(width: 0.8, height: 34)
                    }
                }
            }
            .iceGlassCard(cornerRadius: 15, padding: 2)

            Text("公开延迟参考快照 · 非实时交易所报价")
                .font(.system(size: 10))
                .foregroundStyle(IcePalette.inkSecondary.opacity(0.75))
                .padding(.horizontal, 4)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cross_asset_strip")
    }

    // MARK: - 2. Minimalist Ice Index Cube Hero Card

    private var iceIndexCard: some View {
        let crackCount = store.today?.iceIndex.cracks.count ?? snapshot.cracks.count
        let thermalProgress = min(max(snapshot.compositeTemperature / IceIndexCalculator.maxTemperature, 0.02), 0.98)
        let tempColor = IcePalette.thermalColor(for: snapshot.compositeTemperature)

        return Button {
            store.showIceLab = true
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Text("今日冰度")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(IcePalette.inkSecondary)
                    Text("·")
                        .foregroundStyle(IcePalette.inkSecondary.opacity(0.5))
                    Text("6 维客观温标")
                        .font(.caption2)
                        .foregroundStyle(IcePalette.inkSecondary)
                    if crackCount > 0 {
                        IcePillBadge("\(crackCount) 处冰裂", color: IcePalette.amber)
                    }
                    Spacer()
                    HStack(spacing: 2) {
                        Text("冰度全景")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                }

                // 核心冰温 + 冰象微指标
                HStack(alignment: .bottom, spacing: 12) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(IceFormat.temperature(snapshot.compositeTemperature, decimals: 1))
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.ink)
                        VStack(alignment: .leading, spacing: 3) {
                            IcePillBadge(snapshot.band.rawValue, color: tempColor)
                            Text("近 90 日分位 P\(snapshot.percentile90d)")
                                .font(.system(size: 10, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                    }
                    Spacer()
                    if let cryo {
                        HStack(spacing: 12) {
                            miniCryoStat(label: "冰层厚度", value: "\(cryo.iceDepth)", color: cryo.iceDepth >= 60 ? IcePalette.sky : IcePalette.amber)
                            miniCryoStat(label: "冰裂度", value: String(format: "%.1f°", cryo.crackIndex), color: cryo.crackIndex >= 8 ? IcePalette.coral : IcePalette.aqua)
                        }
                    }
                }

                // 0°C – 35°C 极简细冰温轨
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [IcePalette.sky.opacity(0.85), IcePalette.aqua.opacity(0.85), IcePalette.amber.opacity(0.85), IcePalette.coral.opacity(0.85)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(height: 4)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 11, height: 11)
                            .overlay(Circle().strokeBorder(tempColor, lineWidth: 2.5))
                            .offset(x: max(0, geo.size.width * thermalProgress - 5.5))
                    }
                }
                .frame(height: 11)

                // 6 维冰面极简栅格（3 × 2）
                let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(snapshot.facets) { facet in
                        HStack(spacing: 4) {
                            Circle()
                                .fill(IcePalette.thermalColor(for: facet.temperature))
                                .frame(width: 5, height: 5)
                            Text(facet.kind.rawValue)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(1)
                            Spacer(minLength: 2)
                            Text("\(Int(facet.temperature.rounded()))°")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.ink)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .iceSubTile(cornerRadius: 9)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 18, padding: 15)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("ice_index_card")
    }

    private func miniCryoStat(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .trailing, spacing: 1) {
            Text(label)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(IcePalette.inkSecondary)
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(color)
        }
    }

    // MARK: - 3. Watchlist Radar (Real Stock Logos)

    private var watchlistRadarCard: some View {
        let items = store.today?.watchlistRadar ?? []
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(items.isEmpty ? "自选雷达" : "自选雷达 · \(items.count) 条动态")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                Text(store.pushRules.enabled ? "推送已开" : "页内聚合")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(store.pushRules.enabled ? IcePalette.sage : IcePalette.inkSecondary)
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
                        Button {
                            store.openStock(item.symbol)
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                StockLogoView(symbol: item.symbol, size: 34, accentTone: item.tone)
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

    // MARK: - 4. Premarket Focus

    private func premarketFocusCard(_ focus: PremarketFocusDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("盘前焦点 · \(focus.moveCount) 只异动")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                if !focus.mood.isEmpty {
                    IcePillBadge(focus.mood, color: IcePalette.sky)
                }
            }

            Text(focus.headline)
                .font(.headline.weight(.bold))
                .foregroundStyle(IcePalette.ink)

            if !focus.summary.isEmpty {
                Text(focus.summary)
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineSpacing(2)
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
                                    StockLogoView(symbol: item.symbol, size: 20)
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
                                .foregroundStyle(IcePalette.sky)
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

    // MARK: - 5. Option Activity Radar (Real Stock Logos)

    private func optionRadarCard(_ radar: OptionRadarDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("期权异动 · Top \(min(radar.top.count, 5))")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                if let cp = radar.marketCp {
                    Text(String(format: "大盘 CP %.2f", cp))
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.inkSecondary)
                }
            }

            if radar.top.isEmpty {
                Text("当前交易日暂无显著期权放量记录")
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkSecondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(radar.top.prefix(5).enumerated()), id: \.element.id) { idx, item in
                        Button {
                            store.openStock(item.symbol)
                        } label: {
                            HStack(spacing: 10) {
                                StockLogoView(
                                    symbol: item.symbol,
                                    size: 34,
                                    accentTone: item.leanLabel.contains("Call") ? "bull" : item.leanLabel.contains("Put") ? "bear" : "flat"
                                )
                                VStack(alignment: .leading, spacing: 2) {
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
                                        Text(String(format: "%.1fx", volX))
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

    // MARK: - 6. Public Ratings Brief (Real Stock Logos)

    private func ratingsBriefCard(_ ratings: RatingsBriefDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("外资公开评级速览")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                Text("公开目标价摘要")
                    .font(.caption2)
                    .foregroundStyle(IcePalette.inkSecondary)
            }

            VStack(spacing: 0) {
                ForEach(Array(ratings.items.prefix(4).enumerated()), id: \.element.id) { idx, item in
                    Button {
                        store.openStock(item.symbol)
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            StockLogoView(symbol: item.symbol, size: 30)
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

                    if idx < min(ratings.items.count, 4) - 1 {
                        Divider().overlay(IcePalette.hairline.opacity(0.65))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - 7. Macro Odds Preview

    private func macroPreviewCard(_ items: [MacroOddsPreviewDTO]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("宏观预测脉冲")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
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
