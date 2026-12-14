import SwiftUI

struct ExploreView: View {
    @Bindable var store: AppStore
    @State private var selectedSegment: ExploreSegmentDTO?
    @State private var selectedSector: SectorTopicDTO?
    @State private var activeExternalURL: IdentifiableURL?

    private let layerGridCols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
    private let segmentGridCols = Array(repeating: GridItem(.flexible(), spacing: 11), count: 2)
    private let assetGridCols = Array(repeating: GridItem(.flexible(), spacing: 10), count: 2)

    private let perspectiveOptions: [IceLiquidSegmentedBar<Int>.Option] = [
        .init(id: 0, title: "AI 产业链"),
        .init(id: 1, title: "宏观脉冲"),
        .init(id: 2, title: "行业板块"),
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                IceFrostBackground()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        headerTelemetryStrip

                        IceLiquidSegmentedBar(
                            selection: $store.activeExploreTab,
                            options: perspectiveOptions
                        )
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("explore_perspective_picker")

                        if store.exploreState.isLoading && store.explore == nil {
                            ProgressView("正在同步 8 层产业链与宏观脉冲…")
                                .font(.footnote)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 44)
                        } else if let err = store.exploreState.errorMessage, store.explore == nil {
                            exploreErrorCard(err)
                        } else if let data = store.explore {
                            if store.activeExploreTab == 0 {
                                aiThermalBandSection(data)

                                let visibleSegs = ExploreFilterEngine.visibleSegments(
                                    in: data.layers,
                                    selectedLayer: store.activeExploreLayer
                                )
                                LazyVGrid(columns: segmentGridCols, spacing: 11) {
                                    ForEach(visibleSegs) { seg in
                                        ExploreSegmentCardView(
                                            segment: seg,
                                            isFollowed: store.isFollowingSegment(seg.segment),
                                            onTap: { selectedSegment = seg },
                                            onToggleFollow: { store.toggleFollowSegment(seg.segment) }
                                        )
                                    }
                                }
                                .animation(IceSpring.liquid, value: store.activeExploreLayer)

                                if !data.macroPulse.polymarketMacro.isEmpty {
                                    PolymarketSectionView(
                                        events: Array(data.macroPulse.polymarketMacro.prefix(2)),
                                        title: "宏观与预测市场脉冲"
                                    ) { url in
                                        activeExternalURL = IdentifiableURL(url)
                                    }
                                }
                            } else if store.activeExploreTab == 1 {
                                let pulse = data.macroPulse
                                if !pulse.polymarketMacro.isEmpty {
                                    PolymarketSectionView(events: pulse.polymarketMacro, title: "Polymarket 宏观赔率") { url in
                                        activeExternalURL = IdentifiableURL(url)
                                    }
                                }
                                if !pulse.polymarketTopics.isEmpty {
                                    PolymarketSectionView(events: pulse.polymarketTopics, title: "热点标的事件赔率") { url in
                                        activeExternalURL = IdentifiableURL(url)
                                    }
                                }
                                macroAssetsSection(pulse)
                                if let officialMacro = pulse.officialMacro {
                                    OfficialMacroDashboardSection(macro: officialMacro)
                                }
                                if !pulse.asiaIndices.isEmpty || !pulse.asiaSummary.isEmpty {
                                    asiaIndicesSection(pulse)
                                }
                            } else {
                                LazyVStack(spacing: 12) {
                                    ForEach(data.sectors) { sector in
                                        ExploreSectorCardView(sector: sector) {
                                            selectedSector = sector
                                        }
                                    }
                                }
                            }
                        }

                        Text(store.explore?.disclaimer ?? AppConfig.complianceDisclaimer)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkTertiary)
                            .lineSpacing(3)
                            .padding(.horizontal, 2)
                            .padding(.bottom, 20)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                }
                .scrollIndicators(.hidden)
                .scrollEdgeEffectStyle(.soft, for: .all)
                .refreshable {
                    await store.loadExplore(forceRefresh: true)
                }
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
            .navigationDestination(item: $selectedSegment) { segment in
                SegmentDetailView(segment: segment, store: store)
            }
            .navigationDestination(item: $selectedSector) { sector in
                SectorTopicDetailView(
                    sector: sector,
                    layers: store.explore?.layers ?? [],
                    store: store,
                    onSelectSegment: { seg in selectedSegment = seg }
                )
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
        selectedSegment = seg
    }

    // MARK: - Top Telemetry Strip

    private var headerTelemetryStrip: some View {
        HStack(spacing: 8) {
            if let data = store.explore {
                Text("\(data.totalLayers) 层 · \(data.totalSegments) 环节 · \(data.totalTickers) 标的")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.inkSecondary)
            } else {
                Text("AI 8 层产业链真源")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.inkSecondary)
            }
            Spacer()
            if !store.followedSegments.isEmpty {
                IcePillBadge("已关注 \(store.followedSegments.count)", color: IcePalette.amber)
            }
            if store.exploreState.isStale {
                IcePillBadge("缓存", color: IcePalette.amber)
            }
        }
    }

    private func exploreErrorCard(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("探索数据加载失败", systemImage: "wifi.exclamationmark")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(IcePalette.coral)
            Text(message)
                .font(.footnote)
                .foregroundStyle(IcePalette.inkSecondary)
            Button("重新加载") {
                Task { await store.loadExplore(forceRefresh: true) }
            }
            .buttonStyle(.glassProminent)
            .tint(IcePalette.sky)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - AI 8-Layer Thermal Ridge

    private func aiThermalBandSection(_ data: ExploreResponseDTO) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader(
                "AI 8 层全景冰温带",
                trailingTitle: store.activeExploreLayer != nil ? "查看全部层" : "点选过滤",
                trailingAction: store.activeExploreLayer != nil ? {
                    withAnimation(IceSpring.liquid) {
                        store.activeExploreLayer = nil
                    }
                } : nil
            )

            LazyVGrid(columns: layerGridCols, spacing: 8) {
                ForEach(data.layers) { layer in
                    let isSelected = store.activeExploreLayer == layer.layer
                    let color = IcePalette.thermalColor(for: layer.temperature)
                    Button {
                        withAnimation(IceSpring.liquid) {
                            store.activeExploreLayer = isSelected ? nil : layer.layer
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(shortLayerName(layer.layer))
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(isSelected ? Color.white : IcePalette.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)

                            HStack(alignment: .firstTextBaseline, spacing: 2) {
                                Text("\(Int(layer.temperature.rounded()))°")
                                    .font(.subheadline.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(isSelected ? Color.white : color)
                                Spacer(minLength: 0)
                            }

                            // 底部微光温标条
                            Capsule(style: .continuous)
                                .fill(isSelected ? Color.white.opacity(0.85) : color.opacity(0.75))
                                .frame(height: 3)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 10)
                        .background {
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .fill(isSelected ? IcePalette.sky : Color.white)
                                .shadow(
                                    color: (isSelected ? IcePalette.sky : Color(red: 13 / 255, green: 48 / 255, blue: 88 / 255))
                                        .opacity(isSelected ? 0.22 : 0.035),
                                    radius: isSelected ? 10 : 6,
                                    x: 0,
                                    y: 3
                                )
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .strokeBorder(
                                    isSelected ? Color.clear : IcePalette.hairline.opacity(0.95),
                                    lineWidth: 0.75
                                )
                        )
                    }
                    .iceCrystallinePress(scale: 0.96)
                }
            }
            .sensoryFeedback(.selection, trigger: store.activeExploreLayer)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ai_chain_thermal_band")
    }

    private func shortLayerName(_ name: String) -> String {
        switch name {
        case "服务器与数据中心": return "服务器"
        case "应用与端侧": return "应用端侧"
        case "医疗健康": return "医疗 AI"
        default: return name
        }
    }

    // MARK: - Macro Sections

    private func macroAssetsSection(_ pulse: MacroPulseDTO) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("跨资产与利率信用", trailingTitle: "公开延迟参考")

            VStack(alignment: .leading, spacing: 14) {
                LazyVGrid(columns: assetGridCols, spacing: 10) {
                    ForEach(pulse.crossAssets) { a in
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(a.name)
                                    .font(.caption)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                Text(a.displayValue)
                                    .font(.subheadline.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(IcePalette.ink)
                            }
                            Spacer()
                            IcePillBadge(a.deltaText, color: IcePalette.toneColor(a.tone))
                        }
                        .padding(11)
                        .iceSubTile(cornerRadius: 13)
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
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 20, padding: 16)
        }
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
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("亚盘与跨区联动")

            VStack(alignment: .leading, spacing: 12) {
                if !pulse.asiaSummary.isEmpty {
                    Text(pulse.asiaSummary)
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(3)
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
                            .iceSubTile(cornerRadius: 12)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 20, padding: 16)
        }
    }
}

// MARK: - Editorial Segment Card (O(1) Shadow + Star Bounce + Real Logos)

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
        let tempColor = IcePalette.thermalColor(for: segment.temperature)

        VStack(alignment: .leading, spacing: 10) {
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(segment.segment)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        Text("\(Int(segment.temperature.rounded()))°")
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(tempColor)
                    }

                    HStack(spacing: 6) {
                        ForEach(previewTickers) { m in
                            StockLogoView(symbol: m.symbol, size: 25)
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
                        .foregroundStyle(isFollowed ? IcePalette.amber : IcePalette.inkTertiary)
                        .symbolEffect(.bounce, value: isFollowed)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: isFollowed)
                .accessibilityLabel(isFollowed ? "取消关注 \(segment.segment)" : "关注 \(segment.segment)")
            }
        }
        .frame(maxWidth: .infinity, minHeight: 142, alignment: .topLeading)
        .iceGlassCard(cornerRadius: 20, padding: 14)
    }
}

// MARK: - Polymarket Editorial Plate (告别套娃小盒)

private struct PolymarketSectionView: View {
    let events: [PolymarketEventDTO]
    let title: String
    let onOpenURL: (URL) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader(title, trailingTitle: "Polymarket")

            VStack(spacing: 0) {
                ForEach(Array(events.enumerated()), id: \.element.id) { idx, ev in
                    let prob = min(max((ev.leadProb ?? 0) / 100.0, 0), 1)
                    Button {
                        if let raw = ev.url, let u = URL(string: raw) {
                            onOpenURL(u)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 7) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                IcePillBadge(ev.tag, color: IcePalette.indigo)
                                Text(ev.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(IcePalette.ink)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                if let p = ev.leadProb {
                                    Text(String(format: "%.1f%%", p))
                                        .font(.subheadline.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.indigo)
                                }
                                if let chg = ev.chg24h, abs(chg) >= 0.1 {
                                    Text(String(format: "%+.1fpp", chg))
                                        .font(.caption.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(chg >= 0 ? IcePalette.sage : IcePalette.coral)
                                }
                            }

                            IceProgressBar(progress: prob, color: IcePalette.sky, height: 5)

                            Text(ev.summary)
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 13)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if idx < events.count - 1 {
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

private struct ExploreSectorCardView: View {
    let sector: SectorTopicDTO
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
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
                        "\(Int(sector.temperature.rounded()))° \(sector.band)",
                        color: IcePalette.thermalColor(for: sector.temperature)
                    )
                }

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
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .iceSubTile(cornerRadius: 10)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }

                IceHairline()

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
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 20, padding: 16)
        }
        .iceCrystallinePress()
    }
}

// MARK: - 26-Segment Drill-Down Page (Liquid Glass Tier Filter + Editorial List)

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
        ZStack {
            IceFrostBackground(temperature: segment.temperature)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    // 顶部光学摘要舞台
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            IcePillBadge(segment.layer, color: IcePalette.wisteria)
                            IcePillBadge(
                                "\(Int(segment.temperature.rounded()))° \(segment.band)",
                                color: IcePalette.thermalColor(for: segment.temperature)
                            )
                            Spacer()
                            if let lean = segment.optionLeanLabel {
                                IcePillBadge(lean, color: IcePalette.optionLeanColor(lean))
                            }
                        }

                        HStack(spacing: 18) {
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
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .iceHeroCard(cornerRadius: 22, padding: 18, accent: IcePalette.thermalColor(for: segment.temperature))

                    if !relatedFlashes.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            IceSectionHeader("本环节实时资讯 · \(relatedFlashes.count)")

                            VStack(spacing: 0) {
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
                                        .padding(.vertical, 11)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(fl.url == nil)

                                    if idx < min(relatedFlashes.count, 4) - 1 {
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

                    // iOS 26 Liquid Glass 分层筛选轨
                    IceLiquidFilterStrip(
                        items: ExploreTierFilter.allCases,
                        selection: $tierFilter,
                        accent: IcePalette.sky
                    ) { filterTitle($0) }

                    VStack(spacing: 0) {
                        if filteredMembers.isEmpty {
                            Text("当前分层下暂无标的")
                                .font(.footnote)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .padding(.vertical, 24)
                                .frame(maxWidth: .infinity)
                        } else {
                            ForEach(Array(filteredMembers.enumerated()), id: \.element.id) { idx, member in
                                Button {
                                    store.openStock(member.symbol)
                                } label: {
                                    HStack(spacing: 11) {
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
                                    .padding(.vertical, 11)
                                }
                                .buttonStyle(.plain)

                                if idx < filteredMembers.count - 1 {
                                    IceHairline(insetLeading: 47)
                                }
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
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
            }
            .scrollIndicators(.hidden)
            .scrollEdgeEffectStyle(.soft, for: .all)
        }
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
        ZStack {
            IceFrostBackground(temperature: sector.temperature)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            IcePillBadge(
                                "\(Int(sector.temperature.rounded()))° \(sector.band)",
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
                            .lineSpacing(3)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .iceHeroCard(cornerRadius: 22, padding: 18, accent: IcePalette.thermalColor(for: sector.temperature))

                    if !sector.tickers.isEmpty {
                        VStack(alignment: .leading, spacing: 11) {
                            IceSectionHeader("核心观察标的")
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
                                        .background(Color.white, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                                .strokeBorder(IcePalette.hairline, lineWidth: 0.75)
                                        )
                                    }
                                    .iceCrystallinePress()
                                }
                            }
                        }
                    }

                    if !relatedSegments.isEmpty {
                        VStack(alignment: .leading, spacing: 11) {
                            IceSectionHeader("所属细分环节")
                            VStack(spacing: 0) {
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
                                            Text("\(Int(seg.temperature.rounded()))°")
                                                .font(.subheadline.weight(.bold))
                                                .monospacedDigit()
                                                .foregroundStyle(IcePalette.thermalColor(for: seg.temperature))
                                            Image(systemName: "chevron.right")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(IcePalette.inkTertiary)
                                        }
                                        .padding(.vertical, 12)
                                    }
                                    .buttonStyle(.plain)

                                    if idx < relatedSegments.count - 1 {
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
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
            }
            .scrollIndicators(.hidden)
            .scrollEdgeEffectStyle(.soft, for: .all)
        }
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
