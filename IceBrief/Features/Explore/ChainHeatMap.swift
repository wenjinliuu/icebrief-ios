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
                .font(.caption)
                .foregroundStyle(IcePalette.inkSecondary)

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
                let isSelected = item.layer == selection
                let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
                Button {
                    choose(item)
                } label: {
                    HStack {
                        Text(item.layer).bold()
                        Text("chain.observation")
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                        Spacer()
                        Text(item.heatLabel)
                            .font(.subheadline.bold())
                            .monospacedDigit()
                        Image(systemName: isSelected ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(isSelected ? IcePalette.sky : IcePalette.inkTertiary)
                    }
                    .font(.subheadline)
                    .padding(.horizontal, 13)
                    .frame(minHeight: 46)
                    .background {
                        if isSelected {
                            shape.fill(IceHue.sky.mistGradient)
                        } else {
                            shape.fill(IcePalette.subSurface)
                        }
                    }
                    .overlay(
                        shape.strokeBorder(
                            isSelected ? IceHue.sky.cardBorder : IcePalette.hairline,
                            lineWidth: 0.75
                        )
                    )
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
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        let isSelected = selection == item.layer
        let hasActiveSelection = selection != nil
        return Button {
            choose(item)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(item.abbreviated)
                        .font(.system(size: compact ? 12 : 13.5, weight: .bold))
                        .foregroundStyle(IcePalette.ink.opacity(0.86))
                    Spacer(minLength: 0)
                    if !compact, let w = item.weight, w > 0 {
                        Text("\(Int((w * 100).rounded()))%")
                            .font(IceTypography.microMono(9, weight: .semibold))
                            .foregroundStyle(IcePalette.ink.opacity(0.55))
                    }
                }
                Spacer(minLength: 0)
                Text(item.heatLabel)
                    .font(IceTypography.metricNum(compact ? 17 : 22))
                    .monospacedDigit()
                    .tracking(-0.5)
                    .foregroundStyle(IcePalette.ink)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.57)
            .padding(.horizontal, tile.frame.width < 65 ? 5 : 11)
            .padding(.vertical, compact ? 7 : 11)
            .frame(width: max(1, tile.frame.width - 5.5), height: max(1, tile.frame.height - 5.5), alignment: .leading)
            .background(HeatScale.gradient(item.hasReading ? item.temperature : 0), in: shape)
            .overlay {
                if isSelected {
                    shape.strokeBorder(.white, lineWidth: 3.5)
                    shape.strokeBorder(IceHue.sky.mark, lineWidth: 2.2)
                } else {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.88), Color.white.opacity(0.35)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
                }
            }
            .shadow(color: isSelected ? IceHue.sky.mark.opacity(0.24) : .clear, radius: 10, x: 0, y: 4)
            .scaleEffect(isSelected ? 1.015 : (hasActiveSelection ? 0.985 : 1.0))
            .opacity(hasActiveSelection && !isSelected ? 0.80 : 1.0)
        }
        .buttonStyle(.plain)
        .zIndex(isSelected ? 2 : 0)
        .accessibilityLabel(item.layer + " " + item.heatLabel)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.inkSecondary)
                    if let current {
                        Text(current.heatLabel)
                            .font(.subheadline.bold())
                            .monospacedDigit()
                            .foregroundStyle(IcePalette.thermalColor(for: current.temperature))
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .frame(width: side * 0.26)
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
        let arc = ChainArc(start: start, span: step, inner: 0.155, outer: 0.245)
        Button { choose(item) } label: {
            arc.fill(HeatScale.gradient(item.hasReading ? item.temperature : 0))
                .overlay { arc.stroke(selected ? IceHue.sky.mark : Color.white, lineWidth: selected ? 2.2 : 1.4) }
                .contentShape(arc)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.layer + " " + item.heatLabel)
        .accessibilityAddTraits(selected ? .isSelected : [])

        let segments = item.plotted
        let width = step / Double(max(1, segments.count))
        ForEach(Array(segments.enumerated()), id: \.element.id) { j, segment in
            let slice = ChainArc(start: start + Double(j) * width, span: width, inner: 0.252, outer: selected ? 0.344 : 0.328)
            let active = selected && segment.id == segmentID
            Button {
                selection = item.layer
                segmentID = segment.id
            } label: {
                slice.fill(HeatScale.gradient(segment.hasReading ? segment.temperature : 0))
                    .overlay { slice.stroke(active ? IceHue.sky.mark : Color.white, lineWidth: active ? 2.0 : 1.2) }
                    .contentShape(slice)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(segment.segment + " " + segment.heatLabel)
        }

        Button { choose(item) } label: {
            VStack(spacing: 2) {
                Text(item.abbreviated)
                Text(item.heatLabel)
                    .bold()
                    .monospacedDigit()
            }
            .font(.caption)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: side * 0.19, height: 44)
            .foregroundStyle(selected ? IcePalette.sky : IcePalette.ink)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(x: side * (0.5 + 0.408 * sin(radians)), y: side * (0.5 - 0.428 * cos(radians)))
    }

    private func detail(_ item: ExploreLayerDTO) -> some View {
        let hue = IcePalette.hue(forTemperature: item.temperature)
        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(item.layer).font(.subheadline.bold())
                Spacer()
                if let weight = item.weight, weight > 0 {
                    Text("chain.weight")
                        .foregroundStyle(IcePalette.inkSecondary)
                    Text(weight, format: .percent.precision(.fractionLength(0)))
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.inkSecondary)
                }
                IcePillBadge(item.heatLabel, color: hue.ink)
            }
            .font(.caption)
            .padding(.bottom, 6)

            ForEach(item.plotted.sorted { $0.temperature > $1.temperature }) { segment in
                Button {
                    segmentID = segment.id
                    ring = true
                } label: {
                    HStack(spacing: 8) {
                        Text(segment.segment)
                            .lineLimit(2)
                            .frame(maxWidth: 124, alignment: .leading)
                        bar(segment)
                        Text(segment.heatLabel)
                            .bold()
                            .monospacedDigit()
                            .frame(width: 56, alignment: .trailing)
                    }
                    .font(.footnote)
                    .frame(minHeight: 40)
                    .contentShape(Rectangle())
                    .foregroundStyle(segmentID == segment.id ? IcePalette.sky : IcePalette.ink)
                }
                .buttonStyle(.plain)
            }
        }
        .iceMistCard(hue: hue, cornerRadius: 14, padding: 12)
    }

    private func bar(_ segment: ExploreSegmentDTO) -> some View {
        let t = segment.hasReading ? min(50, max(-50, segment.temperature)) : 0
        return GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                Capsule().fill(IcePalette.hairline).frame(height: 2)
                Rectangle().fill(IcePalette.inkTertiary.opacity(0.6)).frame(width: 1)
                Capsule().fill(HeatScale.gradient(t))
                    .frame(width: max(4, w * abs(t) / 100), height: 9)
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
