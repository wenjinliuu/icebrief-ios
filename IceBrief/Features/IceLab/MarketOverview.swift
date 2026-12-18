import Charts
import SwiftUI

struct MarketIceHero: View {
    let snapshot: IceIndexSnapshot
    let animated: Bool
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 7) {
                Text("market.temperature").font(.subheadline.weight(.semibold))
                Text(IceFormat.temperature(snapshot.compositeTemperature, decimals: 1))
                    .font(.system(size: 50, weight: .bold, design: .rounded))
                    .tracking(-1.6).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.63)
                Text(snapshot.band.rawValue)
                    .font(.subheadline.bold())
                    .foregroundStyle(IcePalette.thermalColor(for: snapshot.compositeTemperature))
                HStack(spacing: 3) {
                    ForEach([-39, -23, -9, 0, 9, 23, 39], id: \.self) { t in
                        let active = IceThermalBand.from(temperature: Double(t)) == snapshot.band
                        Capsule().fill(HeatScale.gradient(Double(t)))
                            .frame(height: 6)
                            .overlay {
                                if active { Capsule().stroke(IcePalette.ink, lineWidth: 1).padding(-2) }
                            }
                    }
                }
                .frame(maxWidth: 126).padding(.vertical, 5).accessibilityHidden(true)
                Text("90d · P\(snapshot.percentile90d)").font(.caption.monospacedDigit())
                    .foregroundStyle(IcePalette.inkSecondary)
            }
            .foregroundStyle(IcePalette.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            GeometryReader { geo in
                LivingIceCoreView(band: snapshot.band, size: min(geo.size.width, geo.size.height), animated: animated)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: type.isAccessibilitySize ? 120 : 204)
            .frame(height: 188)
        }
        .frame(minHeight: 188)
    }
}

struct MarketTrend: View {
    let history: [IceHistoryPointDTO]
    let metrics: CryoMetricsDTO?
    let bed: MacroIceBedDTO?
    @State private var selection: Int?
    @State private var detail: Int?
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let last = history.indices.last {
                let index = selection.flatMap { history.indices.contains($0) ? $0 : nil } ?? last
                let point = history[index]
                HStack {
                    Text("market.trend").font(.subheadline.bold())
                    Spacer()
                    Text(point.day + "  " + IceFormat.temperature(point.composite, decimals: 1))
                        .font(.caption.weight(.semibold).monospacedDigit())
                }
                chart(at: index)
                if let anchor = point.anchorLabel, !anchor.isEmpty {
                    Text(anchor).font(.caption).foregroundStyle(IcePalette.amber)
                }
            }
            IceHairline()
            if metrics != nil || bed != nil {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5),
                                         count: type.isAccessibilitySize ? 2 : 4), spacing: 8) {
                    stat(0, "market.change", metrics.map { IceFormat.deltaTemperature($0.meltRate1d) },
                         metrics?.meltTrendLabel, tint: changeColor)
                    stat(1, "market.depth", metrics.map { String($0.iceDepth) }, metrics?.iceDepthLabel)
                    stat(2, "market.cracks", metrics.map { String(format: "%.1f°", $0.crackIndex) }, metrics?.crackLevel)
                    stat(3, "market.bed", bed.map { IceFormat.temperature($0.temperature, decimals: 1) }, bed?.statusLabel)
                }
                if let detail {
                    Text(explanation(detail)).font(.footnote).foregroundStyle(IcePalette.inkSecondary)
                }
            } else {
                Text("ice.metrics.unavailable").font(.footnote).foregroundStyle(IcePalette.inkSecondary)
            }
        }
        .foregroundStyle(IcePalette.ink)
    }

    private var changeColor: Color {
        guard let rate = metrics?.meltRate1d, rate != 0 else { return IcePalette.ink }
        return rate > 0 ? IcePalette.amber : IcePalette.deepFrost
    }

    private func explanation(_ index: Int) -> String {
        switch index {
        case 0: return String(localized: "ice.metrics.fiveDays") + "  " + (metrics.map { IceFormat.deltaTemperature($0.meltRate5d) } ?? "—")
        case 1: return String(localized: "market.depth.info")
        case 2: return String(localized: "ice.metrics.marketSpread")
        default: return bed?.summary ?? "—"
        }
    }

    private func stat(_ index: Int, _ label: LocalizedStringKey, _ value: String?, _ status: String?,
                      tint: Color = IcePalette.ink) -> some View {
        Button {
            detail = detail == index ? nil : index
        } label: {
            VStack(spacing: 4) {
                Text(label).font(.caption).foregroundStyle(IcePalette.inkSecondary)
                Text(value ?? "—").font(.headline.monospacedDigit()).foregroundStyle(tint)
                Text(status ?? "—").font(.caption2).foregroundStyle(IcePalette.inkSecondary)
            }
            .lineLimit(type.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity).padding(.vertical, 5)
            .background(detail == index ? IcePalette.subSurface : Color.clear, in: .rect(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(value == nil)
    }

    private func chart(at index: Int) -> some View {
        let values = history.map(\.composite)
        let lower = max(-50.0, min(-10, (values.min() ?? 0) - 4))
        let upper = min(50.0, max(2, (values.max() ?? 0) + 4))
        return Chart {
            RuleMark(y: .value("Zero", 0))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4])).foregroundStyle(IcePalette.heroBorder)
            ForEach(Array(history.enumerated()), id: \.element.id) { i, point in
                AreaMark(x: .value("Day", i), yStart: .value("Floor", lower), yEnd: .value("Index", point.composite))
                    .foregroundStyle(LinearGradient(colors: [IcePalette.sky.opacity(0.23), IcePalette.sky.opacity(0.01)],
                                                     startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Day", i), y: .value("Index", point.composite))
                    .foregroundStyle(IcePalette.sky).lineStyle(StrokeStyle(lineWidth: 2.4, lineJoin: .round))
            }
            if selection != nil {
                RuleMark(x: .value("Day", index)).foregroundStyle(IcePalette.inkTertiary)
            }
            PointMark(x: .value("Day", index), y: .value("Index", history[index].composite))
                .foregroundStyle(IcePalette.sky).symbolSize(54)
        }
        .chartYScale(domain: lower...upper)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { mark in
                AxisValueLabel {
                    if let i = mark.as(Int.self), history.indices.contains(i) {
                        Text(String(history[i].day.suffix(5))).font(.caption2)
                    }
                }
            }
        }
        .chartXSelection(value: $selection)
        .frame(height: 118)
    }
}
