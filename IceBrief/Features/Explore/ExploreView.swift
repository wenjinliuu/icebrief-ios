import SwiftUI

struct ExploreView: View {
    @Bindable var store: AppStore
    @State private var activeExternalURL: IdentifiableURL?

    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var segmentGridCols: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 11), count: type.isAccessibilitySize ? 1 : 2)
    }
    private var assetGridCols: [GridItem] { segmentGridCols }

    private let perspectiveOptions: [IceUnderlineTabBar<Int>.Option] = [
        .init(id: 0, title: "AI 产业链"),
        .init(id: 1, title: "宏观脉冲"),
        .init(id: 2, title: "行业板块"),
    ]

    var body: some View {
        NavigationStack(path: $store.explorePath) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                    Section {
                        if store.exploreState.isLoading && store.explore == nil {
                            ProgressView("正在同步 8 层产业链与宏观脉冲…")
                                .font(.footnote)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 56)
                        } else if let err = store.exploreState.errorMessage, store.explore == nil {
                            exploreErrorView(err)
                        } else if let data = store.explore {
                            VStack(alignment: .leading, spacing: 0) {
                                if store.activeExploreTab == 0 {
                                    aiChainContent(data)
                                } else if store.activeExploreTab == 1 {
                                    macroPulseContent(data.macroPulse)
                                } else {
                                    sectorsContent(data.sectors)
                                }
                            }
                        }

                        Text(store.explore?.disclaimer ?? AppConfig.complianceDisclaimer)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkTertiary)
                            .lineSpacing(3)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 18)
                    } header: {
                        IceUnderlineTabBar(
                            selection: $store.activeExploreTab,
                            options: perspectiveOptions
                        )
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("explore_perspective_picker")
                    }
                }
            }
            .background(Color.white.ignoresSafeArea())
            .scrollIndicators(.hidden)
            .refreshable {
                await store.loadExplore(forceRefresh: true)
            }
            .navigationTitle("探索")
            .toolbarTitleDisplayMode(.large)
            .task {
                if store.explore == nil {
                    await store.loadExplore()
                }
                applyPendingDrillIfNeeded()
            }
            .onChange(of: store.activeExploreSegment) { _, _ in
                applyPendingDrillIfNeeded()
            }
            .navigationDestination(for: ExploreSegmentDTO.self) { segment in
                SegmentDetailView(segment: segment, store: store)
            }
            .navigationDestination(for: SectorTopicDTO.self) { sector in
                SectorTopicDetailView(
                    sector: sector,
                    layers: store.explore?.layers ?? [],
                    store: store,
                    onSelectSegment: { seg in store.explorePath.append(seg) }
                )
            }
            .navigationDestination(for: StockRoute.self) { route in
                StockHubView(symbol: route.symbol, store: store)
            }
            .navigationDestination(for: CrossAssetRoute.self) { route in
                CrossAssetDetailView(route: route, store: store)
            }
            .sheet(item: $activeExternalURL) { item in
                SafariSheetView(url: item.url)
                    .ignoresSafeArea()
            }
        }
    }

    private func applyPendingDrillIfNeeded() {
        guard let target = store.activeExploreSegment,
              let layers = store.explore?.layers,
              let seg = ExploreFilterEngine.findSegment(named: target, in: layers) else {
            return
        }
        store.activeExploreSegment = nil
        store.explorePath.append(seg)
    }

    private func exploreErrorView(_ message: String) -> some View {
        IceEmptyStateView(
            icon: .wifiAlert,
            title: "探索数据加载失败",
            description: message,
            hue: .crimson,
            actionTitle: "重新加载"
        ) {
            Task { await store.loadExplore(forceRefresh: true) }
        }
        .padding(.vertical, 52)
    }

    // MARK: - Tab 0: AI 8-Layer Chain

    @ViewBuilder
    private func aiChainContent(_ data: ExploreResponseDTO) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 8) {
                IceGlyph(.cpu, hue: .sky, container: .square(26))
                Text("\(data.totalLayers) 层 · \(data.totalSegments) 环节 · \(data.totalTickers) 标的")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.inkSecondary)
                Spacer()
                if !store.followedSegments.isEmpty {
                    IcePillBadge("已关注 \(store.followedSegments.count)", color: IcePalette.aqua)
                }
                if store.activeExploreLayer != nil {
                    Button("查看全部层") {
                        withAnimation(reduceMotion ? nil : IceSpring.liquid) { store.activeExploreLayer = nil }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                    .buttonStyle(.plain)
                }
            }

            ChainHeatMap(layers: data.layers, selection: $store.activeExploreLayer)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ai_chain_thermal_band")

        IceSectionBand()

        let visibleSegs = ExploreFilterEngine.visibleSegments(
            in: data.layers,
            selectedLayer: store.activeExploreLayer
        )
        LazyVGrid(columns: segmentGridCols, spacing: 11) {
            ForEach(visibleSegs) { seg in
                ExploreSegmentCardView(
                    segment: seg,
                    isFollowed: store.isFollowingSegment(seg.segment),
                    onTap: { store.explorePath.append(seg) },
                    onToggleFollow: { store.toggleFollowSegment(seg.segment) }
                )
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .animation(reduceMotion ? nil : IceSpring.liquid, value: store.activeExploreLayer)

        if !data.macroPulse.polymarketMacro.isEmpty {
            IceSectionBand()
            PolymarketSectionView(
                events: Array(data.macroPulse.polymarketMacro.prefix(2)),
                title: "宏观预测脉冲"
            ) { url in
                activeExternalURL = IdentifiableURL(url)
            }
        }
    }

    // MARK: - Tab 1: Macro Pulse + Official Macro Dashboard

    @ViewBuilder
    private func macroPulseContent(_ pulse: MacroPulseDTO) -> some View {
        if let official = pulse.officialMacro,
           official.liquidity?.netLiquidityT != nil
            || official.yieldCurve != nil
            || official.fundamentals?.cpiYoy != nil
            || official.fundamentals?.corePceYoy != nil
            || official.fundamentals?.unemploymentRate != nil
            || !(official.calendar ?? []).isEmpty {
            OfficialMacroDashboardSection(macro: official)
        }
        if !pulse.polymarketMacro.isEmpty {
            IceSectionBand()
            PolymarketSectionView(events: pulse.polymarketMacro, title: "Polymarket 宏观赔率") { url in
                activeExternalURL = IdentifiableURL(url)
            }
        }
        if !pulse.polymarketTopics.isEmpty {
            IceSectionBand()
            PolymarketSectionView(events: pulse.polymarketTopics, title: "热点标的事件赔率") { url in
                activeExternalURL = IdentifiableURL(url)
            }
        }
        IceSectionBand()
        macroAssetsSection(pulse)
        if !pulse.asiaIndices.isEmpty || !pulse.asiaSummary.isEmpty {
            IceSectionBand()
            asiaIndicesSection(pulse)
        }
    }

    // MARK: - Tab 2: Sectors

    @ViewBuilder
    private func sectorsContent(_ sectors: [SectorTopicDTO]) -> some View {
        ForEach(Array(sectors.enumerated()), id: \.element.id) { idx, sector in
            ExploreSectorRowView(sector: sector) {
                store.explorePath.append(sector)
            }
            if idx < sectors.count - 1 {
                IceSectionBand()
            }
        }
    }

    private func macroAssetsSection(_ pulse: MacroPulseDTO) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            IceSectionHeader("跨资产与利率信用", accent: .aqua, icon: .globe, trailingTitle: "公开延迟参考")

            LazyVGrid(columns: assetGridCols, spacing: 10) {
                ForEach(pulse.crossAssets) { a in
                    Button {
                        store.openCrossAsset(a)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2.5) {
                                Text(a.name)
                                    .font(.caption)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                Text(a.displayValue)
                                    .font(.subheadline.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(IcePalette.ink)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2.5) {
                                IcePillBadge(a.deltaText, color: IcePalette.toneColor(a.tone))
                                Text("看 K 线 ›")
                                    .font(.system(size: 9.5, weight: .medium))
                                    .foregroundStyle(IcePalette.inkTertiary)
                            }
                        }
                        .padding(11)
                        .iceSubTile(cornerRadius: 12)
                        .contentShape(Rectangle())
                    }
                    .iceCrystallinePress(scale: 0.97)
                }
            }

            if let rates = pulse.rates {
                IceHairline()
                HStack(spacing: 0) {
                    if let u2 = rates.us2y?.value {
                        rateColumn("2Y 美债", String(format: "%.2f%%", u2))
                    }
                    if let sp = rates.spread2s10s {
                        rateColumn("2s10s", String(format: "%+.2f%%", sp))
                    }
                    if let hy = rates.hyOas?.value {
                        rateColumn("HY 利差", String(format: "%.2f%%", hy))
                    }
                    if let t10 = rates.t10yie?.value {
                        rateColumn("通胀预期", String(format: "%.2f%%", t10))
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
    }

    private func rateColumn(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(IcePalette.inkTertiary)
            Text(value)
                .font(.footnote.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(IcePalette.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func asiaIndicesSection(_ pulse: MacroPulseDTO) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader("亚盘与跨区联动", accent: .sky)
                .padding(.horizontal, 16)
            if !pulse.asiaSummary.isEmpty {
                Text(pulse.asiaSummary)
                    .font(.footnote)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineSpacing(3)
                    .padding(.horizontal, 16)
            }
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(pulse.asiaIndices) { idx in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(idx.name)
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkSecondary)
                            Text(IceFormat.signedPercent(idx.changePct, digits: 2))
                                .font(.footnote.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle((idx.changePct ?? 0) >= 0 ? IcePalette.sage : IcePalette.coral)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .iceSubTile(cornerRadius: 11)
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.vertical, 16)
    }
}

// MARK: - Lightweight Hairline Grid Tile with Same-Hue Thermal Accent

private struct ExploreSegmentCardView: View {
    let segment: ExploreSegmentDTO
    let isFollowed: Bool
    let onTap: () -> Void
    let onToggleFollow: () -> Void

    private var previewTickers: [SegmentTickerDTO] {
        let core = segment.members.filter { $0.tier == "core" }.prefix(3)
        return core.isEmpty ? Array(segment.members.prefix(3)) : Array(core)
    }

    var body: some View {
        let hue = segment.hasReading ? IcePalette.hue(forTemperature: segment.temperature) : .slate

        VStack(alignment: .leading, spacing: 10) {
            Capsule(style: .continuous)
                .fill(hue.toneGradient)
                .frame(width: 34, height: 3.5)
                .accessibilityHidden(true)

            Button(action: onTap) {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(segment.segment)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        Text(segment.heatLabel)
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(hue.ink)
                    }

                    HStack(spacing: 6) {
                        ForEach(previewTickers) { m in
                            StockLogoView(symbol: m.symbol, size: 24)
                        }
                        if previewTickers.count <= 2, let first = previewTickers.first {
                            Text(first.symbol)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                    }

                    if let view = segment.researchView, !view.isEmpty {
                        Text(view)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineSpacing(2)
                            .lineLimit(2)
                    } else {
                        HStack(spacing: 6) {
                            if let med = segment.premarketMedPct {
                                Text("盘前 \(IceFormat.signedPercent(med))")
                                    .font(.caption.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(med >= 0 ? IcePalette.sage : IcePalette.coral)
                            }
                            if let lean = segment.optionLeanLabel {
                                Text(lean)
                                    .font(.caption)
                                    .foregroundStyle(IcePalette.optionLeanColor(lean))
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            IceHairline()

            HStack(spacing: 6) {
                Text("核心 \(segment.coreCount) · 关联 \(segment.edgeCount)")
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.inkTertiary)
                Spacer()
                Button(action: onToggleFollow) {
                    Image(systemName: isFollowed ? "star.fill" : "star")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(isFollowed ? IcePalette.sky : IcePalette.inkTertiary)
                        .symbolEffect(.bounce, value: isFollowed)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: isFollowed)
                .accessibilityLabel(isFollowed ? "取消关注 \(segment.segment)" : "关注 \(segment.segment)")
            }
        }
        .frame(maxWidth: .infinity, minHeight: 142, alignment: .topLeading)
        .padding(13)
        .background(IcePalette.subSurface.opacity(0.65), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(IcePalette.hairline, lineWidth: 0.75)
        )
    }
}

private struct PolymarketSectionView: View {
    let events: [PolymarketEventDTO]
    let title: String
    let onOpenURL: (URL) -> Void

    private func formatVolume24h(_ vol: Double) -> String? {
        guard vol >= 1_000 else { return nil }
        if vol >= 1_000_000 { return String(format: "24h $%.1fM", vol / 1_000_000) }
        return String(format: "24h $%.0fK", vol / 1_000)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            IceSectionHeader(title, accent: .indigo, trailingTitle: "Polymarket")
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 6)

            ForEach(Array(events.enumerated()), id: \.element.id) { idx, ev in
                let prob = min(max((ev.leadProb ?? 0) / 100.0, 0), 1)
                let outcomes = (ev.outcomes ?? []).filter { $0.prob != nil }

                Button {
                    if let raw = ev.url, let u = URL(string: raw) { onOpenURL(u) }
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top, spacing: 6) {
                            IcePillBadge(ev.tag, color: IcePalette.indigo)
                            Text(ev.displayTitle)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(IcePalette.ink)
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)
                            Spacer(minLength: 6)
                            VStack(alignment: .trailing, spacing: 2) {
                                if let p = ev.leadProb {
                                    Text(String(format: "%.1f%%", p))
                                        .font(.subheadline.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.indigo)
                                }
                                if let chg = ev.chg24h, abs(chg) >= 0.1 {
                                    Text("\(chg >= 0 ? "↗" : "↘") \(String(format: "%.1fpp", abs(chg)))")
                                        .font(.system(size: 11, weight: .bold))
                                        .monospacedDigit()
                                        .foregroundStyle(chg >= 0 ? IcePalette.sage : IcePalette.coral)
                                }
                            }
                        }

                        if outcomes.count >= 2 {
                            VStack(spacing: 6) {
                                ForEach(Array(outcomes.prefix(3).enumerated()), id: \.element.id) { oIdx, outcome in
                                    let op = min(max((outcome.prob ?? 0) / 100.0, 0), 1)
                                    let barHue: IceHue = oIdx == 0 ? .sky : (oIdx == 1 ? .indigo : .slate)
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack {
                                            Text(outcome.displayLabel)
                                                .font(.caption.weight(oIdx == 0 ? .semibold : .regular))
                                                .foregroundStyle(oIdx == 0 ? IcePalette.ink : IcePalette.inkSecondary)
                                                .lineLimit(1)
                                            Spacer()
                                            Text(String(format: "%.1f%%", outcome.prob ?? 0))
                                                .font(.caption.weight(.bold))
                                                .monospacedDigit()
                                                .foregroundStyle(oIdx == 0 ? IcePalette.sky : IcePalette.inkSecondary)
                                        }
                                        IceProgressBar(progress: op, hue: barHue, height: oIdx == 0 ? 6 : 4.5)
                                    }
                                }
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 4) {
                                if !ev.displayLeadLabel.isEmpty {
                                    Text("领跑选项：\(ev.displayLeadLabel)")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(IcePalette.inkSecondary)
                                        .lineLimit(1)
                                }
                                IceProgressBar(progress: prob, hue: .sky, height: 6)
                            }
                        }

                        HStack(spacing: 8) {
                            if !ev.displaySummary.isEmpty {
                                Text(ev.displaySummary)
                                    .font(.caption)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            if let volText = formatVolume24h(ev.vol24h) {
                                Text(volText)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(IcePalette.inkTertiary)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if idx < events.count - 1 {
                    IceHairline(insetLeading: 16)
                }
            }
        }
        .padding(.bottom, 8)
    }
}

private struct ExploreSectorRowView: View {
    let sector: SectorTopicDTO
    let onTap: () -> Void

    var body: some View {
        let hue = IcePalette.hue(forTemperature: sector.temperature)
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    IceGlyph(.chartPie, hue: hue, container: .square(30))
                        .padding(.top, 1)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(sector.title)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                        Text(sector.subtitle)
                            .font(.footnote)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 8)
                    IcePillBadge(
                        "\(IceFormat.temperature(sector.temperature, decimals: 0)) \(sector.band)",
                        color: hue.ink
                    )
                }
                .padding(.horizontal, 16)

                if !sector.tickers.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: 7) {
                            ForEach(sector.tickers.prefix(8), id: \.self) { sym in
                                HStack(spacing: 5) {
                                    StockLogoView(symbol: sym, size: 19)
                                    Text(sym)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(IcePalette.ink)
                                }
                                .padding(.horizontal, 9.5)
                                .padding(.vertical, 5.5)
                                .iceSubTile(cornerRadius: 9)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .scrollIndicators(.hidden)
                }

                HStack {
                    Text("关联公开冰析 \(sector.digestCount) 篇")
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                    Spacer()
                    HStack(spacing: 3) {
                        Text("查看专题")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                }
                .padding(.horizontal, 16)
            }
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 26-Segment Drill-Down Page

struct SegmentDetailView: View {
    let segment: ExploreSegmentDTO
    @Bindable var store: AppStore
    @State private var tierFilter: ExploreTierFilter = .all
    @State private var activeFlashURL: IdentifiableURL?

    private var filteredMembers: [SegmentTickerDTO] {
        ExploreFilterEngine.filterMembers(segment.members, tier: tierFilter)
    }

    private var relatedFlashes: [FlashItemDTO] {
        let pool = !store.flashes.isEmpty ? store.flashes : (store.today?.flashes ?? [])
        return pool.filter { $0.resolvedSegments.contains(segment.segment) }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        IcePillBadge(segment.layer, color: IcePalette.wisteria)
                        IcePillBadge(
                            segment.hasReading ? segment.heatLabel + " " + segment.band : "—",
                            color: IcePalette.thermalColor(for: segment.temperature)
                        )
                        Spacer()
                        if let lean = segment.optionLeanLabel {
                            IcePillBadge(lean, color: IcePalette.optionLeanColor(lean))
                        }
                    }

                    HStack(spacing: 20) {
                        if let med = segment.premarketMedPct {
                            metricChip("盘前中位", IceFormat.signedPercent(med), med >= 0 ? IcePalette.sage : IcePalette.coral)
                        }
                        if let heat = segment.optionHeatX {
                            metricChip("期权热度", String(format: "%.1fx", heat), IcePalette.sky)
                        }
                        if let cp = segment.optionCp {
                            metricChip("环节 CP", String(format: "%.2f", cp), IcePalette.indigo)
                        }
                    }

                    if let view = segment.researchView, !view.isEmpty {
                        Text(view)
                            .font(.footnote)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineSpacing(3)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)

                if !relatedFlashes.isEmpty {
                    IceSectionBand()
                    VStack(alignment: .leading, spacing: 0) {
                        IceSectionHeader("本环节实时资讯 · \(relatedFlashes.count)", accent: .sky)
                            .padding(.horizontal, 16)
                            .padding(.top, 16)
                            .padding(.bottom, 6)

                        ForEach(Array(relatedFlashes.prefix(4).enumerated()), id: \.element.id) { idx, fl in
                            Button {
                                if let raw = fl.url, let u = URL(string: raw) {
                                    activeFlashURL = IdentifiableURL(u)
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        IcePillBadge(
                                            fl.resolvedSourceCount > 1 ? "\(fl.resolvedSourceCount) 源共振" : fl.sourceKindLabel,
                                            color: fl.tier == "P0" ? IcePalette.coral : IcePalette.sky
                                        )
                                        Text(fl.source)
                                            .font(.caption)
                                            .foregroundStyle(IcePalette.inkSecondary)
                                        Spacer()
                                        Text(fl.timeLabel)
                                            .font(.caption)
                                            .monospacedDigit()
                                            .foregroundStyle(IcePalette.inkTertiary)
                                    }
                                    Text(fl.headlineZh ?? fl.headline)
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(IcePalette.ink)
                                        .multilineTextAlignment(.leading)
                                        .lineLimit(2)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 11)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(fl.url == nil)

                            if idx < min(relatedFlashes.count, 4) - 1 {
                                IceHairline(insetLeading: 16)
                            }
                        }
                    }
                    .padding(.bottom, 6)
                }

                IceSectionBand()

                IceLiquidFilterStrip(
                    items: ExploreTierFilter.allCases,
                    selection: $tierFilter,
                    accent: IcePalette.sky
                ) { filterTitle($0) }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 8)

                if filteredMembers.isEmpty {
                    Text("当前分层下暂无标的")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .padding(.vertical, 32)
                        .frame(maxWidth: .infinity)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(filteredMembers.enumerated()), id: \.element.id) { idx, member in
                            Button {
                                store.openStock(member.symbol)
                            } label: {
                                HStack(spacing: 12) {
                                    StockLogoView(symbol: member.symbol, size: 36)
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(member.symbol)
                                                .font(.subheadline.weight(.bold))
                                                .foregroundStyle(IcePalette.ink)
                                            tierBadge(member.tier)
                                            if let g = member.globalCode {
                                                Text(g)
                                                    .font(.caption)
                                                    .foregroundStyle(IcePalette.inkTertiary)
                                            }
                                        }
                                        Text(member.name)
                                            .font(.caption)
                                            .foregroundStyle(IcePalette.inkSecondary)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 3) {
                                        if let chg = member.changePct {
                                            Text(IceFormat.signedPercent(chg))
                                                .font(.subheadline.weight(.bold))
                                                .monospacedDigit()
                                                .foregroundStyle(chg >= 0 ? IcePalette.sage : IcePalette.coral)
                                        } else if let price = member.price {
                                            Text(String(format: "$%.2f", price))
                                                .font(.subheadline.weight(.semibold))
                                                .monospacedDigit()
                                                .foregroundStyle(IcePalette.ink)
                                        } else {
                                            Text("详情")
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(IcePalette.sky)
                                        }
                                        if let lean = member.optionLeanLabel, let volX = member.optionVolX {
                                            Text(String(format: "%.1fx · %@", volX, lean))
                                                .font(.caption)
                                                .monospacedDigit()
                                                .foregroundStyle(IcePalette.optionLeanColor(lean))
                                        }
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if idx < filteredMembers.count - 1 {
                                IceHairline(insetLeading: 64)
                            }
                        }
                    }
                    .padding(.bottom, 22)
                }
            }
        }
        .background(Color.white.ignoresSafeArea())
        .scrollIndicators(.hidden)
        .navigationTitle(segment.segment)
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                let followed = store.isFollowingSegment(segment.segment)
                Button {
                    store.toggleFollowSegment(segment.segment)
                } label: {
                    Label(followed ? "已关注" : "关注", systemImage: followed ? "star.fill" : "star")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(followed ? IcePalette.amber : IcePalette.sky)
                        .symbolEffect(.bounce, value: followed)
                }
                .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: followed)
            }
        }
        .sheet(item: $activeFlashURL) { item in
            SafariSheetView(url: item.url)
                .ignoresSafeArea()
        }
    }

    private func filterTitle(_ f: ExploreTierFilter) -> String {
        switch f {
        case .all: return "全部 \(segment.members.count)"
        case .core: return "核心 \(segment.coreCount)"
        case .edge: return "关联 \(segment.edgeCount)"
        case .cross: return "跨界 \(segment.crossCount)"
        }
    }

    private func tierBadge(_ tier: String) -> some View {
        switch tier.lowercased() {
        case "core": return IcePillBadge("核心", color: IcePalette.sky)
        case "edge": return IcePillBadge("关联", color: IcePalette.aqua)
        default: return IcePillBadge("跨界", color: IcePalette.wisteria)
        }
    }

    private func metricChip(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(IcePalette.inkTertiary)
            Text(value)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(color)
        }
    }
}

// MARK: - Sector Topic Detail Page

struct SectorTopicDetailView: View {
    let sector: SectorTopicDTO
    let layers: [ExploreLayerDTO]
    @Bindable var store: AppStore
    let onSelectSegment: (ExploreSegmentDTO) -> Void

    private var relatedSegments: [ExploreSegmentDTO] {
        layers
            .filter { sector.layerKeys.contains($0.layer) }
            .flatMap(\.segments)
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        IcePillBadge(
                            "\(IceFormat.temperature(sector.temperature, decimals: 0)) \(sector.band)",
                            color: IcePalette.thermalColor(for: sector.temperature)
                        )
                        Spacer()
                        Text("\(relatedSegments.count) 个细分环节")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                    Text(sector.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(4)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)

                if !sector.tickers.isEmpty {
                    IceSectionBand()
                    VStack(alignment: .leading, spacing: 12) {
                        IceSectionHeader("核心观察标的", accent: .sky)
                        let cols = Array(repeating: GridItem(.flexible(), spacing: 9), count: 3)
                        LazyVGrid(columns: cols, spacing: 9) {
                            ForEach(sector.tickers, id: \.self) { sym in
                                Button {
                                    store.openStock(sym)
                                } label: {
                                    HStack(spacing: 6) {
                                        StockLogoView(symbol: sym, size: 22)
                                        Text(sym)
                                            .font(.footnote.weight(.bold))
                                            .foregroundStyle(IcePalette.ink)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .iceSubTile(cornerRadius: 11)
                                }
                                .iceCrystallinePress()
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                }

                if !relatedSegments.isEmpty {
                    IceSectionBand()
                    VStack(alignment: .leading, spacing: 0) {
                        IceSectionHeader("所属细分环节", accent: .aqua)
                            .padding(.horizontal, 16)
                            .padding(.top, 16)
                            .padding(.bottom, 6)

                        ForEach(Array(relatedSegments.enumerated()), id: \.element.id) { idx, seg in
                            Button {
                                onSelectSegment(seg)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(seg.segment)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(IcePalette.ink)
                                        Text("\(seg.layer) · 核心 \(seg.coreCount) · 关联 \(seg.edgeCount)")
                                            .font(.caption)
                                            .foregroundStyle(IcePalette.inkSecondary)
                                    }
                                    Spacer()
                                    Text(seg.heatLabel)
                                        .font(.subheadline.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.thermalColor(for: seg.temperature))
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(IcePalette.inkTertiary)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 13)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if idx < relatedSegments.count - 1 {
                                IceHairline(insetLeading: 16)
                            }
                        }
                    }
                    .padding(.bottom, 22)
                }
            }
        }
        .background(Color.white.ignoresSafeArea())
        .scrollIndicators(.hidden)
        .navigationTitle(sector.title)
        .toolbarTitleDisplayMode(.inline)
    }
}

extension ExploreSegmentDTO: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

extension SectorTopicDTO: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
