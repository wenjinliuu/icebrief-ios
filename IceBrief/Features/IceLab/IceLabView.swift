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
        if let server = dto?.cryoMetrics { return server }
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
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    cryoHeroAndTelemetryStage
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

    // MARK: - 1. Pure-White Living Ice Core & 2×2 Cryo Instruments

    private var cryoHeroAndTelemetryStage: some View {
        let tempColor = IcePalette.thermalColor(for: snapshot.compositeTemperature)
        let meltSign = cryo.meltRate1d >= 0 ? "+" : ""
        let meltColor = abs(cryo.meltRate1d) >= 1.5 ? (cryo.meltRate1d > 0 ? IcePalette.amber : IcePalette.sky) : IcePalette.aqua
        let depthColor = cryo.iceDepth >= 72 ? IcePalette.sky : cryo.iceDepth >= 48 ? IcePalette.aqua : IcePalette.amber
        let crackColor = cryo.crackIndex >= 12 ? IcePalette.coral : cryo.crackIndex >= 8 ? IcePalette.amber : IcePalette.aqua

        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("综合冰温 · 90日 P\(snapshot.percentile90d)")
                        .font(.footnote.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.inkSecondary)

                    Text(IceFormat.temperature(snapshot.compositeTemperature, decimals: 1))
                        .font(.system(size: 46, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .tracking(-1.2)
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
                        .fill(IcePalette.hairline)
                        .frame(width: 0.5)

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
                        .fill(IcePalette.hairline)
                        .frame(width: 0.5)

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
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .background(Color.white)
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

        return VStack(alignment: .leading, spacing: 16) {
            IceSectionHeader("六面冰晶雷达", trailingTitle: "点维度对比 30 日基线")

            IceRadarHexagonChart(
                facets: facets,
                selectedFacet: $selectedFacetKind,
                unfoldScale: radarAppeared ? 1.0 : 0.15
            )
            .frame(height: 234)
            .sensoryFeedback(.selection, trigger: selectedFacetKind)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ice_radar_canvas")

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
                            Text(String(format: "较基线 %+.1f°", delta))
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
                trailingTitle: cracks.isEmpty ? "冰面完整" : "\(cracks.count) 组显著背离"
            )
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 8)

            if cracks.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(IcePalette.aqua)
                    Text("六大维度及 AI 核心链路温差均低于 8.0°C 冰裂阈值，活跃度结构均衡。")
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
                            IcePillBadge(String(format: "温差 %.1f°C", crack.deltaTemperature), color: IcePalette.coral)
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

    // MARK: - 4. Interactive 30-Day Ice Profile

    private var profile30dSection: some View {
        let indexed = Array(history30d.enumerated())
        let activePoint: IceHistoryPointDTO? = {
            guard let idx = selectedHistoryIndex, idx >= 0, idx < history30d.count else { return nil }
            return history30d[idx]
        }()

        return VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader("冰层剖面 · 30 日走势", trailingTitle: "拖动曲线查读数")

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let pt = activePoint ?? history30d.last {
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
                            colors: [IcePalette.sky.opacity(0.20), IcePalette.aqua.opacity(0.01)],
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
                        .foregroundStyle(IcePalette.ink.opacity(0.45))
                        .lineStyle(StrokeStyle(lineWidth: 1.0, dash: [3, 3]))

                    PointMark(
                        x: .value("选中日", sel),
                        y: .value("选中冰温", pt.composite)
                    )
                    .foregroundStyle(IcePalette.thermalColor(for: pt.composite))
                    .symbolSize(70)
                }
            }
            .chartXSelection(value: $selectedHistoryIndex)
            .chartYScale(domain: 0...35)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing, values: [0, 10, 20, 30]) { val in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                        .foregroundStyle(IcePalette.hairline)
                    AxisValueLabel {
                        if let n = val.as(Int.self) {
                            Text("\(n)°")
                                .font(.system(size: 10.5))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                    }
                }
            }
            .frame(height: 164)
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
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.white)
    }

    // MARK: - 5. 8-Tile Interactive Ice Matrix

    private var matrixSection: some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
        return VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader("跨资产与核心链矩阵", trailingTitle: "点击钻取")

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

                    for (ringIdx, level) in [0.33, 0.66, 1.0].enumerated() {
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
                        context.stroke(gridPath, with: .color(IcePalette.hairline), lineWidth: ringIdx == 2 ? 1.0 : 0.75)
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
                            Text("\(Int(facet.temperature.rounded()))°")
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
