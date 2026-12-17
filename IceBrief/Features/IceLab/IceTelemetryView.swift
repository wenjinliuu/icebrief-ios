import SwiftUI

/// Each model and the numbers beside it share a single server snapshot.
struct IceTelemetryView: View {
    let metrics: CryoMetricsDTO
    let dispersion: Double?
    let animated: Bool
    let showGlossary: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            IceHairline()
            row(
                "ice.metrics.rate",
                value: IceFormat.deltaTemperature(metrics.meltRate1d),
                badge: metrics.meltTrendLabel,
                detail: String(localized: "ice.metrics.fiveDays") + " " + IceFormat.deltaTemperature(metrics.meltRate5d),
                indicator: .rate(metrics.meltRate1d)
            )
            IceHairline()
            row(
                "ice.metrics.depth",
                value: "\(metrics.iceDepth)",
                badge: metrics.iceDepthLabel,
                detail: dispersion.map { String(localized: "ice.metrics.dispersion") + String(format: " %.1f°", $0) }
                    ?? String(localized: "ice.metrics.stability"),
                indicator: .depth(metrics.iceDepth)
            )
            IceHairline()
            row(
                "ice.metrics.crack",
                value: String(format: "%.1f°", metrics.crackIndex),
                badge: metrics.crackLevel,
                detail: String(localized: "ice.metrics.marketSpread"),
                indicator: .crack(metrics.crackIndex)
            )
            IceHairline()
            Button(action: showGlossary) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        heading("ice.metrics.focus")
                        Spacer()
                        Text("\(metrics.coreConcentrationPct)%")
                            .font(.headline.monospacedDigit())
                    }
                    IceProgressBar(
                        progress: Double(metrics.coreConcentrationPct) / 100,
                        color: IcePalette.indigo, height: 4.5
                    )
                    Text(metrics.coreConcentrationLabel + " · " + String(localized: "ice.metrics.focus.detail"))
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkSecondary)
                }
                .padding(.top, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(IcePalette.ink)
    }

    private func heading(_ title: LocalizedStringKey) -> some View {
        HStack(spacing: 5) {
            Text(title).font(.subheadline.weight(.semibold))
            Image(systemName: "info.circle")
                .font(.caption)
                .foregroundStyle(IcePalette.inkSecondary)
                .accessibilityHidden(true)
        }
    }

    private func row(
        _ title: LocalizedStringKey,
        value: String,
        badge: String,
        detail: String,
        indicator: IceIndicator
    ) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 8))

        return Button(action: showGlossary) {
            layout {
                VStack(alignment: .leading, spacing: 5) {
                    heading(title)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            reading(value)
                            status(badge)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        VStack(alignment: .leading, spacing: 3) {
                            reading(value)
                            status(badge)
                        }
                    }
                    Text(detail)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(IcePalette.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                IceIndicatorView(indicator: indicator, animated: animated)
                    .frame(maxWidth: 172)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func reading(_ value: String) -> some View {
        Text(value)
            .font(.title.weight(.bold).monospacedDigit())
            .foregroundStyle(IcePalette.ink)
    }

    private func status(_ badge: String) -> some View {
        Text(badge)
            .font(.caption.weight(.semibold))
            .foregroundStyle(IcePalette.deepFrost)
    }
}

enum IceIndicatorExample: String {
    case rate = "melt_rate"
    case depth = "ice_depth"
    case crack = "crack_index"

    var values: [Int] {
        switch self {
        case .rate: [-10, -4, 0, 4, 10]
        case .depth: [32, 60, 85]
        case .crack: [6, 21, 44]
        }
    }

    func indicator(_ value: Int) -> IceIndicator {
        switch self {
        case .rate: .rate(Double(value))
        case .depth: .depth(value)
        case .crack: .crack(Double(value))
        }
    }

    func label(_ value: Int) -> String {
        switch self {
        case .rate: IceFormat.temperature(Double(value))
        case .depth: String(value)
        case .crack: "\(value)°"
        }
    }
}

/// The glossary can illustrate changes without mutating live readings.
struct IceIndicatorPicker: View {
    let example: IceIndicatorExample
    @State private var selection: Int?

    var body: some View {
        let value = selection ?? example.values.last ?? 0
        VStack(spacing: 6) {
            IceIndicatorView(indicator: example.indicator(value))
                .frame(width: 196)
            Text("ice.metrics.example")
                .font(.caption)
                .foregroundStyle(IcePalette.inkSecondary)
            Picker("ice.metrics.example", selection: Binding(
                get: { value }, set: { selection = $0 }
            )) {
                ForEach(example.values, id: \.self) { n in
                    Text(example.label(n)).tag(n)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("ice-example-" + example.rawValue)
        }
        .padding(.vertical, 4)
    }
}
