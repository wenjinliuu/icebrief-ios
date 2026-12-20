import SwiftUI

extension ExploreSegmentDTO {
    var hasReading: Bool {
        switch heatSource {
        case "non_us_excluded": return false
        case "snapshot_fallback":
            return optionHeatX != nil || optionCpDev != nil || premarketMedPct != nil
        default: return true
        }
    }

    var heatLabel: String {
        hasReading ? IceFormat.temperature(temperature, decimals: 1) : "—"
    }
}

extension ExploreLayerDTO {
    var weighted: Bool { (weight ?? 0) > 0 }
    var plotted: [ExploreSegmentDTO] {
        weighted ? segments.filter { $0.heatSource == "us_price_volume_v1" } : segments
    }
    var hasReading: Bool { weighted || segments.contains { $0.hasReading } }
    var heatLabel: String { hasReading ? IceFormat.temperature(temperature, decimals: 1) : "—" }
    var abbreviated: String {
        switch layer {
        case "服务器与数据中心": "服务器"
        case "应用与端侧": "应用端侧"
        default: layer
        }
    }
}

enum ChainLayout {
    struct Tile: Identifiable {
        let layer: ExploreLayerDTO
        let frame: CGRect
        var id: String { layer.id }
    }

    static func tiles(_ layers: [ExploreLayerDTO], size: CGSize) -> [Tile] {
        let ranked = layers.filter(\.weighted).sorted { ($0.weight ?? 0) > ($1.weight ?? 0) }
        let total = ranked.reduce(0.0) { $0 + ($1.weight ?? 0) }
        guard total > 0 else { return [] }
        var result = [Tile]()
        var y: CGFloat = 0
        var start = 0
        while start < ranked.count {
            let count = start == 0 && ranked.count > 3 ? 2 : 3
            let row = ranked[start..<min(start + count, ranked.count)]
            let sum = row.reduce(0.0) { $0 + ($1.weight ?? 0) }
            let height = size.height * CGFloat(sum / total)
            var x: CGFloat = 0
            for layer in row {
                let width = size.width * CGFloat((layer.weight ?? 0) / sum)
                let frame = CGRect(x: x, y: y, width: width, height: height)
                result.append(Tile(layer: layer, frame: frame))
                x += width
            }
            start += row.count
            y += height
        }
        return result
    }
}

struct ChainHeatMap: View {
    let layers: [ExploreLayerDTO]
    @Binding var selection: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ring = false
    @State private var segmentID: String?
    private var current: ExploreLayerDTO? { layers.first { $0.layer == selection } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            IceLiquidSegmentedBar(selection: $ring, options: [
                .init(id: false, title: "chain.map", systemImage: "rectangle.split.2x2"),
                .init(id: true, title: "chain.ring", systemImage: "circle.circle")
            ])
            .accessibilityElement(children: .contain)
            .accessibilityLabel("chain.title")
            Text(ring ? LocalizedStringKey("chain.ringKey") : LocalizedStringKey("chain.mapKey"))
                .font(.caption).foregroundStyle(IcePalette.inkSecondary)
            if ring {
                rings
            } else if layers.contains(where: { $0.weighted }) {
                GeometryReader { geo in
                    ForEach(ChainLayout.tiles(layers, size: geo.size)) { tile in
                        cell(tile)
                            .position(x: tile.frame.midX, y: tile.frame.midY)
                    }
                }
                .frame(height: 300)
            }
            ForEach(layers.filter { !$0.weighted }) { item in
                Button {
                    choose(item)
                } label: {
                    HStack {
                        Text(item.layer).bold()
                        Text("chain.observation").foregroundStyle(IcePalette.inkSecondary)
                        Spacer()
                        Text(item.heatLabel).monospacedDigit()
                        Image(systemName: item.layer == selection ? "chevron.up" : "chevron.down")
                    }
                    .font(.subheadline).padding(.horizontal, 12).frame(minHeight: 46)
                    .background(item.layer == selection ? IcePalette.glacier : IcePalette.subSurface,
                                in: .rect(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            }
            if let current {
                detail(current)
                    .transition(.opacity)
            }
        }
        .foregroundStyle(IcePalette.ink)
        .sensoryFeedback(.selection, trigger: selection)
        .onChange(of: selection) {
            if current?.segments.contains(where: { $0.id == segmentID }) != true { segmentID = nil }
        }
    }

    private func choose(_ item: ExploreLayerDTO) {
        withAnimation(reduceMotion ? nil : IceSpring.crisp) {
            selection = selection == item.layer ? nil : item.layer
            segmentID = nil
        }
    }

    private func cell(_ tile: ChainLayout.Tile) -> some View {
        let item = tile.layer
        let compact = tile.frame.height < 75 || tile.frame.width < 90
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return Button {
            choose(item)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.abbreviated).font(.system(size: compact ? 12 : 14, weight: .semibold))
                Spacer(minLength: 0)
                Text(item.heatLabel).font(.system(size: compact ? 17 : 24, weight: .bold, design: .rounded)).monospacedDigit()
            }
            .lineLimit(1).minimumScaleFactor(0.57)
            .foregroundStyle(IcePalette.ink)
            .padding(.horizontal, tile.frame.width < 65 ? 4 : 10)
            .padding(.vertical, compact ? 6 : 11)
            .frame(width: max(1, tile.frame.width - 4), height: max(1, tile.frame.height - 4), alignment: .leading)
            .background(HeatScale.gradient(item.hasReading ? item.temperature : 0), in: shape)
            .overlay {
                if selection == item.layer {
                    shape.strokeBorder(.white, lineWidth: 4)
                    shape.strokeBorder(IcePalette.deepFrost, lineWidth: 2)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.layer + " " + item.heatLabel)
        .accessibilityAddTraits(selection == item.layer ? .isSelected : [])
    }

    private var rings: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let step = 360.0 / Double(max(1, layers.count))
            ZStack {
                ForEach(Array(layers.enumerated()), id: \.element.id) { i, item in
                    sector(item, angle: Double(i) * step, step: step, side: side)
                }
                VStack(spacing: 2) {
                    Text(current?.abbreviated ?? String(localized: "chain.title"))
                    if let current { Text(current.heatLabel).bold().monospacedDigit() }
                }
                .font(.caption).lineLimit(1).minimumScaleFactor(0.65).frame(width: side * 0.26)
                .allowsHitTesting(false)
            }
            .frame(width: side, height: side)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .frame(height: 344)
    }

    @ViewBuilder
    private func sector(_ item: ExploreLayerDTO, angle: Double, step: Double, side: CGFloat) -> some View {
        let selected = item.layer == selection
        let radians = angle * .pi / 180
        let start = angle - step / 2
        let arc = ChainArc(start: start, span: step, inner: 0.15, outer: 0.24)
        Button { choose(item) } label: {
            arc.fill(HeatScale.gradient(item.hasReading ? item.temperature : 0))
                .overlay { arc.stroke(selected ? IcePalette.ink : Color.white, lineWidth: selected ? 2 : 1) }
                .contentShape(arc)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.layer + " " + item.heatLabel)
        .accessibilityAddTraits(selection == item.layer ? .isSelected : [])
        let segments = item.plotted
        let width = step / Double(max(1, segments.count))
        ForEach(Array(segments.enumerated()), id: \.element.id) { j, segment in
            let slice = ChainArc(start: start + Double(j) * width, span: width, inner: 0.245, outer: selected ? 0.34 : 0.326)
            let active = selected && segment.id == segmentID
            Button {
                selection = item.layer
                segmentID = segment.id
            } label: {
                slice.fill(HeatScale.gradient(segment.hasReading ? segment.temperature : 0))
                    .overlay { slice.stroke(active ? IcePalette.ink : Color.white, lineWidth: active ? 1.8 : 1) }
                    .contentShape(slice)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(segment.segment + " " + segment.heatLabel)
        }
        Button { choose(item) } label: {
            VStack(spacing: 2) {
                Text(item.abbreviated)
                Text(item.heatLabel).bold().monospacedDigit()
            }
            .font(.caption).lineLimit(1).minimumScaleFactor(0.7)
            .frame(width: side * 0.19, height: 44)
            .foregroundStyle(selected ? IcePalette.deepFrost : IcePalette.ink)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(x: side * (0.5 + 0.404 * sin(radians)), y: side * (0.5 - 0.426 * cos(radians)))
    }

    private func detail(_ item: ExploreLayerDTO) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(item.layer).font(.subheadline.bold())
                Spacer()
                if let weight = item.weight, weight > 0 {
                    Text("chain.weight")
                    Text(weight, format: .percent.precision(.fractionLength(0)))
                }
                Text(item.heatLabel).bold()
            }
            .font(.caption).padding(.vertical, 6)
            ForEach(item.plotted.sorted { $0.temperature > $1.temperature }) { segment in
                Button {
                    segmentID = segment.id
                    ring = true
                } label: {
                    HStack(spacing: 8) {
                        Text(segment.segment).lineLimit(2).frame(maxWidth: 124, alignment: .leading)
                        bar(segment)
                        Text(segment.heatLabel).bold().monospacedDigit().frame(width: 58, alignment: .trailing)
                    }
                    .font(.footnote).frame(minHeight: 42).contentShape(Rectangle())
                    .foregroundStyle(segmentID == segment.id ? IcePalette.deepFrost : IcePalette.ink)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func bar(_ segment: ExploreSegmentDTO) -> some View {
        let t = segment.hasReading ? min(50, max(-50, segment.temperature)) : 0
        return GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                Rectangle().fill(IcePalette.hairline).frame(height: 1)
                Rectangle().fill(IcePalette.inkTertiary).frame(width: 1)
                Capsule().fill(HeatScale.gradient(t))
                    .frame(width: w * abs(t) / 100, height: 9)
                    .offset(x: w * t / 200)
            }
        }
        .frame(height: 16)
    }
}

private struct ChainArc: Shape {
    let start: Double
    let span: Double
    let inner: CGFloat
    let outer: CGFloat

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let side = min(rect.width, rect.height)
        let a = Angle.degrees(start - 90)
        let b = Angle.degrees(start + span - 90)
        var path = Path()
        path.addArc(center: center, radius: outer * side, startAngle: a, endAngle: b, clockwise: false)
        path.addArc(center: center, radius: inner * side, startAngle: b, endAngle: a, clockwise: true)
        path.closeSubpath()
        return path
    }
}
