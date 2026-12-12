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
                    radarHeroCard
                    cracksCard
                    profile30dCard
                    if !matrixTiles.isEmpty {
                        matrixCard
                    }
                    Text(store.iceLab?.disclaimer ?? AppConfig.complianceDisclaimer)
                        .font(.caption2)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(IceFrostBackground())
            .navigationTitle("冰度全景 · Ice Lab")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    IcePillBadge("客观温标", color: IcePalette.sky)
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

    // MARK: - 1. Six-Facet Hexagon Radar Hero Card

    private var radarHeroCard: some View {
        let facets = snapshot.facets
        let hottest = facets.max(by: { $0.temperature < $1.temperature })
        let coldest = facets.min(by: { $0.temperature < $1.temperature })

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(IceFormat.temperature(snapshot.compositeTemperature))
                            .font(.system(size: 34, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.ink)
                        IcePillBadge(
                            "\(snapshot.band.rawValue) · 近90日 P\(snapshot.percentile90d)",
                            color: IcePalette.thermalColor(for: snapshot.compositeTemperature)
                        )
                    }
                    Text("虚线为 30 日冰温常态基线 · 0°–35° 客观活跃温标")
                        .font(.caption2)
                        .foregroundStyle(IcePalette.inkSecondary)
                }
                Spacer()
                Image(systemName: "cube.transparent.fill")
                    .font(.title2)
                    .foregroundStyle(IcePalette.sky)
            }

            IceRadarHexagonChart(facets: facets)
                .frame(height: 220)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("ice_radar_canvas")

            // 切面速评（最热 / 最冷 / 方差）
            VStack(spacing: 8) {
                if let hottest {
                    calloutRow(
                        title: "最热切面 · \(hottest.kind.rawValue)",
                        value: IceFormat.temperature(hottest.temperature, decimals: 1),
                        detail: hottest.summary,
                        color: IcePalette.amber
                    )
                }
                if let coldest {
                    calloutRow(
                        title: "最冷切面 · \(coldest.kind.rawValue)",
                        value: IceFormat.temperature(coldest.temperature, decimals: 1),
                        detail: coldest.summary,
                        color: IcePalette.sky
                    )
                }
                if let dispLabel = dto?.dispersionLabel {
                    let stdTxt = dto?.dispersionStd.map { String(format: "σ %.1f°", $0) } ?? ""
                    calloutRow(
                        title: "切面离散度 · \(dispLabel)",
                        value: stdTxt,
                        detail: dispLabel == "偏分化" ? "跨维度温差明显，市场呈现结构轮动特征" : "六个维度活跃度分布相对收敛",
                        color: IcePalette.aqua
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    private func calloutRow(title: String, value: String, detail: String, color: Color) -> some View {
        HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 3)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(color)
                    Spacer()
                    if !value.isEmpty {
                        Text(value)
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.ink)
                    }
                }
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineLimit(2)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - 2. Ice Cracks Card

    private var cracksCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("冰裂背离监测 · Ice Cracks", systemImage: "bolt.horizontal.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.amber)
                Spacer()
                IcePillBadge(
                    cracks.isEmpty ? "暂无显著背离" : "\(cracks.count) 组客观背离",
                    color: cracks.isEmpty ? IcePalette.aqua : IcePalette.amber
                )
            }

            if cracks.isEmpty {
                Text("当前六大维度及 AI 核心链路温差均未达到 8°C 冰裂阈值，跨维度结构保持平衡。")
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
                                IcePillBadge(String(format: "温差 %.1f°", crack.deltaTemperature), color: IcePalette.coral)
                            }
                            Text(crack.description)
                                .font(.caption2)
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(IcePalette.amber.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - 3. 30-Day Ice Profile Chart

    private var profile30dCard: some View {
        let indexed = Array(history30d.enumerated())

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("冰层剖面 · 30 日冰温走势")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                Text("标注宏观与财报节点")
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
                            colors: [IcePalette.sky.opacity(0.32), IcePalette.aqua.opacity(0.04)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("序号", idx),
                        y: .value("冰温", point.composite)
                    )
                    .foregroundStyle(IcePalette.sky)
                    .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))

                    if point.anchorLabel != nil || idx == indexed.count - 1 {
                        PointMark(
                            x: .value("序号", idx),
                            y: .value("冰温", point.composite)
                        )
                        .foregroundStyle(idx == indexed.count - 1 ? IcePalette.sky : IcePalette.amber)
                        .symbolSize(46)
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
            .frame(height: 130)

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
                    Text("最新 \(Int(last.composite.rounded()))°")
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.sky)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    // MARK: - 4. 8-Tile Interactive Ice Matrix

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
                    Button {
                        store.handleMatrixDrill(tile: tile)
                    } label: {
                        VStack(spacing: 4) {
                            Text(tile.label)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(IcePalette.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text("\(Int(tile.temperature.rounded()))°")
                                .font(.system(size: 15, weight: .heavy, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.thermalColor(for: tile.temperature))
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
                                .strokeBorder(IcePalette.thermalColor(for: tile.temperature).opacity(0.25), lineWidth: 1)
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

                    // 3 层参考正六边形网格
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
                        context.stroke(gridPath, with: .color(IcePalette.hairline), lineWidth: 1)
                    }

                    // 轴线
                    for i in 0..<count {
                        let outer = IceRadarGeometry.vertex(index: i, count: count, radius: maxRadius, center: center)
                        var spoke = Path()
                        spoke.move(to: CGPoint(x: center.x, y: center.y))
                        spoke.addLine(to: CGPoint(x: outer.x, y: outer.y))
                        context.stroke(spoke, with: .color(IcePalette.hairline.opacity(0.85)), lineWidth: 0.8)
                    }

                    // 30 日常态基线（虚线六边形）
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
                            with: .color(IcePalette.inkSecondary.opacity(0.55)),
                            style: StrokeStyle(lineWidth: 1.4, dash: [4, 4])
                        )
                    }

                    // 今日 6 维实测多边形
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
                                Gradient(colors: [IcePalette.sky.opacity(0.32), IcePalette.aqua.opacity(0.24)]),
                                startPoint: CGPoint(x: center.x, y: center.y - maxRadius),
                                endPoint: CGPoint(x: center.x, y: center.y + maxRadius)
                            )
                        )
                        context.stroke(poly, with: .color(IcePalette.sky), lineWidth: 2.2)

                        for (idx, pt) in currentPts.enumerated() {
                            let dotColor = IcePalette.thermalColor(for: facets[idx].temperature)
                            let rect = CGRect(x: pt.x - 4, y: pt.y - 4, width: 8, height: 8)
                            context.fill(Path(ellipseIn: rect), with: .color(dotColor))
                            context.stroke(Path(ellipseIn: rect), with: .color(.white), lineWidth: 1.5)
                        }
                    }
                }

                // 顶点标签与度数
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
