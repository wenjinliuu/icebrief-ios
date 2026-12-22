import SwiftUI

struct IceLabView: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Environment(\.dynamicTypeSize) private var type
    @State private var selectedFacetKind: IceFacetKind?
    @State private var compareFacets = false
    @State private var selectedLayer: String?
    @State private var radarAppeared = false
    @State private var showGlossary = false

    private var dto: IceIndexDTO? {
        store.iceLab?.iceIndex ?? store.today?.iceIndex
    }

    private var snapshot: IceIndexSnapshot {
        dto.map { IceIndexCalculator.from(dto: $0) } ?? IceIndexCalculator.baselineNeutral
    }

    private var aiOverlay: IceChainOverlayDTO? {
        store.iceLab?.aiChainOverlay ?? dto?.aiChainOverlay
    }

    private var macroIceBed: MacroIceBedDTO? {
        store.iceLab?.macroIceBed ?? dto?.macroIceBed
    }

    private var glossaryEntries: [IceGlossaryEntry] {
        if let server = store.iceLab?.glossary, !server.isEmpty {
            return server.map {
                IceGlossaryEntry(
                    key: $0.key,
                    term: $0.term,
                    plainTitle: $0.plainTitle,
                    summary: $0.summary,
                    scaleHint: $0.scaleHint
                )
            }
        }
        return IceGlossaryEntry.defaultEntries
    }

    private var cracks: [IceCrackDTO] {
        store.iceLab?.cracks ?? store.today?.iceIndex.cracks ?? []
    }

    private var matrixTiles: [IceMatrixTileDTO] {
        store.iceLab?.matrix ?? dto?.matrix ?? []
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    // 1. Unified Hero + Multi-Range Trend + 4 Telemetry Card
                    VStack(alignment: .leading, spacing: 14) {
                        MarketIceHero(snapshot: snapshot, animated: !showGlossary)
                        IceHairline()
                        MarketTrend(
                            history: store.resolvedIceHistory,
                            metrics: dto?.cryoMetrics,
                            bed: macroIceBed,
                            cracks: cracks,
                            facets: snapshot.facets,
                            animated: !showGlossary
                        )
                    }
                    .icePaperCard(cornerRadius: 22, padding: 16)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                    // 2. Six-Facet Crystal Radar
                    radarAndFacetsSection
                        .padding(.horizontal, 16)

                    // 3. AI Mainline Companion
                    if let overlay = aiOverlay {
                        aiMainlineComparisonSection(overlay)
                            .padding(.horizontal, 16)
                    }

                    // 4. Named Ice Cracks
                    if !cracks.isEmpty {
                        cracksSection
                            .padding(.horizontal, 16)
                    }

                    // 5. Macro Ice Bed Disclosure Card
                    if let bed = macroIceBed {
                        DisclosureGroup {
                            macroIceBedSection(bed)
                                .padding(.top, 10)
                        } label: {
                            HStack(spacing: 8) {
                                Capsule(style: .continuous)
                                    .fill(IceHue.indigo.verticalBarGradient)
                                    .frame(width: 3.5, height: 16)
                                Text("宏观冰床（独立地基）")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                Spacer()
                                IcePillBadge(
                                    "\(IceFormat.temperature(bed.temperature, decimals: 1)) · \(bed.statusLabel)",
                                    color: IcePalette.thermalColor(for: bed.temperature)
                                )
                            }
                        }
                        .tint(IcePalette.sky)
                        .icePaperCard(cornerRadius: 20, padding: 16)
                        .padding(.horizontal, 16)
                    }

                    // 6. 8-Tile Interactive Ice Matrix
                    if !matrixTiles.isEmpty {
                        matrixSection
                            .padding(.horizontal, 16)
                    }

                    Text(store.iceLab?.disclaimer ?? AppConfig.complianceDisclaimer)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                        .lineSpacing(3)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 22)
                }
            }
            .background(IcePalette.canvas.ignoresSafeArea())
            .scrollIndicators(.hidden)
            .navigationTitle("冰度全景")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showGlossary = true
                    } label: {
                        Label("指标说明", systemImage: "info.circle")
                    }
                    .accessibilityIdentifier("ice_lab_glossary_button")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("ice_lab_done_button")
                }
            }
            .sheet(isPresented: $showGlossary) {
                IceGlossarySheet(entries: glossaryEntries)
                    .presentationDetents([.large])
                    .presentationCornerRadius(24)
            }
            .task {
                await store.loadIceLab()
            }
            .task {
                await store.loadExplore()
            }
            .onAppear {
                if reduceMotion {
                    radarAppeared = true
                } else {
                    withAnimation(IceSpring.unfold.delay(0.06)) {
                        radarAppeared = true
                    }
                }
            }
            .accessibilityIdentifier("ice_lab_sheet")
        }
    }

    private func macroIceBedSection(_ bed: MacroIceBedDTO) -> some View {
        let bedColor = IcePalette.thermalColor(for: bed.temperature)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("不混入日频 6 维，专辨情绪重定价与流动性危机")
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkSecondary)
                Spacer()
                Button {
                    store.showIceLab = false
                    store.activeExploreTab = 1
                    store.selectedTab = .explore
                } label: {
                    HStack(spacing: 3) {
                        Text("看宏观")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9.5, weight: .bold))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("冰床温标")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(IcePalette.inkSecondary)
                    Text(IceFormat.temperature(bed.temperature, decimals: 1))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(bedColor)
                    Text(bed.statusLabel)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(bedColor)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(11)
                .iceSubTile(cornerRadius: 12)

                VStack(alignment: .leading, spacing: 4) {
                    Text("联储 NFCI")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(IcePalette.inkSecondary)
                    Text(bed.nfci.map { String(format: "%.2f", $0) } ?? "—")
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.ink)
                    Text(bed.nfci.map { $0 <= -0.35 ? "偏松" : $0 <= 0.05 ? "中性" : "偏紧" } ?? "周频")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(IcePalette.inkTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(11)
                .iceSubTile(cornerRadius: 12)

                VStack(alignment: .leading, spacing: 4) {
                    if let liq = bed.netLiquidity4wB {
                        Text("4W 净流动性")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(IcePalette.inkSecondary)
                        Text(String(format: "%+.0fB", liq))
                            .font(.title3.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(liq >= 0 ? IcePalette.sage : IcePalette.coral)
                        Text("WALCL-TGA-RRP")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(IcePalette.inkTertiary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    } else {
                        Text("10Y 实际利率")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(IcePalette.inkSecondary)
                        Text(bed.dfii10.map { String(format: "%.2f%%", $0) } ?? "—")
                            .font(.title3.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.ink)
                        Text("FRED DFII10")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(11)
                .iceSubTile(cornerRadius: 12)
            }

            if let note = bed.regimeNote, !note.isEmpty {
                Text(note)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(IcePalette.ink)
                    .lineSpacing(2)
            }

            Text(bed.summary)
                .font(.caption)
                .foregroundStyle(IcePalette.inkSecondary)
                .lineSpacing(2)
        }
    }

    // MARK: - Independent AI Mainline Companion Thermometer

    private func aiMainlineComparisonSection(_ overlay: IceChainOverlayDTO) -> some View {
        let aiColor = IcePalette.thermalColor(for: overlay.temperature)
        let spreadColor = abs(overlay.spreadVsMarket) >= 18
            ? (overlay.spreadVsMarket > 0 ? IcePalette.warmingInk : IcePalette.sky)
            : IcePalette.aqua

        return VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader(
                String(localized: "chain.title"),
                accent: .coral,
                trailingTitle: String(localized: "chain.explore")
            ) {
                store.showIceLab = false
                store.activeExploreTab = 0
                store.activeExploreLayer = selectedLayer
                store.activeExploreSegment = nil
                store.selectedTab = .explore
            }

            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(IceFormat.temperature(overlay.temperature, decimals: 1))
                    .font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(aiColor)
                Text("market.gap")
                    .foregroundStyle(IcePalette.inkSecondary)
                IcePillBadge(IceFormat.deltaTemperature(overlay.spreadVsMarket), color: spreadColor)
            }
            .font(.footnote.weight(.semibold))

            if let data = store.explore, !data.layers.isEmpty {
                ChainHeatMap(layers: data.layers, selection: $selectedLayer)
            }

            if let metrics = dto?.cryoMetrics {
                HStack(spacing: 6) {
                    Text("ice.metrics.focus")
                    Text("\(metrics.coreConcentrationPct)%")
                        .bold()
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.ink)
                    Text(metrics.coreConcentrationLabel)
                }
                .font(.caption)
                .foregroundStyle(IcePalette.inkSecondary)
            }

            if overlay.regimeLabel != nil || overlay.breadthLabel != nil || overlay.pulseLabel != nil {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        if let regime = overlay.regimeLabel, !regime.isEmpty {
                            IcePillBadge(regime, color: aiColor)
                        }
                        if let breadth = overlay.breadthLabel, !breadth.isEmpty {
                            IcePillBadge(breadth, color: IcePalette.indigo)
                        }
                        if let pulseLabel = overlay.pulseLabel, !pulseLabel.isEmpty {
                            let pulseColor = IcePalette.thermalColor(for: overlay.pulseTemperature ?? 0.0)
                            IcePillBadge(pulseLabel, color: pulseColor)
                        }
                        if let hot = overlay.hottestSegment, !hot.isEmpty {
                            Text("领强：\(hot)")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(IcePalette.inkTertiary)
                                .lineLimit(1)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }

            Text(overlay.summary)
                .font(.caption)
                .foregroundStyle(IcePalette.inkSecondary)
                .lineSpacing(2.5)
        }
        .icePaperCard(cornerRadius: 20, padding: 16)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("lab_chain_content")
    }

    // MARK: - Interactive Six-Facet Crystal Radar + Breakdown

    private var radarAndFacetsSection: some View {
        let facets = snapshot.facets
        let activeFacet = facets.first(where: { $0.kind == selectedFacetKind }) ?? (compareFacets ? nil : facets.first)

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 8) {
                    Capsule(style: .continuous)
                        .fill(IceHue.sky.verticalBarGradient)
                        .frame(width: 3.5, height: 16)
                    Text("market.facets")
                        .font(.headline.bold())
                        .foregroundStyle(IcePalette.ink)
                }
                Spacer()
                IceLiquidSegmentedBar(selection: $compareFacets, options: [
                    .init(id: false, title: "market.radar"),
                    .init(id: true, title: "market.compare")
                ])
                .frame(maxWidth: 168)
            }

            Text(compareFacets ? LocalizedStringKey("market.baseline") : LocalizedStringKey("market.legend"))
                .font(.caption)
                .foregroundStyle(IcePalette.inkSecondary)

            if !compareFacets {
                IceRadarHexagonChart(
                    facets: facets,
                    selectedFacet: $selectedFacetKind,
                    unfoldScale: radarAppeared ? 1.0 : 0.15
                )
                .frame(height: 288)
                .sensoryFeedback(.selection, trigger: selectedFacetKind)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("ice_radar_canvas")
            }

            if let activeFacet {
                let delta = activeFacet.temperature - activeFacet.baseline30d
                let activeHue = IcePalette.hue(forTemperature: activeFacet.temperature)
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(activeFacet.kind.rawValue)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(IcePalette.ink)
                            Text("· \(activeFacet.kind.plainTitle)")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(IcePalette.inkSecondary)
                            Spacer(minLength: 4)
                            IcePillBadge(
                                IceFormat.temperature(activeFacet.temperature, decimals: 1),
                                color: activeHue.ink
                            )
                        }
                        if !activeFacet.summary.isEmpty {
                            Text("\(activeFacet.summary)（较 30 日基线 \(IceFormat.deltaTemperature(delta, decimals: 1))）")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(IcePalette.ink)
                        }
                        Text(activeFacet.kind.plainExplanation)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineSpacing(2.5)
                    }
                }
                .iceMistCard(hue: activeHue, cornerRadius: 14, padding: 12)
                .transition(.opacity)
            }

            if compareFacets {
                VStack(spacing: 13) {
                    ForEach(facets) { facet in
                        let delta = facet.temperature - facet.baseline30d
                        let color = IcePalette.thermalColor(for: facet.temperature)
                        let isFocused = selectedFacetKind == facet.kind
                        Button {
                            withAnimation(IceSpring.crisp) {
                                selectedFacetKind = isFocused ? nil : facet.kind
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 6) {
                                    Text(facet.kind.rawValue)
                                        .font(.footnote.weight(.bold))
                                        .foregroundStyle(isFocused ? color : IcePalette.ink)
                                    Text("\(Int((facet.kind.defaultWeight * 100).rounded()))%")
                                        .font(.caption)
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.inkTertiary)
                                    Text(facet.kind.plainTitle)
                                        .font(.caption2)
                                        .foregroundStyle(IcePalette.inkTertiary)
                                        .lineLimit(1)
                                    Spacer(minLength: 4)
                                    Text(IceFormat.deltaTemperature(delta, decimals: 1))
                                        .font(.caption.weight(.semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(delta >= 5 ? IcePalette.warmingInk : delta <= -5 ? IcePalette.sky : IcePalette.inkSecondary)
                                    Text(IceFormat.temperature(facet.temperature, decimals: 1))
                                        .font(.footnote.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(color)
                                        .frame(width: 52, alignment: .trailing)
                                }

                                IceDivergingBar(
                                    temperature: facet.temperature,
                                    color: color,
                                    baselineTemperature: facet.baseline30d,
                                    height: isFocused ? 7.0 : 5.5
                                )

                                if !facet.summary.isEmpty {
                                    Text(facet.summary)
                                        .font(.caption)
                                        .foregroundStyle(IcePalette.inkSecondary)
                                        .lineLimit(1)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .icePaperCard(cornerRadius: 20, padding: 16)
    }

    // MARK: - Ice Cracks Divergence

    private var cracksSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            IceSectionHeader(
                "冰裂背离监测",
                subtitle: String(localized: "ice.cracks.alerts.subtitle"),
                accent: .crimson,
                trailingTitle: cracks.isEmpty ? String(localized: "ice.cracks.alerts.none") : "\(cracks.count) 组显著背离"
            )
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 10)

            if cracks.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(IcePalette.aqua)
                    Text("ice.cracks.alerts.empty")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(3)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            } else {
                ForEach(Array(cracks.enumerated()), id: \.element.id) { idx, crack in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(crack.title)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(IcePalette.ink)
                            Spacer()
                            IcePillBadge(String(format: "温差 %.1f°", crack.deltaTemperature), color: IcePalette.coral)
                        }
                        Text(crack.description)
                            .font(.footnote)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineSpacing(3)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)

                    if idx < cracks.count - 1 {
                        IceHairline(insetLeading: 16)
                    }
                }
            }
        }
        .padding(.bottom, 6)
        .icePaperCard(cornerRadius: 20, padding: 0)
    }

    // MARK: - 8-Tile Interactive Ice Matrix

    private var matrixSection: some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: type.isAccessibilitySize ? 2 : 4)
        return VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader(
                "跨资产与核心链矩阵",
                subtitle: "同一 -50° ～ +50° 冰度标尺",
                accent: .aqua,
                trailingTitle: "点击钻取"
            )

            LazyVGrid(columns: cols, spacing: 8) {
                ForEach(matrixTiles.prefix(8)) { tile in
                    let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
                    Button {
                        store.handleMatrixDrill(tile: tile)
                    } label: {
                        VStack(spacing: 4) {
                            Text(tile.label)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(IcePalette.ink.opacity(0.82))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text(IceFormat.temperature(tile.temperature, decimals: 0))
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.ink)
                            Text(tile.band)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(IcePalette.ink.opacity(0.75))
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .padding(.horizontal, 4)
                        .background(HeatScale.gradient(tile.temperature), in: shape)
                        .overlay(
                            shape.strokeBorder(Color.white.opacity(0.6), lineWidth: 0.75)
                        )
                    }
                    .iceCrystallinePress()
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ice_matrix_grid")
        }
        .icePaperCard(cornerRadius: 20, padding: 16)
    }
}

// MARK: - Plain-Language Cryo & Sentiment Glossary Sheet (ⓘ 指标白话手册)

struct IceGlossarySheet: View {
    let entries: [IceGlossaryEntry]
    @State private var previewBand: IceThermalBand?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        IceSectionHeader("7 档冰度温标对照（-50° ～ +50°）", accent: .sky)

                        Text("ice.band.preview.hint")
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)

                        ForEach(IceThermalBand.allCases, id: \.rawValue) { band in
                            let expanded = previewBand == band
                            let hue = IcePalette.hue(forBand: band)
                            Button {
                                withAnimation(IceSpring.crisp) {
                                    previewBand = expanded ? nil : band
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    LivingIceCoreView(
                                        band: band,
                                        size: expanded ? 104 : 68,
                                        animated: expanded
                                    )
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                                    VStack(alignment: .leading, spacing: 3.5) {
                                        HStack(spacing: 6) {
                                            Text(band.rawValue)
                                                .font(.subheadline.weight(.bold))
                                                .foregroundStyle(IcePalette.ink)
                                            Text(band.rangeLabel)
                                                .font(.caption.weight(.semibold).monospacedDigit())
                                                .foregroundStyle(hue.ink)
                                        }
                                        Text(band.plainSummary)
                                            .font(.caption)
                                            .foregroundStyle(IcePalette.inkSecondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                        if expanded {
                                            Text("动态预览播放中 · 再次轻点收起")
                                                .font(.system(size: 10.5, weight: .semibold))
                                                .foregroundStyle(IcePalette.sky)
                                        }
                                    }
                                    Spacer(minLength: 4)
                                    Image(systemName: expanded ? "chevron.up" : "play.circle")
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(expanded ? hue.ink : IcePalette.inkTertiary)
                                        .accessibilityHidden(true)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background {
                                    if expanded {
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(hue.mistGradient)
                                    } else {
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(IcePalette.subSurface)
                                    }
                                }
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(expanded ? hue.cardBorder : IcePalette.hairline, lineWidth: 0.75)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(expanded ? .isSelected : [])
                            .accessibilityIdentifier("preview-" + band.iceAssetName)
                        }
                    }
                    .icePaperCard(cornerRadius: 20, padding: 16)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                    VStack(alignment: .leading, spacing: 0) {
                        VStack(alignment: .leading, spacing: 8) {
                            IceSectionHeader("核心冰象模型与交互图解", accent: .aqua)
                            Text("冰度以物理中枢与 3 年/1 年历史分位混合标定为 0° 冰点，负温对应避险承压，正温对应风险偏好扩张，全部由公开全收益数据确定性计算。")
                                .font(.footnote)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineSpacing(3)
                        }
                        .padding(16)

                        IceHairline()

                        ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Text(entry.term)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(IcePalette.ink)
                                    Spacer(minLength: 4)
                                    IcePillBadge(entry.plainTitle, color: IcePalette.sky)
                                }
                                Text(entry.summary)
                                    .font(.footnote)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .lineSpacing(3)
                                if let example = IceIndicatorExample(rawValue: entry.key) {
                                    IceIndicatorPicker(example: example)
                                }
                                if !entry.scaleHint.isEmpty {
                                    Text(entry.scaleHint)
                                        .font(.caption)
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.inkTertiary)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            if idx < entries.count - 1 {
                                IceHairline(insetLeading: 16)
                            }
                        }
                    }
                    .icePaperCard(cornerRadius: 20, padding: 0)
                    .padding(.horizontal, 16)

                    VStack(alignment: .leading, spacing: 12) {
                        IceSectionHeader("六大正交市场风险因子", accent: .indigo)

                        ForEach(IceFacetKind.allCases) { kind in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(kind.rawValue)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(IcePalette.ink)
                                    Text("· \(kind.plainTitle)")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(IcePalette.inkSecondary)
                                    Spacer()
                                    IcePillBadge("权重 \(Int((kind.defaultWeight * 100).rounded()))%", color: IcePalette.sky)
                                }
                                Text(kind.plainExplanation)
                                    .font(.footnote)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .lineSpacing(2.5)
                            }
                        }
                    }
                    .icePaperCard(cornerRadius: 20, padding: 16)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 20)
                }
            }
            .background(IcePalette.canvas.ignoresSafeArea())
            .navigationTitle("冰度指标说明")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("知道了") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Interactive Six-Facet Crystal Hexagon Radar

struct IceRadarHexagonChart: View {
    let facets: [IceFacetReading]
    @Binding var selectedFacet: IceFacetKind?
    var unfoldScale: CGFloat = 1.0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let center = IceRadarGeometry.Point2D(x: w / 2.0, y: h / 2.0)
            let maxRadius = min(w * 0.31, h * 0.35)
            let labelRadius = min(maxRadius + 34, h / 2 - 22)

            ZStack {
                Canvas { context, _ in
                    let count = max(facets.count, 6)

                    for (ringIdx, level) in [0.25, 0.50, 0.75, 1.0].enumerated() {
                        var gridPath = Path()
                        for i in 0..<count {
                            let pt = IceRadarGeometry.vertex(index: i, count: count, radius: maxRadius * level, center: center)
                            if i == 0 { gridPath.move(to: CGPoint(x: pt.x, y: pt.y)) }
                            else { gridPath.addLine(to: CGPoint(x: pt.x, y: pt.y)) }
                        }
                        gridPath.closeSubpath()
                        let isZeroRing = ringIdx == 1
                        context.stroke(
                            gridPath,
                            with: .color(isZeroRing ? IcePalette.inkTertiary.opacity(0.65) : IcePalette.hairline),
                            style: isZeroRing
                                ? StrokeStyle(lineWidth: 1.0)
                                : StrokeStyle(lineWidth: ringIdx == 3 ? 1.0 : 0.75)
                        )
                    }

                    for i in 0..<count {
                        let outer = IceRadarGeometry.vertex(index: i, count: count, radius: maxRadius, center: center)
                        let isSelectedSpoke = i < facets.count && facets[i].kind == selectedFacet
                        var spoke = Path()
                        spoke.move(to: CGPoint(x: center.x, y: center.y))
                        spoke.addLine(to: CGPoint(x: outer.x, y: outer.y))
                        context.stroke(
                            spoke,
                            with: .color(isSelectedSpoke ? IceHue.sky.mark.opacity(0.75) : IcePalette.hairline),
                            lineWidth: isSelectedSpoke ? 1.6 : 0.75
                        )
                    }

                    let baselinePts = IceRadarGeometry.polygonVertices(
                        temperatures: facets.map(\.baseline30d),
                        maxRadius: maxRadius,
                        center: center
                    )
                    if baselinePts.count >= 3 {
                        var basePath = Path()
                        for (idx, pt) in baselinePts.enumerated() {
                            if idx == 0 { basePath.move(to: CGPoint(x: pt.x, y: pt.y)) }
                            else { basePath.addLine(to: CGPoint(x: pt.x, y: pt.y)) }
                        }
                        basePath.closeSubpath()
                        context.stroke(
                            basePath,
                            with: .color(IcePalette.inkTertiary),
                            style: StrokeStyle(lineWidth: 1.2, dash: [4, 4])
                        )
                    }
                }

                Canvas { context, _ in
                    let currentPts = IceRadarGeometry.polygonVertices(
                        temperatures: facets.map(\.temperature),
                        maxRadius: maxRadius,
                        center: center
                    )
                    if currentPts.count >= 3 {
                        var poly = Path()
                        for (idx, pt) in currentPts.enumerated() {
                            if idx == 0 { poly.move(to: CGPoint(x: pt.x, y: pt.y)) }
                            else { poly.addLine(to: CGPoint(x: pt.x, y: pt.y)) }
                        }
                        poly.closeSubpath()
                        // Same-hue luminous Ice-Blue polygon fill
                        context.fill(
                            poly,
                            with: .linearGradient(
                                Gradient(colors: [IceHue.sky.soft.opacity(0.38), IceHue.sky.mark.opacity(0.18)]),
                                startPoint: CGPoint(x: center.x, y: center.y - maxRadius),
                                endPoint: CGPoint(x: center.x, y: center.y + maxRadius)
                            )
                        )
                        context.stroke(
                            poly,
                            with: .color(IceHue.sky.mark),
                            style: StrokeStyle(lineWidth: 2.3, lineJoin: .round)
                        )

                        for (idx, pt) in currentPts.enumerated() {
                            let isSelected = facets[idx].kind == selectedFacet
                            let dotColor = IceHue.sky.mark
                            if isSelected {
                                let halo = CGRect(x: pt.x - 10, y: pt.y - 10, width: 20, height: 20)
                                context.fill(Path(ellipseIn: halo), with: .color(dotColor.opacity(0.24)))
                            }
                            let d: CGFloat = isSelected ? 10 : 8
                            let rect = CGRect(x: pt.x - d / 2, y: pt.y - d / 2, width: d, height: d)
                            context.fill(Path(ellipseIn: rect), with: .color(dotColor))
                            context.stroke(Path(ellipseIn: rect), with: .color(.white), lineWidth: 2)
                        }
                    }
                }
                .scaleEffect(unfoldScale, anchor: .center)
                .opacity(unfoldScale > 0.2 ? 1.0 : 0.0)

                ForEach(Array(facets.enumerated()), id: \.element.id) { idx, facet in
                    let pos = IceRadarGeometry.vertex(
                        index: idx,
                        count: facets.count,
                        radius: labelRadius,
                        center: center
                    )
                    let isSelected = selectedFacet == facet.kind
                    let c = isSelected ? IcePalette.sky : IcePalette.ink

                    Button {
                        withAnimation(IceSpring.crisp) {
                            selectedFacet = isSelected ? nil : facet.kind
                        }
                    } label: {
                        VStack(spacing: 2) {
                            Text(facet.kind.rawValue).font(.caption.weight(.medium))
                            Text(IceFormat.temperature(facet.temperature, decimals: 1))
                                .font(.footnote.bold().monospacedDigit())
                                .foregroundStyle(isSelected ? IcePalette.sky : IcePalette.thermalColor(for: facet.temperature))
                        }
                        .foregroundStyle(c)
                        .lineLimit(1).minimumScaleFactor(0.72)
                        .frame(width: 66, height: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .position(x: min(w - 33, max(33, pos.x)), y: pos.y)
                }
            }
        }
    }
}
