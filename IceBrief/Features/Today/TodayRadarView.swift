import SwiftUI

struct TodayRadarView: View {
    @Bindable var store: AppStore
    @State private var showPushSheet = false

    private var snapshot: IceIndexSnapshot {
        store.currentIceSnapshot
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
                        .foregroundStyle(IcePalette.inkSecondary)
                        .padding(.horizontal, 4)
                        .padding(.bottom, 12)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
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

    // MARK: - Top Header

    private var headerBar: some View {
        HStack(alignment: .center, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [IcePalette.sky.opacity(0.22), IcePalette.aqua.opacity(0.18)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 38, height: 38)
                Image(systemName: "cube.transparent.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(IcePalette.sky)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("冰块简报")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Text(store.today?.sessionLabel ?? "公开市场快照 · 连接中")
                    .font(.caption2)
                    .foregroundStyle(IcePalette.inkSecondary)
            }

            Spacer()

            Button {
                store.selectedTab = .watchlist
            } label: {
                Text("已关注 \(store.watchlist.count) 只")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.sky)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule(style: .continuous).fill(IcePalette.sky.opacity(0.12)))
            }
            .buttonStyle(.plain)

            Button {
                showPushSheet = true
            } label: {
                Image(systemName: store.pushRules.enabled ? "bell.badge.fill" : "bell")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(store.pushRules.enabled ? IcePalette.sky : IcePalette.inkSecondary)
                    .frame(width: 34, height: 34)
                    .background(.regularMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.85), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("推送设置")
        }
    }

    // MARK: - Banners

    private var staleBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "icloud.slash")
                .foregroundStyle(IcePalette.amber)
            Text("当前展示离线缓存快照，下拉可刷新最新市场统计")
                .font(.caption)
                .foregroundStyle(IcePalette.ink)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(IcePalette.amber.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
        .background(IcePalette.coral.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - 1. Cross-Asset Strip

    private var crossAssetStrip: some View {
        let assets: [CrossAssetDTO] = store.today?.crossAssets ?? [
            CrossAssetDTO(key: "GOLD", name: "现货黄金", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "WTI", name: "WTI 原油", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "US10Y", name: "美债 10Y", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
            CrossAssetDTO(key: "VIX", name: "VIX 波动", price: nil, change: nil, changePct: nil, displayValue: "—", deltaText: "同步中", tone: "flat", source: "公开参考", asOf: nil, isDelayedReference: true),
        ]

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                ForEach(assets.prefix(4)) { asset in
                    VStack(alignment: .leading, spacing: 3) {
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
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.85), lineWidth: 1)
                    )
                }
            }
            Text("公开延迟参考快照 · 非实时交易所报价")
                .font(.system(size: 10))
                .foregroundStyle(IcePalette.inkSecondary.opacity(0.85))
                .padding(.horizontal, 4)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cross_asset_strip")
    }

    // MARK: - 2. 6-Facet Ice Index Hero Card

    private var iceIndexCard: some View {
        let crackCount = store.today?.iceIndex.cracks.count ?? snapshot.cracks.count
        let thermalProgress = min(max(snapshot.compositeTemperature / IceIndexCalculator.maxTemperature, 0.02), 0.98)

        return Button {
            store.showIceLab = true
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Label("今日冰度 · 6 维合成", systemImage: "cube.transparent")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(IcePalette.sky)
                    if crackCount > 0 {
                        IcePillBadge("\(crackCount) 处冰裂背离", color: IcePalette.amber)
                    }
                    Spacer()
                    HStack(spacing: 3) {
                        Text("展开全景")
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                }

                HStack(alignment: .center, spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [IcePalette.sky.opacity(0.20), IcePalette.aqua.opacity(0.22)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 56, height: 56)
                        Image(systemName: "cube.fill")
                            .font(.system(size: 26))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [IcePalette.sky, IcePalette.aqua],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(IceFormat.temperature(snapshot.compositeTemperature))
                                .font(.system(size: 32, weight: .heavy, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.ink)
                            IcePillBadge(
                                "\(snapshot.band.rawValue) · P\(snapshot.percentile90d)",
                                color: IcePalette.thermalColor(for: snapshot.compositeTemperature)
                            )
                        }

                        // 0°C – 35°C 渐变冰温条
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule(style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [IcePalette.sky, IcePalette.aqua, IcePalette.amber, IcePalette.coral],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(height: 6)
                                Circle()
                                    .fill(Color.white)
                                    .frame(width: 12, height: 12)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(IcePalette.thermalColor(for: snapshot.compositeTemperature), lineWidth: 2.5)
                                    )
                                    .offset(x: max(0, geo.size.width * thermalProgress - 6))
                            }
                        }
                        .frame(height: 12)
                    }
                }

                // 6 维切面迷你胶囊行
                let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(snapshot.facets) { facet in
                        HStack(spacing: 4) {
                            Text(facet.kind.rawValue)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(1)
                            Spacer(minLength: 2)
                            Text("\(Int(facet.temperature.rounded()))°")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.thermalColor(for: facet.temperature))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(IcePalette.thermalSurface(for: facet.temperature))
                        )
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("ice_index_card")
    }

    // MARK: - 3. Watchlist Radar

    private var watchlistRadarCard: some View {
        let items = store.today?.watchlistRadar ?? []
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(
                    items.isEmpty ? "我的自选雷达" : "我的自选雷达 · \(items.count) 条触发",
                    systemImage: "dot.radiowaves.left.and.right"
                )
                .font(.subheadline.weight(.bold))
                .foregroundStyle(IcePalette.sky)
                Spacer()
                IcePillBadge(store.pushRules.enabled ? "推送已开" : "仅页内聚合", color: store.pushRules.enabled ? IcePalette.sage : IcePalette.sky)
            }

            if items.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("关注标的触发盘前异动、期权放量、公开目标价更新或关联冰析时，将第一时间在此聚合。")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                    HStack(spacing: 6) {
                        ForEach(store.watchlist.prefix(5), id: \.self) { sym in
                            Button {
                                store.openStock(sym)
                            } label: {
                                IcePillBadge(sym, color: IcePalette.sky)
                            }
                            .buttonStyle(.plain)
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
                                tickerAvatar(item.symbol, tone: item.tone)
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
                                            .foregroundStyle(IcePalette.inkSecondary)
                                    }
                                }
                            }
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)

                        if idx < min(items.count, 5) - 1 {
                            Divider().opacity(0.45)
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
                HStack(spacing: 6) {
                    Circle().fill(IcePalette.sky).frame(width: 7, height: 7)
                    Text("盘前焦点 · \(focus.moveCount) 只异动")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                }
                Spacer()
                if !focus.mood.isEmpty {
                    IcePillBadge(focus.mood, color: IcePalette.sky)
                }
            }

            Text(focus.headline)
                .font(.headline)
                .foregroundStyle(IcePalette.ink)

            if !focus.summary.isEmpty {
                Text(focus.summary)
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineLimit(3)
            }

            if !focus.highlights.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(focus.highlights) { item in
                            Button {
                                store.openStock(item.symbol)
                            } label: {
                                HStack(spacing: 5) {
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
                                .background(Color.white.opacity(0.72), in: Capsule(style: .continuous))
                                .overlay(Capsule(style: .continuous).strokeBorder(IcePalette.hairline, lineWidth: 1))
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
                                .foregroundStyle(IcePalette.ink)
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

    // MARK: - 5. Option Activity Radar

    private func optionRadarCard(_ radar: OptionRadarDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Circle().fill(IcePalette.aqua).frame(width: 7, height: 7)
                    Text("期权异动雷达 · Top \(min(radar.top.count, 5))")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                }
                Spacer()
                if let cp = radar.marketCp {
                    Text(String(format: "大盘 CP %.2f", cp))
                        .font(.caption.weight(.semibold))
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
                                tickerAvatar(item.symbol, tone: item.leanLabel.contains("Call") ? "bull" : item.leanLabel.contains("Put") ? "bear" : "flat")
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
                                        Text(String(format: "异动 %.1fx", volX))
                                            .font(.caption.weight(.bold))
                                            .monospacedDigit()
                                            .foregroundStyle(IcePalette.optionLeanColor(item.leanLabel))
                                    }
                                    IcePillBadge(item.biasDetail, color: IcePalette.optionLeanColor(item.leanLabel))
                                }
                            }
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)

                        if idx < min(radar.top.count, 5) - 1 {
                            Divider().opacity(0.45)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - 6. Public Ratings Brief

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
                        .padding(.vertical, 7)
                    }
                    .buttonStyle(.plain)

                    if idx < min(ratings.items.count, 4) - 1 {
                        Divider().opacity(0.45)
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

    private func tickerAvatar(_ symbol: String, tone: String) -> some View {
        let color = IcePalette.toneColor(tone)
        return Text(String(symbol.prefix(4)))
            .font(.system(size: 10, weight: .heavy, design: .rounded))
            .foregroundStyle(color == IcePalette.inkSecondary ? IcePalette.sky : color)
            .frame(width: 34, height: 34)
            .background(
                Circle().fill((color == IcePalette.inkSecondary ? IcePalette.sky : color).opacity(0.14))
            )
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
