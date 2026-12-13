import Charts
import SwiftUI

struct IceLabView: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedFacetKind: IceFacetKind?
    @State private var selectedHistoryIndex: Int?
    @State private var radarAppeared = false

    private var dto: IceIndexDTO? {
        store.iceLab?.iceIndex ?? store.today?.iceIndex
    }

    private var snapshot: IceIndexSnapshot {
        store.currentIceSnapshot
    }

    private var cryo: CryoMetricsDTO {
        if let server = dto?.cryoMetrics {
            return server
        }
        let temps = snapshot.facets.map(\.temperature)
        let spread = (temps.max() ?? 12) - (temps.min() ?? 12)
        let mean = temps.isEmpty ? 12.0 : temps.reduce(0, +) / Double(temps.count)
        let std = sqrt(temps.reduce(0) { $0 + pow($1 - mean, 2) } / Double(max(1, temps.count)))
        let depth = Int(min(98, max(12, (100.0 - std * 7.5).rounded())))
        return CryoMetricsDTO(
            meltRate1d: 0.0,
            meltRate5d: ((snapshot.compositeTemperature - 12.0) * 10).rounded() / 10,
            meltTrendLabel: "稳态凝结",
            iceDepth: depth,
            iceDepthLabel: depth >= 72 ? "厚冰稳态" : depth >= 48 ? "中层均衡" : "薄冰易碎",
            crackIndex: (spread * 10).rounded() / 10,
            crackLevel: spread >= 12 ? "强裂背离" : spread >= 8 ? "显著背离" : spread >= 4.5 ? "温和分化" : "冰面完整",
            coreConcentrationPct: 50,
            coreConcentrationLabel: "核心联动",
            surfaceSummary: "冰层厚度 \(depth)，跨维度温差 \(String(format: "%.1f", spread))°C"
        )
    }

    private var cracks: [IceCrackDTO] {
        store.iceLab?.cracks ?? store.today?.iceIndex.cracks ?? []
    }

    private var history30d: [IceHistoryPointDTO] {
        store.iceLab?.history30d ?? [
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
            ZStack {
                IceFrostBackground(temperature: snapshot.compositeTemperature)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 22) {
                        cryoHeroAndTelemetryStage
                        radarAndFacetsSection
                        cracksSection
                        profile30dSection
                        if !matrixTiles.isEmpty {
                            matrixSection
                        }

                        Text(store.iceLab?.disclaimer ?? AppConfig.complianceDisclaimer)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkTertiary)
                            .lineSpacing(3)
                            .padding(.horizontal, 2)
                            .padding(.bottom, 16)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                }
                .scrollIndicators(.hidden)
                .scrollEdgeEffectStyle(.soft, for: .all)
            }
            .navigationTitle("冰度全景")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("ice_lab_done_button")
                }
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

    // MARK: - 1. Living Ice Core & 2×2 Swiss Cryo Telemetry

    private var cryoHeroAndTelemetryStage: some View {
        let tempColor = IcePalette.thermalColor(for: snapshot.compositeTemperature)
        let meltSign = cryo.meltRate1d >= 0 ? "+" : ""
        let meltColor = abs(cryo.meltRate1d) >= 1.5 ? (cryo.meltRate1d > 0 ? IcePalette.amber : IcePalette.sky) : IcePalette.aqua
        let depthColor = cryo.iceDepth >= 72 ? IcePalette.sky : cryo.iceDepth >= 48 ? IcePalette.aqua : IcePalette.amber
        let crackColor = cryo.crackIndex >= 12 ? IcePalette.coral : cryo.crackIndex >= 8 ? IcePalette.amber : IcePalette.aqua

        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("综合冰温 · P\(snapshot.percentile90d)")
                        .font(.footnote.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.inkSecondary)

                    Text(IceFormat.temperature(snapshot.compositeTemperature, decimals: 1))
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .tracking(-1.0)
                        .foregroundStyle(IcePalette.ink)
                        .contentTransition(.numericText(value: snapshot.compositeTemperature))

                    IcePillBadge(snapshot.band.rawValue, color: tempColor)
                }

                Spacer(minLength: 6)

                LivingIceCoreView(
                    temperature: snapshot.compositeTemperature,
                    iceDepth: cryo.iceDepth,
                    crackCount: cracks.count,
                    crackIndex: cryo.crackIndex,
                    size: 110,
                    animated: true
                )
            }

            Text(cryo.surfaceSummary)
                .font(.footnote)
                .foregroundStyle(IcePalette.inkSecondary)
                .lineSpacing(3)

            IceHairline()

            // 2 × 2 极简精密仪表象限（无套娃卡片边框，以十字冰线切割）
            VStack(spacing: 14) {
                HStack(alignment: .top, spacing: 16) {
                    cryoMetricCell(
                        title: "融冰速率",
                        value: "\(meltSign)\(String(format: "%.1f°", cryo.meltRate1d))",
                        badge: cryo.meltTrendLabel,
                        detail: String(format: "较5日均温 %+.1f°", cryo.meltRate5d),
                        progress: min(1.0, max(0.08, (cryo.meltRate5d + 10.0) / 20.0)),
                        color: meltColor
                    )

                    Rectangle()
                        .fill(IcePalette.hairline.opacity(0.85))
                        .frame(width: 0.75)

                    cryoMetricCell(
                        title: "冰层厚度",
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
                        value: String(format: "%.1f°", cryo.crackIndex),
                        badge: cryo.crackLevel,
                        detail: "跨维最大温差",
                        progress: min(1.0, cryo.crackIndex / 18.0),
                        color: crackColor
                    )

                    Rectangle()
                        .fill(IcePalette.hairline.opacity(0.85))
                        .frame(width: 0.75)

                    cryoMetricCell(
                        title: "冰核集中度",
                        value: "\(cryo.coreConcentrationPct)%",
                        badge: cryo.coreConcentrationLabel,
                        detail: "AI 核心链异动占比",
                        progress: Double(cryo.coreConcentrationPct) / 100.0,
                        color: IcePalette.indigo
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceHeroCard(cornerRadius: 26, padding: 20, accent: tempColor)
    }

    private func cryoMetricCell(
        title: String,
        value: String,
        badge: String,
        detail: String,
        progress: Double,
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.inkSecondary)
                Spacer(minLength: 2)
                Text(badge)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(color)
                    .lineLimit(1)
            }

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
    }

    // MARK: - 2. Interactive Six-Facet Crystal Radar + Breakdown

    private var radarAndFacetsSection: some View {
        let facets = snapshot.facets
        let activeFacet = facets.first(where: { $0.kind == selectedFacetKind })

        return VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader("六面冰晶雷达", trailingTitle: "点维度对比基线")

            VStack(alignment: .leading, spacing: 16) {
                IceRadarHexagonChart(
                    facets: facets,
                    selectedFacet: $selectedFacetKind,
                    unfoldScale: radarAppeared ? 1.0 : 0.15
                )
                .frame(height: 232)
                .sensoryFeedback(.selection, trigger: selectedFacetKind)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("ice_radar_canvas")

                // 聚焦维度的即时光学读数条
                if let activeFacet {
                    let delta = activeFacet.temperature - activeFacet.baseline30d
                    let c = IcePalette.thermalColor(for: activeFacet.temperature)
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(activeFacet.kind.rawValue)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                Text(IceFormat.temperature(activeFacet.temperature, decimals: 1))
                                    .font(.subheadline.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(c)
                                Text(String(format: "较30日基线 %+.1f°", delta))
                                    .font(.caption.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(delta >= 3 ? IcePalette.amber : delta <= -3 ? IcePalette.sky : IcePalette.inkSecondary)
                            }
                            if !activeFacet.summary.isEmpty {
                                Text(activeFacet.summary)
                                    .font(.caption)
                                    .foregroundStyle(IcePalette.inkSecondary)
                            }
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
                    .background(c.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
                }

                IceHairline()

                // 6 维精准刻度列表（点击同步高亮上方雷达节点）
                VStack(spacing: 12) {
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
                                    Spacer()
                                    Text(String(format: "%+.1f°", delta))
                                        .font(.caption.weight(.semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(delta >= 3 ? IcePalette.amber : delta <= -3 ? IcePalette.sky : IcePalette.inkSecondary)
                                    Text(IceFormat.temperature(facet.temperature, decimals: 1))
                                        .font(.footnote.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(color)
                                        .frame(width: 48, alignment: .trailing)
                                }

                                IceProgressBar(
                                    progress: facet.temperature / IceIndexCalculator.maxTemperature,
                                    color: color,
                                    baselineMark: facet.baseline30d / IceIndexCalculator.maxTemperature,
                                    height: isFocused ? 6.5 : 5.0
                                )

                                if !facet.summary.isEmpty {
                                    Text(facet.summary)
                                        .font(.caption)
                                        .foregroundStyle(IcePalette.inkSecondary)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.vertical, 2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 22, padding: 18)
        }
    }

    // MARK: - 3. Ice Cracks Divergence

    private var cracksSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader(
                "冰裂背离监测",
                trailingTitle: cracks.isEmpty ? "冰面完整" : "\(cracks.count) 组显著背离"
            )

            VStack(alignment: .leading, spacing: 0) {
                if cracks.isEmpty {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(IcePalette.aqua)
                        Text("六大维度及 AI 核心链路温差均低于 8.0°C 冰裂阈值，活跃度结构均衡。")
                            .font(.footnote)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .lineSpacing(3)
                    }
                    .padding(16)
                } else {
                    ForEach(Array(cracks.enumerated()), id: \.element.id) { idx, crack in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(crack.title)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                Spacer()
                                IcePillBadge(String(format: "温差 %.1f°C", crack.deltaTemperature), color: IcePalette.coral)
                            }
                            Text(crack.description)
                                .font(.footnote)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineSpacing(3)
                        }
                        .padding(16)
                        if idx < cracks.count - 1 {
                            IceHairline(insetLeading: 16)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(cracks.isEmpty ? IcePalette.hairline : IcePalette.amber.opacity(0.32), lineWidth: 0.75)
            )
        }
    }

    // MARK: - 4. Interactive 30-Day Ice Profile (手指滑动 Scrub)

    private var profile30dSection: some View {
        let indexed = Array(history30d.enumerated())
        let activePoint: IceHistoryPointDTO? = {
            guard let idx = selectedHistoryIndex, idx >= 0, idx < history30d.count else { return nil }
            return history30d[idx]
        }()

        return VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("冰层剖面 · 30 日走势", trailingTitle: "拖动曲线查日度读数")

            VStack(alignment: .leading, spacing: 12) {
                // 顶部动态游标读数条
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    let pt = activePoint ?? history30d.last
                    if let pt {
                        let c = IcePalette.thermalColor(for: pt.composite)
                        Text(String(format: "%.1f°C", pt.composite))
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
                    ForEach(indexed, id: \.element.id) { idx, point in
                        AreaMark(
                            x: .value("序号", idx),
                            y: .value("冰温", point.composite)
                        )
                        .interpolationMethod(.monotone)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [IcePalette.sky.opacity(0.22), IcePalette.aqua.opacity(0.01)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                        LineMark(
                            x: .value("序号", idx),
                            y: .value("冰温", point.composite)
                        )
                        .interpolationMethod(.monotone)
                        .foregroundStyle(IcePalette.sky)
                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))

                        if point.anchorLabel != nil || idx == indexed.count - 1 {
                            PointMark(
                                x: .value("序号", idx),
                                y: .value("冰温", point.composite)
                            )
                            .foregroundStyle(idx == indexed.count - 1 ? IcePalette.sky : IcePalette.amber)
                            .symbolSize(44)
                        }
                    }

                    if let sel = selectedHistoryIndex, sel >= 0, sel < history30d.count {
                        let pt = history30d[sel]
                        RuleMark(x: .value("选中日", sel))
                            .foregroundStyle(IcePalette.sky.opacity(0.55))
                            .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [3, 3]))

                        PointMark(
                            x: .value("选中日", sel),
                            y: .value("选中冰温", pt.composite)
                        )
                        .foregroundStyle(IcePalette.thermalColor(for: pt.composite))
                        .symbolSize(74)
                    }
                }
                .chartXSelection(value: $selectedHistoryIndex)
                .chartYScale(domain: 0...35)
                .chartXAxis(.hidden)
                .chartYAxis {
                    AxisMarks(position: .trailing, values: [0, 10, 20, 30]) { val in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.6, dash: [3, 3]))
                            .foregroundStyle(IcePalette.hairline)
                        AxisValueLabel {
                            if let n = val.as(Int.self) {
                                Text("\(n)°")
                                    .font(.system(size: 11))
                                    .monospacedDigit()
                                    .foregroundStyle(IcePalette.inkTertiary)
                            }
                        }
                    }
                }
                .frame(height: 152)
                .sensoryFeedback(.selection, trigger: selectedHistoryIndex)

                let anchors = history30d.compactMap(\.anchorLabel).prefix(3)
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
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 20, padding: 16)
        }
    }

    // MARK: - 5. 8-Tile Interactive Ice Matrix

    private var matrixSection: some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 9), count: 4)
        return VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("跨资产与核心链冰块矩阵", trailingTitle: "点击钻取")

            LazyVGrid(columns: cols, spacing: 9) {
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
                            Text("\(Int(tile.temperature.rounded()))°")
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
                        .padding(.vertical, 12)
                        .padding(.horizontal, 4)
                        .background {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Color.white, IcePalette.thermalSurface(for: tile.temperature)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .shadow(color: color.opacity(0.06), radius: 6, x: 0, y: 2)
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(color.opacity(0.24), lineWidth: 0.75)
                        )
                    }
                    .iceCrystallinePress()
                }
            }
            .accessibilityIdentifier("ice_matrix_grid")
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

                    // 同心光学六边形晶格
                    for (ringIdx, level) in [0.33, 0.66, 1.0].enumerated() {
                        var gridPath = Path()
                        for i in 0..<count {
                            let pt = IceRadarGeometry.vertex(index: i, count: count, radius: maxRadius * level, center: center)
                            if i == 0 { gridPath.move(to: CGPoint(x: pt.x, y: pt.y)) }
                            else { gridPath.addLine(to: CGPoint(x: pt.x, y: pt.y)) }
                        }
                        gridPath.closeSubpath()
                        if ringIdx == 2 {
                            context.fill(gridPath, with: .color(IcePalette.iceMist.opacity(0.65)))
                        }
                        context.stroke(gridPath, with: .color(IcePalette.hairline), lineWidth: ringIdx == 2 ? 1.0 : 0.75)
                    }

                    // 轴线
                    for i in 0..<count {
                        let outer = IceRadarGeometry.vertex(index: i, count: count, radius: maxRadius, center: center)
                        let isSelectedSpoke = i < facets.count && facets[i].kind == selectedFacet
                        var spoke = Path()
                        spoke.move(to: CGPoint(x: center.x, y: center.y))
                        spoke.addLine(to: CGPoint(x: outer.x, y: outer.y))
                        context.stroke(
                            spoke,
                            with: .color(isSelectedSpoke ? IcePalette.sky.opacity(0.75) : IcePalette.hairline.opacity(0.85)),
                            lineWidth: isSelectedSpoke ? 1.6 : 0.75
                        )
                    }

                    // 30 日常态基线虚线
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

                // 独立光学冰晶多边形层：纯 GPU 弹簧缩放从中心展开（120fps）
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
                                Gradient(colors: [IcePalette.sky.opacity(0.24), IcePalette.aqua.opacity(0.14)]),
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

                // 可点击维度节点标签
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
                            Text("\(Int(facet.temperature.rounded()))°")
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(isSelected ? Color.white : c)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isSelected ? c : Color.white.opacity(0.9))
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(isSelected ? Color.clear : IcePalette.hairline, lineWidth: 0.75)
                        )
                    }
                    .buttonStyle(.plain)
                    .position(x: pos.x, y: pos.y)
                }
            }
        }
    }
}
