import Charts
import SwiftUI

struct IceLabView: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedFacetKind: IceFacetKind?
    @State private var selectedHistoryIndex: Int?
    @State private var radarAppeared = false
    @State private var showGlossary = false

    private var dto: IceIndexDTO? {
        store.iceLab?.iceIndex ?? store.today?.iceIndex
    }

    private var snapshot: IceIndexSnapshot {
        store.currentIceSnapshot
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

    private var cryo: CryoMetricsDTO {
        if let server = dto?.cryoMetrics { return server }
        let temps = snapshot.facets.map(\.temperature)
        let spread = (temps.max() ?? 0) - (temps.min() ?? 0)
        let mean = temps.isEmpty ? 0.0 : temps.reduce(0, +) / Double(temps.count)
        let std = sqrt(temps.reduce(0) { $0 + pow($1 - mean, 2) } / Double(max(1, temps.count)))
        let depth = Int(min(98, max(10, (100.0 - std * 2.3).rounded())))
        return CryoMetricsDTO(
            meltRate1d: 0.0,
            meltRate5d: 0.0,
            meltTrendLabel: "冰温平稳",
            iceDepth: depth,
            iceDepthLabel: depth >= 70 ? "厚冰稳态" : depth >= 45 ? "中层承重" : "薄冰易碎",
            crackIndex: (spread * 10).rounded() / 10,
            crackLevel: spread >= 28 ? "强裂背离" : spread >= 18 ? "显著背离" : spread >= 10 ? "温和分化" : "冰面完整",
            coreConcentrationPct: 50,
            coreConcentrationLabel: "核心联动",
            surfaceSummary: "\(snapshot.band.plainSummary)；冰层厚度 \(depth)，大盘跨维温差 \(String(format: "%.1f°", spread))"
        )
    }

    private var cracks: [IceCrackDTO] {
        store.iceLab?.cracks ?? store.today?.iceIndex.cracks ?? []
    }

    private var history30d: [IceHistoryPointDTO] {
        if let hist = store.iceLab?.history30d, !hist.isEmpty {
            return hist
        }
        return [
            IceHistoryPointDTO(
                day: dto?.day ?? "今日",
                composite: snapshot.compositeTemperature,
                band: snapshot.band.rawValue,
                anchorLabel: dto?.anchorLabel
            )
        ]
    }

    private var matrixTiles: [IceMatrixTileDTO] {
        store.iceLab?.matrix ?? dto?.matrix ?? []
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    cryoHeroAndTelemetryStage
                    if let bed = macroIceBed {
                        IceSectionBand()
                        macroIceBedSection(bed)
                    }
                    if let overlay = aiOverlay {
                        IceSectionBand()
                        aiMainlineComparisonSection(overlay)
                    }
                    IceSectionBand()
                    radarAndFacetsSection
                    IceSectionBand()
                    cracksSection
                    IceSectionBand()
                    profile30dSection
                    if !matrixTiles.isEmpty {
                        IceSectionBand()
                        matrixSection
                    }

                    Text(store.iceLab?.disclaimer ?? AppConfig.complianceDisclaimer)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                        .lineSpacing(3)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 18)
                }
            }
            .background(Color.white.ignoresSafeArea())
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

    // MARK: - 1. Pure-White Living Ice Core & 2×2 Cryo Instruments

    private var cryoHeroAndTelemetryStage: some View {
        let tempColor = IcePalette.thermalColor(for: snapshot.compositeTemperature)
        let meltColor = abs(cryo.meltRate1d) >= 8.0
            ? (cryo.meltRate1d > 0 ? IcePalette.amber : IcePalette.deepFrost)
            : IcePalette.aqua
        let depthColor = cryo.iceDepth >= 70 ? IcePalette.sky : cryo.iceDepth >= 45 ? IcePalette.aqua : IcePalette.amber
        let crackColor = cryo.crackIndex >= 28 ? IcePalette.coral : cryo.crackIndex >= 18 ? IcePalette.amber : IcePalette.aqua
        let plainSubtitle = dto?.plainSummary ?? snapshot.band.plainSummary

        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 5) {
                        Text("综合冰度 · 美股风险温度 · 90日 P\(snapshot.percentile90d)")
                            .font(.footnote.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.inkSecondary)
                        Button {
                            showGlossary = true
                        } label: {
                            Image(systemName: "info.circle")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(IcePalette.sky)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("查看冰度指标说明")
                    }

                    Text(IceFormat.temperature(snapshot.compositeTemperature, decimals: 1))
                        .font(.system(size: 46, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .tracking(-1.2)
                        .foregroundStyle(IcePalette.ink)
                        .contentTransition(.numericText(value: snapshot.compositeTemperature))

                    HStack(spacing: 6) {
                        IcePillBadge(snapshot.band.rawValue, color: tempColor)
                        Text(plainSubtitle)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                }

                Spacer(minLength: 6)

                LivingIceCoreView(
                    band: snapshot.band,
                    size: 110,
                    animated: !showGlossary
                )
            }

            VStack(spacing: 5) {
                IceThermalTrackView(
                    progress: IceIndexCalculator.normalizedProgress(for: snapshot.compositeTemperature),
                    thumbColor: tempColor
                )
                HStack {
                    Text("-50° 极寒")
                    Spacer()
                    Text("-15°")
                    Spacer()
                    Text("0° 冰点")
                    Spacer()
                    Text("+15°")
                    Spacer()
                    Text("+50° 沸腾")
                }
                .font(.system(size: 11, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(IcePalette.inkTertiary)
            }

            Text(cryo.surfaceSummary)
                .font(.footnote)
                .foregroundStyle(IcePalette.inkSecondary)
                .lineSpacing(3)

            IceHairline()

            VStack(spacing: 14) {
                HStack(alignment: .top, spacing: 16) {
                    cryoMetricCell(
                        title: "温变速率",
                        plainSubtitle: "日/5日变化斜率",
                        value: IceFormat.deltaTemperature(cryo.meltRate1d, decimals: 1),
                        badge: cryo.meltTrendLabel,
                        detail: "较 5 日前 \(IceFormat.deltaTemperature(cryo.meltRate5d, decimals: 1))",
                        progress: min(1.0, max(0.08, (cryo.meltRate5d + 30.0) / 60.0)),
                        color: meltColor
                    )

                    Rectangle()
                        .fill(IcePalette.hairline)
                        .frame(width: 0.5)

                    cryoMetricCell(
                        title: "冰层厚度",
                        plainSubtitle: "市场结构稳固度",
                        value: "\(cryo.iceDepth)",
                        badge: cryo.iceDepthLabel,
                        detail: "离散 σ \(String(format: "%.1f°", dto?.dispersionStd ?? 0))",
                        progress: Double(cryo.iceDepth) / 100.0,
                        color: depthColor
                    )
                }

                IceHairline()

                HStack(alignment: .top, spacing: 16) {
                    cryoMetricCell(
                        title: "冰裂指数",
                        plainSubtitle: "大盘跨市场分歧",
                        value: String(format: "%.1f°", cryo.crackIndex),
                        badge: cryo.crackLevel,
                        detail: "大盘结构温差（阈值 18°）",
                        progress: min(1.0, cryo.crackIndex / 45.0),
                        color: crackColor
                    )

                    Rectangle()
                        .fill(IcePalette.hairline)
                        .frame(width: 0.5)

                    cryoMetricCell(
                        title: "AI 焦点占比",
                        plainSubtitle: "期权异动校准占比",
                        value: "\(cryo.coreConcentrationPct)%",
                        badge: cryo.coreConcentrationLabel,
                        detail: "贝叶斯平滑防跳变",
                        progress: Double(cryo.coreConcentrationPct) / 100.0,
                        color: IcePalette.indigo
                    )
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .background(Color.white)
    }

    private func cryoMetricCell(
        title: String,
        plainSubtitle: String,
        value: String,
        badge: String,
        detail: String,
        progress: Double,
        color: Color
    ) -> some View {
        Button {
            showGlossary = true
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    Text(title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.ink)
                    Image(systemName: "info.circle")
                        .font(.system(size: 10.5))
                        .foregroundStyle(IcePalette.inkTertiary)
                    Spacer(minLength: 2)
                    Text(badge)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(color)
                        .lineLimit(1)
                }

                Text(plainSubtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(IcePalette.inkTertiary)

                Text(value)
                    .font(.title3.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.ink)

                IceProgressBar(progress: progress, color: color, height: 4.5)

                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(IcePalette.inkTertiary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 1.25 Independent Macro Ice Bed (Slow Liquidity & Financial Conditions Backdrop)

    private func macroIceBedSection(_ bed: MacroIceBedDTO) -> some View {
        let bedColor: Color = bed.temperature >= 12.0
            ? IcePalette.sage
            : bed.temperature <= -8.0
                ? IcePalette.coral
                : IcePalette.indigo

        return VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader(
                "宏观冰床（独立地基）",
                subtitle: "不混入日频 6 维，专辨情绪重定价与流动性危机",
                trailingTitle: bed.statusLabel
            ) {
                store.showIceLab = false
                store.activeExploreTab = 1
                store.selectedTab = .explore
            }

            HStack(spacing: 10) {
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
                .iceSubTile(cornerRadius: 10)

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
                .iceSubTile(cornerRadius: 10)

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
                .iceSubTile(cornerRadius: 10)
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
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.white)
    }

    // MARK: - 1.5 Independent AI Mainline Companion Thermometer

    private func aiMainlineComparisonSection(_ overlay: IceChainOverlayDTO) -> some View {
        let aiColor = IcePalette.thermalColor(for: overlay.temperature)
        let marketColor = IcePalette.thermalColor(for: snapshot.compositeTemperature)
        let spreadColor = abs(overlay.spreadVsMarket) >= 18
            ? (overlay.spreadVsMarket > 0 ? IcePalette.amber : IcePalette.sky)
            : IcePalette.aqua
        let subtitle = overlay.scaleMode == "bottom_up_us_ai_chain"
            ? "8 层 27 美股环节全量复权价量自下而上聚合"
            : "同标尺对比美股大盘与 AI 产业链冷暖"

        return VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader(
                "AI 主线对照（副表）",
                subtitle: subtitle,
                trailingTitle: "探索 AI 链"
            ) {
                store.showIceLab = false
                store.activeExploreTab = 0
                store.activeExploreLayer = nil
                store.activeExploreSegment = nil
                store.selectedTab = .explore
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("美股大盘")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(IcePalette.inkSecondary)
                    Text(IceFormat.temperature(snapshot.compositeTemperature, decimals: 1))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(marketColor)
                    Text(snapshot.band.shortLabel)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(IcePalette.inkTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(11)
                .iceSubTile(cornerRadius: 10)

                VStack(alignment: .leading, spacing: 4) {
                    Text("AI 核心主线")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(IcePalette.inkSecondary)
                    Text(IceFormat.temperature(overlay.temperature, decimals: 1))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(aiColor)
                    Text(overlay.band)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(IcePalette.inkTertiary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(11)
                .iceSubTile(cornerRadius: 10)

                VStack(alignment: .leading, spacing: 4) {
                    Text("主线温差")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(IcePalette.inkSecondary)
                    Text(IceFormat.deltaTemperature(overlay.spreadVsMarket, decimals: 1))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(spreadColor)
                    Text(overlay.spreadLabel)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(spreadColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(11)
                .iceSubTile(cornerRadius: 10)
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
                .lineSpacing(2)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.white)
    }

    // MARK: - 2. Interactive Six-Facet Crystal Radar + Breakdown

    private var radarAndFacetsSection: some View {
        let facets = snapshot.facets
        let activeFacet = facets.first(where: { $0.kind == selectedFacetKind })

        return VStack(alignment: .leading, spacing: 16) {
            IceSectionHeader(
                "六大正交风险维度",
                subtitle: "外圈 +50° · 中圈 0° 中枢 · 中心 -50°",
                trailingTitle: "点维度看释义"
            )

            IceRadarHexagonChart(
                facets: facets,
                selectedFacet: $selectedFacetKind,
                unfoldScale: radarAppeared ? 1.0 : 0.15
            )
            .frame(height: 242)
            .sensoryFeedback(.selection, trigger: selectedFacetKind)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ice_radar_canvas")

            if let activeFacet {
                let delta = activeFacet.temperature - activeFacet.baseline30d
                let c = IcePalette.thermalColor(for: activeFacet.temperature)
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(activeFacet.kind.rawValue)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(IcePalette.ink)
                            Text("· \(activeFacet.kind.plainTitle)")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(IcePalette.inkSecondary)
                            Text(IceFormat.temperature(activeFacet.temperature, decimals: 1))
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(c)
                        }
                        if !activeFacet.summary.isEmpty {
                            Text("\(activeFacet.summary)（较 30 日基线 \(IceFormat.deltaTemperature(delta, decimals: 1))）")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(IcePalette.ink)
                        }
                        Text(activeFacet.kind.plainExplanation)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineSpacing(2)
                    }
                    Spacer()
                    Button {
                        withAnimation(IceSpring.crisp) { selectedFacetKind = nil }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(12)
                .background(c.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .transition(.opacity)
            }

            IceHairline()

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
                                    .foregroundStyle(delta >= 5 ? IcePalette.amber : delta <= -5 ? IcePalette.sky : IcePalette.inkSecondary)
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
                                height: isFocused ? 6.5 : 5.0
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
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .background(Color.white)
    }

    // MARK: - 3. Ice Cracks Divergence

    private var cracksSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            IceSectionHeader(
                "冰裂背离监测",
                subtitle: "跨市场或大盘与主线温差 ≥ 18° 时触发结构提醒",
                trailingTitle: cracks.isEmpty ? "冰面完整" : "\(cracks.count) 组显著背离"
            )
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 8)

            if cracks.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(IcePalette.aqua)
                    Text("六大市场维度及 AI 主线温差均低于 18.0° 冰裂阈值，跨市场方向共识较一致。")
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
        .background(Color.white)
    }

    // MARK: - 4. Interactive 30-Day Ice Profile (-50° ~ +50° with 0° Freezing Axis)

    private var profile30dSection: some View {
        let indexed = Array(history30d.enumerated())
        let activePoint: IceHistoryPointDTO? = {
            guard let idx = selectedHistoryIndex, idx >= 0, idx < history30d.count else { return nil }
            return history30d[idx]
        }()

        return VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader("冰层剖面 · 30 日走势", subtitle: "虚线为 0° 冰点中轴", trailingTitle: "拖动查读数")

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let pt = activePoint ?? history30d.last {
                    let c = IcePalette.thermalColor(for: pt.composite)
                    Text(IceFormat.temperature(pt.composite, decimals: 1))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(c)
                        .contentTransition(.numericText(value: pt.composite))
                    Text(pt.day)
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.inkSecondary)
                    IcePillBadge(pt.band, color: c)
                    Spacer()
                    if let anchor = pt.anchorLabel, !anchor.isEmpty {
                        Text(anchor)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.amber)
                            .lineLimit(1)
                    }
                }
            }

            Chart {
                RuleMark(y: .value("冰点", 0))
                    .foregroundStyle(IcePalette.inkTertiary.opacity(0.65))
                    .lineStyle(StrokeStyle(lineWidth: 1.0, dash: [4, 3]))

                ForEach(indexed, id: \.element.id) { idx, point in
                    LineMark(
                        x: .value("序号", idx),
                        y: .value("冰度", point.composite)
                    )
                    .interpolationMethod(.monotone)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [IcePalette.coral, IcePalette.amber, IcePalette.aqua, IcePalette.sky, IcePalette.deepFrost],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .lineStyle(StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round))

                    if point.anchorLabel != nil || idx == indexed.count - 1 {
                        PointMark(
                            x: .value("序号", idx),
                            y: .value("冰度", point.composite)
                        )
                        .foregroundStyle(idx == indexed.count - 1 ? IcePalette.thermalColor(for: point.composite) : IcePalette.amber)
                        .symbolSize(44)
                    }
                }

                if let sel = selectedHistoryIndex, sel >= 0, sel < history30d.count {
                    let pt = history30d[sel]
                    RuleMark(x: .value("选中日", sel))
                        .foregroundStyle(IcePalette.ink.opacity(0.45))
                        .lineStyle(StrokeStyle(lineWidth: 1.0, dash: [3, 3]))

                    PointMark(
                        x: .value("选中日", sel),
                        y: .value("选中冰度", pt.composite)
                    )
                    .foregroundStyle(IcePalette.thermalColor(for: pt.composite))
                    .symbolSize(70)
                }
            }
            .chartXSelection(value: $selectedHistoryIndex)
            .chartYScale(domain: -50...50)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing, values: [-50, -30, 0, 30, 50]) { val in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                        .foregroundStyle(IcePalette.hairline)
                    AxisValueLabel {
                        if let n = val.as(Int.self) {
                            Text(n > 0 ? "+\(n)°" : "\(n)°")
                                .font(.system(size: 10.5))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                    }
                }
            }
            .frame(height: 174)
            .sensoryFeedback(.selection, trigger: selectedHistoryIndex)

            let anchors = history30d.compactMap(\.anchorLabel).prefix(4)
            if !anchors.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(Array(anchors), id: \.self) { label in
                            IcePillBadge(label, color: IcePalette.amber)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.white)
    }

    // MARK: - 5. 8-Tile Interactive Ice Matrix

    private var matrixSection: some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
        return VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader("跨资产与核心链矩阵", subtitle: "同一 -50° ～ +50° 冰度标尺", trailingTitle: "点击钻取")

            LazyVGrid(columns: cols, spacing: 8) {
                ForEach(matrixTiles.prefix(8)) { tile in
                    let color = IcePalette.thermalColor(for: tile.temperature)
                    Button {
                        store.handleMatrixDrill(tile: tile)
                    } label: {
                        VStack(spacing: 5) {
                            Text(tile.label)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(IcePalette.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text(IceFormat.temperature(tile.temperature, decimals: 0))
                                .font(.headline.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(color)
                            Text(tile.band)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .padding(.horizontal, 4)
                        .background(IcePalette.thermalSurface(for: tile.temperature), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .iceCrystallinePress()
                }
            }
            .accessibilityIdentifier("ice_matrix_grid")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.white)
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
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("核心冰象名词解释")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                        Text("冰度以物理中枢与 3 年/1 年历史分位混合标定为 0° 冰点，负温对应避险承压，正温对应风险偏好扩张，全部由公开全收益数据确定性计算。")
                            .font(.footnote)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineSpacing(3)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 12)

                    IceHairline()

                    ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                        VStack(alignment: .leading, spacing: 5) {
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

                    IceSectionBand()

                    VStack(alignment: .leading, spacing: 10) {
                        Text("7 档冰度温标对照（-50° ～ +50°）")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(IcePalette.ink)

                        Text("ice.band.preview.hint")
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)

                        ForEach(IceThermalBand.allCases, id: \.rawValue) { band in
                            let expanded = previewBand == band
                            Button {
                                previewBand = expanded ? nil : band
                            } label: {
                                HStack(spacing: 12) {
                                    LivingIceCoreView(band: band, size: expanded ? 104 : 48, animated: expanded)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(band.rawValue)
                                            .font(.footnote.bold())
                                            .foregroundStyle(IcePalette.ink)
                                        Text(band.rangeLabel)
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(IcePalette.thermalColor(for: band.representativeTemperature))
                                        Text(band.plainSummary)
                                            .font(.caption)
                                            .foregroundStyle(IcePalette.inkSecondary)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                                        .font(.caption)
                                        .foregroundStyle(IcePalette.inkTertiary)
                                        .accessibilityHidden(true)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(expanded ? .isSelected : [])
                            .accessibilityIdentifier("preview-" + band.iceAssetName)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)

                    IceSectionBand()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("六大正交市场风险因子")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(IcePalette.ink)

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
                                    Text("权重 \(Int((kind.defaultWeight * 100).rounded()))%")
                                        .font(.caption.weight(.semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.sky)
                                }
                                Text(kind.plainExplanation)
                                    .font(.footnote)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .lineSpacing(2.5)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                }
            }
            .background(Color.white.ignoresSafeArea())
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
            let maxRadius = min(w, h) * 0.345
            let labelRadius = maxRadius + 28

            ZStack {
                Canvas { context, _ in
                    let count = max(facets.count, 6)

                    // 三环：0.20 (-30° 极寒线)、0.50 (0° 冰点中轴)、1.00 (+50° 沸腾外框)
                    for (ringIdx, level) in [0.20, 0.50, 1.0].enumerated() {
                        var gridPath = Path()
                        for i in 0..<count {
                            let pt = IceRadarGeometry.vertex(index: i, count: count, radius: maxRadius * level, center: center)
                            if i == 0 { gridPath.move(to: CGPoint(x: pt.x, y: pt.y)) }
                            else { gridPath.addLine(to: CGPoint(x: pt.x, y: pt.y)) }
                        }
                        gridPath.closeSubpath()
                        if ringIdx == 2 {
                            context.fill(gridPath, with: .color(IcePalette.subSurface.opacity(0.6)))
                        }
                        let isZeroRing = ringIdx == 1
                        context.stroke(
                            gridPath,
                            with: .color(isZeroRing ? IcePalette.aqua.opacity(0.55) : IcePalette.hairline),
                            style: isZeroRing
                                ? StrokeStyle(lineWidth: 1.1, dash: [3, 3])
                                : StrokeStyle(lineWidth: ringIdx == 2 ? 1.0 : 0.75)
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
                            with: .color(isSelectedSpoke ? IcePalette.sky.opacity(0.75) : IcePalette.hairline),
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
                            with: .color(IcePalette.inkTertiary.opacity(0.6)),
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
                        context.fill(
                            poly,
                            with: .linearGradient(
                                Gradient(colors: [IcePalette.sky.opacity(0.22), IcePalette.aqua.opacity(0.12)]),
                                startPoint: CGPoint(x: center.x, y: center.y - maxRadius),
                                endPoint: CGPoint(x: center.x, y: center.y + maxRadius)
                            )
                        )
                        context.stroke(
                            poly,
                            with: .color(IcePalette.sky),
                            style: StrokeStyle(lineWidth: 2.2, lineJoin: .round)
                        )

                        for (idx, pt) in currentPts.enumerated() {
                            let isSelected = facets[idx].kind == selectedFacet
                            let dotColor = IcePalette.thermalColor(for: facets[idx].temperature)
                            if isSelected {
                                let halo = CGRect(x: pt.x - 10, y: pt.y - 10, width: 20, height: 20)
                                context.fill(Path(ellipseIn: halo), with: .color(dotColor.opacity(0.22)))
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
                    let c = IcePalette.thermalColor(for: facet.temperature)

                    Button {
                        withAnimation(IceSpring.crisp) {
                            selectedFacet = isSelected ? nil : facet.kind
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Text(facet.kind.rawValue)
                                .font(.system(size: 11.5, weight: isSelected ? .bold : .semibold))
                                .foregroundStyle(isSelected ? Color.white : IcePalette.ink)
                            Text(IceFormat.temperature(facet.temperature, decimals: 0))
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(isSelected ? Color.white : c)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isSelected ? c : IcePalette.subSurface)
                        )
                    }
                    .buttonStyle(.plain)
                    .position(x: pos.x, y: pos.y)
                }
            }
        }
    }
}
