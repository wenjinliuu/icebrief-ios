import SwiftUI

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
        case .depth: "\(value)分"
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
        VStack(spacing: 8) {
            IceIndicatorView(indicator: example.indicator(value), animated: true)
                .frame(width: 216)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
        .padding(10)
        .background(IcePalette.subSurface.opacity(0.65), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.vertical, 4)
    }
}
