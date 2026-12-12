import SwiftUI

struct ExploreView: View {
    @Bindable var store: AppStore
    @State private var selectedSegment: ExploreSegmentDTO?
    @State private var selectedSector: SectorTopicDTO?
    @State private var activeExternalURL: IdentifiableURL?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    headerStrip
                    perspectivePicker

                    if store.exploreState.isLoading && store.explore == nil {
                        ProgressView("正在同步 8 层产业链与宏观脉冲…")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 36)
                    } else if let err = store.exploreState.errorMessage, store.explore == nil {
                        exploreErrorCard(err)
                    } else if let data = store.explore {
                        switch store.activeExploreTab {
                        case 0:
                            aiChainSection(data)
                        case 1:
                            macroPulseSection(data.macroPulse)
                        default:
                            sectorsSection(data)
                        }
                    }

                    Text(store.explore?.disclaimer ?? AppConfig.complianceDisclaimer)
                        .font(.caption2)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .padding(.horizontal, 4)
                        .padding(.bottom, 12)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
            .background(IceFrostBackground())
            .navigationTitle("探索")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                await store.loadExplore(forceRefresh: true)
            }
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
                IcePillBadge("\(data.totalLayers) 层产业链 · \(data.totalSegments) 环节 · \(data.totalTickers) 标的", color: IcePalette.sky)
            } else {
                IcePillBadge("AI 8 层产业链真源", color: IcePalette.sky)
            }
            Spacer()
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

    // MARK: - Perspective 0: AI 8-Layer Chain

    private func aiChainSection(_ data: ExploreResponseDTO) -> some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
        let visibleSegs = ExploreFilterEngine.visibleSegments(in: data.layers, selectedLayer: store.activeExploreLayer)

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("AI 全景冰温带")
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
                        Text("点击任意层筛选环节")
                            .font(.caption2)
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                }

                LazyVGrid(columns: cols, spacing: 8) {
                    ForEach(data.layers) { layer in
                        let isSelected = store.activeExploreLayer == layer.layer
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
                                    .foregroundStyle(isSelected ? Color.white.opacity(0.95) : IcePalette.thermalColor(for: layer.temperature))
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
                                        isSelected ? IcePalette.sky : IcePalette.thermalColor(for: layer.temperature).opacity(0.24),
                                        lineWidth: 1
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

            // 细分环节卡片（2 列网格）
            let segCols = Array(repeating: GridItem(.flexible(), spacing: 10), count: 2)
            LazyVGrid(columns: segCols, spacing: 10) {
                ForEach(visibleSegs) { seg in
                    Button {
                        selectedSegment = seg
                    } label: {
                        segmentCard(seg)
                    }
                    .buttonStyle(.plain)
                }
            }

            // 底部嵌一个宏观预测速览
            if !data.macroPulse.polymarketMacro.isEmpty {
                polymarketCard(events: Array(data.macroPulse.polymarketMacro.prefix(2)), title: "宏观与预测市场脉冲")
            }
        }
    }

    private func segmentCard(_ seg: ExploreSegmentDTO) -> some View {
        let coreTickers = seg.members.filter { $0.tier == "core" }.prefix(3)
        let previewTickers = coreTickers.isEmpty ? Array(seg.members.prefix(3)) : Array(coreTickers)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 4) {
                Text(seg.segment)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                    .lineLimit(1)
                Spacer(minLength: 2)
                IcePillBadge("\(Int(seg.temperature.rounded()))°", color: IcePalette.thermalColor(for: seg.temperature))
            }

            HStack(spacing: 4) {
                ForEach(previewTickers) { m in
                    Text(m.symbol)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(IcePalette.sky)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(IcePalette.sky.opacity(0.11), in: Capsule(style: .continuous))
                }
            }

            if let view = seg.researchView, !view.isEmpty {
                Text(view)
                    .font(.caption2)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineLimit(2)
            } else {
                HStack(spacing: 6) {
                    if let med = seg.premarketMedPct {
                        Text("盘前 \(IceFormat.signedPercent(med))")
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(med >= 0 ? IcePalette.sage : IcePalette.coral)
                    }
                    if let lean = seg.optionLeanLabel {
                        Text(lean)
                            .font(.caption2)
                            .foregroundStyle(IcePalette.optionLeanColor(lean))
                    }
                }
            }

            Spacer(minLength: 0)

            HStack {
                Text("核心 \(seg.coreCount) · 关联 \(seg.edgeCount)")
                    .font(.system(size: 10))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.inkSecondary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(IcePalette.inkSecondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
        .iceGlassCard(cornerRadius: 18, padding: 12)
    }

    private func shortLayerName(_ name: String) -> String {
        switch name {
        case "服务器与数据中心": return "服务器"
        case "应用与端侧": return "应用端侧"
        case "医疗健康": return "医疗 AI"
        default: return name
        }
    }

    // MARK: - Perspective 1: Macro Pulse

    private func macroPulseSection(_ pulse: MacroPulseDTO) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if !pulse.polymarketMacro.isEmpty {
                polymarketCard(events: pulse.polymarketMacro, title: "Polymarket 宏观赔率")
            }

            if !pulse.polymarketTopics.isEmpty {
                polymarketCard(events: pulse.polymarketTopics, title: "热点标的事件赔率")
            }

            // 跨资产与美债利率曲线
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

                let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)
                LazyVGrid(columns: cols, spacing: 8) {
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
                        .background(Color.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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

            // 亚盘与宏观异动
            if !pulse.asiaIndices.isEmpty || !pulse.asiaSummary.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("亚盘与跨区联动")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(IcePalette.ink)
                    if !pulse.asiaSummary.isEmpty {
                        Text(pulse.asiaSummary)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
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
                                .background(Color.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .iceGlassCard()
            }
        }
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
        .background(Color.white.opacity(0.65), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func polymarketCard(events: [PolymarketEventDTO], title: String) -> some View {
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

            VStack(spacing: 10) {
                ForEach(events) { ev in
                    let prob = min(max((ev.leadProb ?? 0) / 100.0, 0), 1)
                    Button {
                        if let raw = ev.url, let u = URL(string: raw) {
                            activeExternalURL = IdentifiableURL(u)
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

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule(style: .continuous)
                                        .fill(IcePalette.hairline.opacity(0.75))
                                    Capsule(style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [IcePalette.sky, IcePalette.aqua],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: max(8, geo.size.width * prob))
                                }
                            }
                            .frame(height: 6)

                            Text(ev.summary)
                                .font(.caption2)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(1)
                        }
                        .padding(10)
                        .background(Color.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - Perspective 2: Sector Topics

    private func sectorsSection(_ data: ExploreResponseDTO) -> some View {
        VStack(spacing: 12) {
            ForEach(data.sectors) { sector in
                Button {
                    selectedSector = sector
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(sector.title)
                                    .font(.headline)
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
                                HStack(spacing: 6) {
                                    ForEach(sector.tickers, id: \.self) { sym in
                                        Text(sym)
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(IcePalette.sky)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(IcePalette.sky.opacity(0.11), in: Capsule(style: .continuous))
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
    }
}

// MARK: - 26-Segment Drill-Down Page (supports core / edge / cross filtering)

struct SegmentDetailView: View {
    let segment: ExploreSegmentDTO
    @Bindable var store: AppStore
    @State private var tierFilter: ExploreTierFilter = .all

    private var filteredMembers: [SegmentTickerDTO] {
        ExploreFilterEngine.filterMembers(segment.members, tier: tierFilter)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 环节头部统计卡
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

                // core / edge / cross 过滤胶囊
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
                                            .fill(selected ? IcePalette.sky : Color.white.opacity(0.85))
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // 成员标的列表
                VStack(spacing: 0) {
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
                                Divider().opacity(0.45)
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
        .background(IceFrostBackground())
        .navigationTitle(segment.segment)
        .navigationBarTitleDisplayMode(.inline)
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
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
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
                        let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
                        LazyVGrid(columns: cols, spacing: 8) {
                            ForEach(sector.tickers, id: \.self) { sym in
                                Button {
                                    store.openStock(sym)
                                } label: {
                                    Text(sym)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(IcePalette.sky)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(IcePalette.sky.opacity(0.11), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
        .background(IceFrostBackground())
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
