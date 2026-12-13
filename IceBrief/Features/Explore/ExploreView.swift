import SwiftUI

struct ExploreView: View {
    @Bindable var store: AppStore
    @State private var selectedSegment: ExploreSegmentDTO?
    @State private var selectedSector: SectorTopicDTO?
    @State private var activeExternalURL: IdentifiableURL?

    private let layerGridCols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
    private let segmentGridCols = Array(repeating: GridItem(.flexible(), spacing: 10), count: 2)
    private let assetGridCols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)

    var body: some View {
        NavigationStack {
            ZStack {
                IceFrostBackground()

                ScrollView {
                    // 全量真懒加载：LazyVStack 直接承载 LazyVGrid，彻底消除 26+ 环节全量布局卡顿
                    LazyVStack(alignment: .leading, spacing: 14) {
                        headerStrip
                        perspectivePicker

                        if store.exploreState.isLoading && store.explore == nil {
                            ProgressView("正在同步 8 层产业链与宏观脉冲…")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 36)
                        } else if let err = store.exploreState.errorMessage, store.explore == nil {
                            exploreErrorCard(err)
                        } else if let data = store.explore {
                            if store.activeExploreTab == 0 {
                                aiThermalBandCard(data)

                                let visibleSegs = ExploreFilterEngine.visibleSegments(
                                    in: data.layers,
                                    selectedLayer: store.activeExploreLayer
                                )
                                LazyVGrid(columns: segmentGridCols, spacing: 10) {
                                    ForEach(visibleSegs) { seg in
                                        ExploreSegmentCardView(
                                            segment: seg,
                                            isFollowed: store.isFollowingSegment(seg.segment),
                                            onTap: { selectedSegment = seg },
                                            onToggleFollow: { store.toggleFollowSegment(seg.segment) }
                                        )
                                    }
                                }

                                if !data.macroPulse.polymarketMacro.isEmpty {
                                    PolymarketCardView(
                                        events: Array(data.macroPulse.polymarketMacro.prefix(2)),
                                        title: "宏观与预测市场脉冲"
                                    ) { url in
                                        activeExternalURL = IdentifiableURL(url)
                                    }
                                }
                            } else if store.activeExploreTab == 1 {
                                let pulse = data.macroPulse
                                if !pulse.polymarketMacro.isEmpty {
                                    PolymarketCardView(events: pulse.polymarketMacro, title: "Polymarket 宏观赔率") { url in
                                        activeExternalURL = IdentifiableURL(url)
                                    }
                                }
                                if !pulse.polymarketTopics.isEmpty {
                                    PolymarketCardView(events: pulse.polymarketTopics, title: "热点标的事件赔率") { url in
                                        activeExternalURL = IdentifiableURL(url)
                                    }
                                }
                                macroAssetsCard(pulse)
                                if !pulse.asiaIndices.isEmpty || !pulse.asiaSummary.isEmpty {
                                    asiaIndicesCard(pulse)
                                }
                            } else {
                                ForEach(data.sectors) { sector in
                                    ExploreSectorCardView(sector: sector) {
                                        selectedSector = sector
                                    }
                                }
                            }
                        }

                        Text(store.explore?.disclaimer ?? AppConfig.complianceDisclaimer)
                            .font(.caption2)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .padding(.horizontal, 4)
                            .padding(.bottom, 16)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
                .scrollIndicators(.hidden)
                .refreshable {
                    await store.loadExplore(forceRefresh: true)
                }
            }
            .navigationTitle("探索")
            .navigationBarTitleDisplayMode(.large)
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

    // MARK: - Top Summary & Segmented Switcher

    private var headerStrip: some View {
        HStack {
            if let data = store.explore {
                IcePillBadge("\(data.totalLayers) 层 AI 链 · \(data.totalSegments) 环节 · \(data.totalTickers) 标的", color: IcePalette.sky)
            } else {
                IcePillBadge("AI 8 层产业链真源", color: IcePalette.sky)
            }
            Spacer()
            if !store.followedSegments.isEmpty {
                IcePillBadge("已关注 \(store.followedSegments.count) 环节", color: IcePalette.amber)
            }
            if store.exploreState.isStale {
                IcePillBadge("离线缓存", color: IcePalette.amber)
            }
        }
    }

    private var perspectivePicker: some View {
        Picker("探索视角", selection: $store.activeExploreTab) {
            Text("AI 产业链").tag(0)
            Text("宏观脉冲").tag(1)
            Text("行业板块").tag(2)
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("explore_perspective_picker")
    }

    private func exploreErrorCard(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("探索数据加载失败", systemImage: "wifi.exclamationmark")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(IcePalette.coral)
            Text(message)
                .font(.caption)
                .foregroundStyle(IcePalette.inkSecondary)
            Button("重新加载") {
                Task { await store.loadExplore(forceRefresh: true) }
            }
            .buttonStyle(.borderedProminent)
            .tint(IcePalette.sky)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - AI 8-Layer Thermal Band

    private func aiThermalBandCard(_ data: ExploreResponseDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("AI 8 层全景冰温带")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                if store.activeExploreLayer != nil {
                    Button("查看全部层") {
                        store.activeExploreLayer = nil
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                } else {
                    Text("点击任意层下钻环节")
                        .font(.caption2)
                        .foregroundStyle(IcePalette.inkSecondary)
                }
            }

            LazyVGrid(columns: layerGridCols, spacing: 8) {
                ForEach(data.layers) { layer in
                    let isSelected = store.activeExploreLayer == layer.layer
                    let color = IcePalette.thermalColor(for: layer.temperature)
                    Button {
                        store.activeExploreLayer = isSelected ? nil : layer.layer
                    } label: {
                        VStack(spacing: 4) {
                            Text(shortLayerName(layer.layer))
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(isSelected ? Color.white : IcePalette.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text("\(Int(layer.temperature.rounded()))° \(layer.band)")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(isSelected ? Color.white.opacity(0.95) : color)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .padding(.horizontal, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isSelected ? IcePalette.sky : IcePalette.thermalSurface(for: layer.temperature))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(
                                    isSelected ? IcePalette.sky : color.opacity(0.24),
                                    lineWidth: 0.9
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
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

    // MARK: - Macro Cards

    private func macroAssetsCard(_ pulse: MacroPulseDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("跨资产与利率信用")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                Text("公开延迟参考")
                    .font(.caption2)
                    .foregroundStyle(IcePalette.inkSecondary)
            }

            LazyVGrid(columns: assetGridCols, spacing: 8) {
                ForEach(pulse.crossAssets) { a in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(a.name)
                                .font(.caption2)
                                .foregroundStyle(IcePalette.inkSecondary)
                            Text(a.displayValue)
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.ink)
                        }
                        Spacer()
                        IcePillBadge(a.deltaText, color: IcePalette.toneColor(a.tone))
                    }
                    .padding(10)
                    .iceSubTile(cornerRadius: 12)
                }
            }

            if let rates = pulse.rates {
                HStack(spacing: 8) {
                    if let u2 = rates.us2y?.value {
                        rateMiniPill("2Y", String(format: "%.2f%%", u2))
                    }
                    if let sp = rates.spread2s10s {
                        rateMiniPill("2s10s", String(format: "%+.2f%%", sp))
                    }
                    if let hy = rates.hyOas?.value {
                        rateMiniPill("HY利差", String(format: "%.2f%%", hy))
                    }
                    if let t10 = rates.t10yie?.value {
                        rateMiniPill("通胀预期", String(format: "%.2f%%", t10))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    private func asiaIndicesCard(_ pulse: MacroPulseDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("亚盘与跨区联动")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(IcePalette.ink)
            if !pulse.asiaSummary.isEmpty {
                Text(pulse.asiaSummary)
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineSpacing(2)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(pulse.asiaIndices) { idx in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(idx.name)
                                .font(.caption2)
                                .foregroundStyle(IcePalette.inkSecondary)
                            Text(IceFormat.signedPercent(idx.changePct, digits: 2))
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle((idx.changePct ?? 0) >= 0 ? IcePalette.sage : IcePalette.coral)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .iceSubTile(cornerRadius: 11)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    private func rateMiniPill(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(IcePalette.inkSecondary)
            Text(value)
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(IcePalette.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .iceSubTile(cornerRadius: 10)
    }
}

// MARK: - Lightweight Value-Type Cards (O(1) 阴影 + 真实龙头 Logo 组合)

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

        VStack(alignment: .leading, spacing: 9) {
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(alignment: .top, spacing: 4) {
                        Text(segment.segment)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        IcePillBadge("\(Int(segment.temperature.rounded()))°", color: tempColor)
                    }

                    // 真实公司 Logo 组合（对齐设计稿，零 WebKit、纯内存命中）
                    HStack(spacing: 6) {
                        ForEach(previewTickers) { m in
                            StockLogoView(symbol: m.symbol, size: 24)
                        }
                        if previewTickers.count <= 2, let first = previewTickers.first {
                            Text(first.symbol)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                    }

                    if let view = segment.researchView, !view.isEmpty {
                        Text(view)
                            .font(.caption2)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineSpacing(1.5)
                            .lineLimit(2)
                    } else {
                        HStack(spacing: 6) {
                            if let med = segment.premarketMedPct {
                                Text("盘前 \(IceFormat.signedPercent(med))")
                                    .font(.caption2.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(med >= 0 ? IcePalette.sage : IcePalette.coral)
                            }
                            if let lean = segment.optionLeanLabel {
                                Text(lean)
                                    .font(.caption2)
                                    .foregroundStyle(IcePalette.optionLeanColor(lean))
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                Text("核心 \(segment.coreCount) · 关联 \(segment.edgeCount)")
                    .font(.system(size: 10))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.inkSecondary)
                Spacer()
                Button(action: onToggleFollow) {
                    Image(systemName: isFollowed ? "star.fill" : "star")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isFollowed ? IcePalette.amber : IcePalette.inkSecondary.opacity(0.65))
                        .padding(4)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isFollowed ? "取消关注 \(segment.segment)" : "关注 \(segment.segment)")
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(IcePalette.inkSecondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 126, alignment: .topLeading)
        .iceGlassCard(cornerRadius: 18, padding: 12)
    }
}

private struct PolymarketCardView: View {
    let events: [PolymarketEventDTO]
    let title: String
    let onOpenURL: (URL) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Circle().fill(IcePalette.indigo).frame(width: 7, height: 7)
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                }
                Spacer()
                Text("Polymarket 公开赔率")
                    .font(.caption2)
                    .foregroundStyle(IcePalette.inkSecondary)
            }

            VStack(spacing: 9) {
                ForEach(events) { ev in
                    let prob = min(max((ev.leadProb ?? 0) / 100.0, 0), 1)
                    Button {
                        if let raw = ev.url, let u = URL(string: raw) {
                            onOpenURL(u)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                IcePillBadge(ev.tag, color: IcePalette.indigo)
                                Text(ev.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(IcePalette.ink)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                if let p = ev.leadProb {
                                    Text(String(format: "%.1f%%", p))
                                        .font(.caption.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.indigo)
                                }
                                if let chg = ev.chg24h, abs(chg) >= 0.1 {
                                    Text(String(format: "%+.1fpp", chg))
                                        .font(.caption2.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(chg >= 0 ? IcePalette.sage : IcePalette.coral)
                                }
                            }

                            IceProgressBar(progress: prob, color: IcePalette.sky, height: 5.5)

                            Text(ev.summary)
                                .font(.caption2)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(1)
                        }
                        .padding(10)
                        .iceSubTile(cornerRadius: 12)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }
}

private struct ExploreSectorCardView: View {
    let sector: SectorTopicDTO
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(sector.title)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                        Text(sector.subtitle)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                    Spacer()
                    IcePillBadge(
                        "\(Int(sector.temperature.rounded()))° \(sector.band)",
                        color: IcePalette.thermalColor(for: sector.temperature)
                    )
                }

                if !sector.tickers.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(sector.tickers.prefix(8), id: \.self) { sym in
                                HStack(spacing: 5) {
                                    StockLogoView(symbol: sym, size: 18)
                                    Text(sym)
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(IcePalette.ink)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .iceSubTile(cornerRadius: 9)
                            }
                        }
                    }
                }

                HStack {
                    Text("关联公开冰析 \(sector.digestCount) 篇")
                        .font(.caption2)
                        .foregroundStyle(IcePalette.inkSecondary)
                    Spacer()
                    HStack(spacing: 3) {
                        Text("查看专题")
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard()
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 26-Segment Drill-Down Page (supports core / edge / cross filtering)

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
            IceFrostBackground()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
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

                        HStack(spacing: 14) {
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
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkSecondary)
                        }

                        Text("按 core / edge / cross 分层统计，自动隔离跨界巨头成交量对细分环节的干扰。")
                            .font(.caption2)
                            .foregroundStyle(IcePalette.inkSecondary.opacity(0.85))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .iceGlassCard()

                    if !relatedFlashes.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Circle().fill(IcePalette.aqua).frame(width: 7, height: 7)
                                Text("本环节实时资讯（\(relatedFlashes.count) 条）")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                Spacer()
                            }
                            ForEach(relatedFlashes.prefix(4)) { fl in
                                Button {
                                    if let raw = fl.url, let u = URL(string: raw) {
                                        activeFlashURL = IdentifiableURL(u)
                                    }
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            IcePillBadge(fl.resolvedSourceCount > 1 ? "\(fl.resolvedSourceCount)源共振" : fl.sourceKindLabel, color: fl.tier == "P0" ? IcePalette.coral : IcePalette.sky)
                                            Text(fl.source)
                                                .font(.caption2)
                                                .foregroundStyle(IcePalette.inkSecondary)
                                            Spacer()
                                            Text(fl.timeLabel)
                                                .font(.caption2)
                                                .monospacedDigit()
                                                .foregroundStyle(IcePalette.inkSecondary)
                                        }
                                        Text(fl.headlineZh ?? fl.headline)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(IcePalette.ink)
                                            .multilineTextAlignment(.leading)
                                            .lineLimit(2)
                                    }
                                    .padding(9)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .iceSubTile(cornerRadius: 11)
                                }
                                .buttonStyle(.plain)
                                .disabled(fl.url == nil)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .iceGlassCard()
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ExploreTierFilter.allCases) { filter in
                                let selected = tierFilter == filter
                                Button {
                                    tierFilter = filter
                                } label: {
                                    Text(filterTitle(filter))
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(selected ? Color.white : IcePalette.ink)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(
                                            Capsule(style: .continuous)
                                                .fill(selected ? IcePalette.sky : Color.white)
                                        )
                                        .overlay(
                                            Capsule(style: .continuous)
                                                .strokeBorder(selected ? Color.clear : IcePalette.hairline, lineWidth: 0.9)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    LazyVStack(spacing: 0) {
                        if filteredMembers.isEmpty {
                            Text("当前分层下暂无标的")
                                .font(.footnote)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .padding(.vertical, 20)
                        } else {
                            ForEach(Array(filteredMembers.enumerated()), id: \.element.id) { idx, member in
                                Button {
                                    store.openStock(member.symbol)
                                } label: {
                                    HStack(spacing: 10) {
                                        StockLogoView(symbol: member.symbol, size: 34)
                                        VStack(alignment: .leading, spacing: 3) {
                                            HStack(spacing: 6) {
                                                Text(member.symbol)
                                                    .font(.subheadline.weight(.bold))
                                                    .foregroundStyle(IcePalette.ink)
                                                tierBadge(member.tier)
                                                if let g = member.globalCode {
                                                    Text(g)
                                                        .font(.caption2)
                                                        .foregroundStyle(IcePalette.inkSecondary)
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
                                                Text("查看详情")
                                                    .font(.caption)
                                                    .foregroundStyle(IcePalette.sky)
                                            }
                                            if let lean = member.optionLeanLabel, let volX = member.optionVolX {
                                                Text(String(format: "%.1fx · %@", volX, lean))
                                                    .font(.caption2)
                                                    .monospacedDigit()
                                                    .foregroundStyle(IcePalette.optionLeanColor(lean))
                                            }
                                        }
                                    }
                                    .padding(.vertical, 10)
                                }
                                .buttonStyle(.plain)

                                if idx < filteredMembers.count - 1 {
                                    Divider().overlay(IcePalette.hairline.opacity(0.6))
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .iceGlassCard()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(segment.segment)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                let followed = store.isFollowingSegment(segment.segment)
                Button {
                    store.toggleFollowSegment(segment.segment)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: followed ? "star.fill" : "star")
                        Text(followed ? "已关注" : "关注环节")
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(followed ? IcePalette.amber : IcePalette.sky)
                }
            }
        }
        .sheet(item: $activeFlashURL) { item in
            SafariSheetView(url: item.url)
                .ignoresSafeArea()
        }
    }

    private func filterTitle(_ f: ExploreTierFilter) -> String {
        switch f {
        case .all: return "全部 (\(segment.members.count))"
        case .core: return "核心 (\(segment.coreCount))"
        case .edge: return "关联 (\(segment.edgeCount))"
        case .cross: return "跨界 (\(segment.crossCount))"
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
                .font(.caption2)
                .foregroundStyle(IcePalette.inkSecondary)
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
            IceFrostBackground()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            IcePillBadge(
                                "\(Int(sector.temperature.rounded()))° \(sector.band)",
                                color: IcePalette.thermalColor(for: sector.temperature)
                            )
                            Spacer()
                            Text("\(relatedSegments.count) 个细分环节")
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                        Text(sector.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .iceGlassCard()

                    if !sector.tickers.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("核心观察标的")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(IcePalette.ink)
                            let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
                            LazyVGrid(columns: cols, spacing: 8) {
                                ForEach(sector.tickers, id: \.self) { sym in
                                    Button {
                                        store.openStock(sym)
                                    } label: {
                                        HStack(spacing: 6) {
                                            StockLogoView(symbol: sym, size: 20)
                                            Text(sym)
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(IcePalette.ink)
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .iceSubTile(cornerRadius: 11)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .iceGlassCard()
                    }

                    if !relatedSegments.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("所属细分环节")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(IcePalette.ink)
                            ForEach(relatedSegments) { seg in
                                Button {
                                    onSelectSegment(seg)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(seg.segment)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(IcePalette.ink)
                                            Text("\(seg.layer) · 核心 \(seg.coreCount) · 关联 \(seg.edgeCount)")
                                                .font(.caption2)
                                                .foregroundStyle(IcePalette.inkSecondary)
                                        }
                                        Spacer()
                                        IcePillBadge("\(Int(seg.temperature.rounded()))°", color: IcePalette.thermalColor(for: seg.temperature))
                                        Image(systemName: "chevron.right")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(IcePalette.inkSecondary)
                                    }
                                    .padding(.vertical, 6)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .iceGlassCard()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(sector.title)
        .navigationBarTitleDisplayMode(.inline)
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
