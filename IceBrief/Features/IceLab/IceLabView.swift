import Charts
import SwiftUI

struct IceLabView: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss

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
        // 本地兜底计算，确保离线或缓存过渡期也显示完整 4 项冰象指标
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
                VStack(alignment: .leading, spacing: 14) {
                    cryoHeroAndTelemetryCard
                    radarAndFacetsCard
                    cracksCard
                    profile30dCard
                    if !matrixTiles.isEmpty {
                        matrixCard
                    }
                    Text(store.iceLab?.disclaimer ?? AppConfig.complianceDisclaimer)
                        .font(.caption2)
                        .foregroundStyle(IcePalette.inkSecondary.opacity(0.85))
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(IceFrostBackground())
            .navigationTitle("冰度全景")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    IcePillBadge("冰象量化", color: IcePalette.sky)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("ice_lab_done_button")
                }
            }
            .task {
                await store.loadIceLab()
            }
            .accessibilityIdentifier("ice_lab_sheet")
        }
    }

    // MARK: - 1. Cryo Telemetry Hero (围绕「冰」字的 4 大专业量化指标)

    private var cryoHeroAndTelemetryCard: some View {
        let tempColor = IcePalette.thermalColor(for: snapshot.compositeTemperature)
        let meltSign = cryo.meltRate1d >= 0 ? "+" : ""
        let meltColor = abs(cryo.meltRate1d) >= 1.5 ? (cryo.meltRate1d > 0 ? IcePalette.amber : IcePalette.sky) : IcePalette.aqua
        let depthColor = cryo.iceDepth >= 72 ? IcePalette.sky : cryo.iceDepth >= 48 ? IcePalette.aqua : IcePalette.amber
        let crackColor = cryo.crackIndex >= 12 ? IcePalette.coral : cryo.crackIndex >= 8 ? IcePalette.amber : IcePalette.aqua

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("综合冰温 · 0°–35° 客观活跃温标")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.inkSecondary)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(IceFormat.temperature(snapshot.compositeTemperature, decimals: 1))
                            .font(.system(size: 38, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.ink)
                        IcePillBadge(
                            "\(snapshot.band.rawValue) · P\(snapshot.percentile90d)",
                            color: tempColor
                        )
                    }
                }
                Spacer()
                Image(systemName: "cube.transparent")
                    .font(.title2)
                    .foregroundStyle(IcePalette.sky)
            }

            Text(cryo.surfaceSummary)
                .font(.caption)
                .foregroundStyle(IcePalette.inkSecondary)
                .lineSpacing(2)

            // 2 × 2 专业冰象指标矩阵
            let cols = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
            LazyVGrid(columns: cols, spacing: 8) {
                cryoMetricTile(
                    icon: "flame",
                    title: "融冰速率",
                    value: "\(meltSign)\(String(format: "%.1f°", cryo.meltRate1d))/日",
                    badge: cryo.meltTrendLabel,
                    detail: String(format: "较5日均温 %+.1f°", cryo.meltRate5d),
                    progress: min(1.0, max(0.08, (cryo.meltRate5d + 10.0) / 20.0)),
                    color: meltColor
                )

                cryoMetricTile(
                    icon: "square.3.layers.3d",
                    title: "冰层厚度",
                    value: "\(cryo.iceDepth)",
                    badge: cryo.iceDepthLabel,
                    detail: "离散度 σ \(String(format: "%.1f°", dto?.dispersionStd ?? 0)) · 共识稳定度",
                    progress: Double(cryo.iceDepth) / 100.0,
                    color: depthColor
                )

                cryoMetricTile(
                    icon: "bolt.horizontal",
                    title: "冰裂指数",
                    value: String(format: "%.1f°C", cryo.crackIndex),
                    badge: cryo.crackLevel,
                    detail: "跨维与链内最大温差剪刀差",
                    progress: min(1.0, cryo.crackIndex / 18.0),
                    color: crackColor
                )

                cryoMetricTile(
                    icon: "scope",
                    title: "冰核集中度",
                    value: "\(cryo.coreConcentrationPct)%",
                    badge: cryo.coreConcentrationLabel,
                    detail: "强异动向 AI 核心链聚集占比",
                    progress: Double(cryo.coreConcentrationPct) / 100.0,
                    color: IcePalette.indigo
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    private func cryoMetricTile(
        icon: String,
        title: String,
        value: String,
        badge: String,
        detail: String,
        progress: Double,
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(color)
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(IcePalette.inkSecondary)
                Spacer()
                Text(badge)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(color)
            }

            Text(value)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(IcePalette.ink)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(IcePalette.hairline.opacity(0.85))
                    Capsule(style: .continuous)
                        .fill(color.opacity(0.85))
                        .frame(width: max(6, geo.size.width * min(max(progress, 0.04), 1.0)))
                }
            }
            .frame(height: 3.5)

            Text(detail)
                .font(.system(size: 9.5))
                .foregroundStyle(IcePalette.inkSecondary)
                .lineLimit(1)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceSubTile(cornerRadius: 12)
    }

    // MARK: - 2. Six-Facet Cryo Radar + 6-Row Quantitative Breakdown

    private var radarAndFacetsCard: some View {
        let facets = snapshot.facets

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("六面冰晶雷达 · 对比 30 日常态基线")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                Text("虚线 = 30日基线")
                    .font(.caption2)
                    .foregroundStyle(IcePalette.inkSecondary)
            }

            IceRadarHexagonChart(facets: facets)
                .frame(height: 214)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("ice_radar_canvas")

            Divider().overlay(IcePalette.hairline.opacity(0.7))

            // 6 维精准条形刻度拆解
            VStack(spacing: 10) {
                ForEach(facets) { facet in
                    let delta = facet.temperature - facet.baseline30d
                    let color = IcePalette.thermalColor(for: facet.temperature)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(facet.kind.rawValue)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(IcePalette.ink)
                            Text("权重 \(Int((facet.kind.defaultWeight * 100).rounded()))%")
                                .font(.system(size: 10))
                                .foregroundStyle(IcePalette.inkSecondary)
                            Spacer()
                            Text(String(format: "较基线 %+.1f°", delta))
                                .font(.system(size: 10, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(delta >= 3 ? IcePalette.amber : delta <= -3 ? IcePalette.sky : IcePalette.inkSecondary)
                            Text(IceFormat.temperature(facet.temperature, decimals: 1))
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(color)
                                .frame(width: 44, alignment: .trailing)
                        }

                        GeometryReader { geo in
                            let ratio = min(max(facet.temperature / IceIndexCalculator.maxTemperature, 0.02), 1.0)
                            let baseRatio = min(max(facet.baseline30d / IceIndexCalculator.maxTemperature, 0.02), 1.0)
                            ZStack(alignment: .leading) {
                                Capsule(style: .continuous)
                                    .fill(IcePalette.hairline.opacity(0.7))
                                Capsule(style: .continuous)
                                    .fill(color.opacity(0.82))
                                    .frame(width: max(6, geo.size.width * ratio))
                                Rectangle()
                                    .fill(IcePalette.ink.opacity(0.45))
                                    .frame(width: 1.5, height: 8)
                                    .offset(x: geo.size.width * baseRatio)
                            }
                        }
                        .frame(height: 6)

                        if !facet.summary.isEmpty {
                            Text(facet.summary)
                                .font(.caption2)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - 3. Ice Cracks Card

    private var cracksCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("冰裂背离监测")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                IcePillBadge(
                    cracks.isEmpty ? "冰面完整" : "\(cracks.count) 组客观背离",
                    color: cracks.isEmpty ? IcePalette.aqua : IcePalette.amber
                )
            }

            if cracks.isEmpty {
                Text("当前六大维度及 AI 核心链路温差均低于 8.0°C 冰裂阈值，市场活跃度结构保持相对均衡。")
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkSecondary)
            } else {
                VStack(spacing: 8) {
                    ForEach(cracks) { crack in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(crack.title)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                Spacer()
                                IcePillBadge(String(format: "温差 %.1f°C", crack.deltaTemperature), color: IcePalette.coral)
                            }
                            Text(crack.description)
                                .font(.caption2)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineSpacing(2)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .iceSubTile(cornerRadius: 11)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - 4. 30-Day Ice Profile Chart

    private var profile30dCard: some View {
        let indexed = Array(history30d.enumerated())

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("冰层剖面 · 30 日冰温走势")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                Text("0°–35° 温标")
                    .font(.caption2)
                    .foregroundStyle(IcePalette.inkSecondary)
            }

            Chart {
                ForEach(indexed, id: \.element.id) { idx, point in
                    AreaMark(
                        x: .value("序号", idx),
                        y: .value("冰温", point.composite)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [IcePalette.sky.opacity(0.24), IcePalette.aqua.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("序号", idx),
                        y: .value("冰温", point.composite)
                    )
                    .foregroundStyle(IcePalette.sky)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

                    if point.anchorLabel != nil || idx == indexed.count - 1 {
                        PointMark(
                            x: .value("序号", idx),
                            y: .value("冰温", point.composite)
                        )
                        .foregroundStyle(idx == indexed.count - 1 ? IcePalette.sky : IcePalette.amber)
                        .symbolSize(42)
                    }
                }
            }
            .chartYScale(domain: 0...35)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(values: [0, 10, 20, 30]) { val in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.6, dash: [3, 3]))
                        .foregroundStyle(IcePalette.hairline)
                    AxisValueLabel {
                        if let n = val.as(Int.self) {
                            Text("\(n)°")
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                    }
                }
            }
            .frame(height: 126)

            HStack {
                if let first = history30d.first {
                    Text("\(first.day.suffix(5)) (\(Int(first.composite.rounded()))°)")
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.inkSecondary)
                }
                Spacer()
                let anchors = history30d.compactMap { $0.anchorLabel }.prefix(2)
                ForEach(Array(anchors), id: \.self) { label in
                    Text("· \(label)")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(IcePalette.amber)
                        .lineLimit(1)
                }
                Spacer()
                if let last = history30d.last {
                    Text("最新 \(String(format: "%.1f°", last.composite))")
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.sky)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - 5. 8-Tile Interactive Ice Matrix

    private var matrixCard: some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("冰块矩阵 · 跨资产与核心链")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                Text("点任意冰块钻取")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
            }

            LazyVGrid(columns: cols, spacing: 8) {
                ForEach(matrixTiles.prefix(8)) { tile in
                    let color = IcePalette.thermalColor(for: tile.temperature)
                    Button {
                        store.handleMatrixDrill(tile: tile)
                    } label: {
                        VStack(spacing: 4) {
                            Text(tile.label)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(IcePalette.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text("\(Int(tile.temperature.rounded()))°")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(color)
                            Text(tile.band)
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(IcePalette.thermalSurface(for: tile.temperature))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(color.opacity(0.22), lineWidth: 0.9)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .accessibilityIdentifier("ice_matrix_grid")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }
}

// MARK: - Six-Facet Hexagon Radar Canvas

struct IceRadarHexagonChart: View {
    let facets: [IceFacetReading]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let center = IceRadarGeometry.Point2D(x: w / 2.0, y: h / 2.0)
            let maxRadius = min(w, h) * 0.34
            let labelRadius = maxRadius + 24

            ZStack {
                Canvas { context, _ in
                    let count = max(facets.count, 6)

                    for level in [0.33, 0.66, 1.0] {
                        var gridPath = Path()
                        for i in 0..<count {
                            let pt = IceRadarGeometry.vertex(index: i, count: count, radius: maxRadius * level, center: center)
                            if i == 0 {
                                gridPath.move(to: CGPoint(x: pt.x, y: pt.y))
                            } else {
                                gridPath.addLine(to: CGPoint(x: pt.x, y: pt.y))
                            }
                        }
                        gridPath.closeSubpath()
                        context.stroke(gridPath, with: .color(IcePalette.hairline), lineWidth: 0.9)
                    }

                    for i in 0..<count {
                        let outer = IceRadarGeometry.vertex(index: i, count: count, radius: maxRadius, center: center)
                        var spoke = Path()
                        spoke.move(to: CGPoint(x: center.x, y: center.y))
                        spoke.addLine(to: CGPoint(x: outer.x, y: outer.y))
                        context.stroke(spoke, with: .color(IcePalette.hairline.opacity(0.8)), lineWidth: 0.7)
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
                            with: .color(IcePalette.inkSecondary.opacity(0.45)),
                            style: StrokeStyle(lineWidth: 1.2, dash: [4, 4])
                        )
                    }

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
                                Gradient(colors: [IcePalette.sky.opacity(0.24), IcePalette.aqua.opacity(0.16)]),
                                startPoint: CGPoint(x: center.x, y: center.y - maxRadius),
                                endPoint: CGPoint(x: center.x, y: center.y + maxRadius)
                            )
                        )
                        context.stroke(poly, with: .color(IcePalette.sky), lineWidth: 2)

                        for (idx, pt) in currentPts.enumerated() {
                            let dotColor = IcePalette.thermalColor(for: facets[idx].temperature)
                            let rect = CGRect(x: pt.x - 4, y: pt.y - 4, width: 8, height: 8)
                            context.fill(Path(ellipseIn: rect), with: .color(dotColor))
                            context.stroke(Path(ellipseIn: rect), with: .color(.white), lineWidth: 1.5)
                        }
                    }
                }

                ForEach(Array(facets.enumerated()), id: \.element.id) { idx, facet in
                    let pos = IceRadarGeometry.vertex(
                        index: idx,
                        count: facets.count,
                        radius: labelRadius,
                        center: center
                    )
                    HStack(spacing: 3) {
                        Text(facet.kind.rawValue)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(IcePalette.ink)
                        Text("\(Int(facet.temperature.rounded()))°")
                            .font(.caption2.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.thermalColor(for: facet.temperature))
                    }
                    .position(x: pos.x, y: pos.y)
                }
            }
        }
    }
}
