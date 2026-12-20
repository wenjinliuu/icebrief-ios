import SwiftUI

/// Near-neutral readings stay pale. Even the warmest and coldest tiles use dark ink.
enum HeatScale {
    static let neutral = [0xf4f8fc, 0xdce6f2]
    private static let stops = [5.0, 10, 15, 20, 30, 40, 50]
    private static let warm = [
        [0xfff8ce, 0xffe997], [0xfff29e, 0xffd473], [0xffe88c, 0xffb85e],
        [0xffd679, 0xff9e53], [0xffb365, 0xff8051], [0xff9961, 0xff6950], [0xff865e, 0xff584d]
    ]
    private static let cold = [
        [0xdbfff7, 0x94f6f4], [0xaffff0, 0x68eaff], [0x8ff9ee, 0x44d9ff],
        [0x70f1f6, 0x2acaff], [0x54e9ff, 0x15b1ff], [0x37daff, 0x099cff], [0x20ccff, 0x008eff]
    ]

    static func endpoints(_ temperature: Double) -> [Int] {
        guard temperature.isFinite, abs(temperature) > 5 else { return neutral }
        let t = min(abs(temperature), 50)
        let ramp = temperature > 0 ? warm : cold
        guard let i = stops.firstIndex(where: { $0 >= t }), i > 0 else { return neutral }
        let f = (t - stops[i - 1]) / (stops[i] - stops[i - 1])
        return zip(ramp[i - 1], ramp[i]).map { a, b in
            var rgb = 0
            for shift in [16, 8, 0] {
                let x = Double((a >> shift) & 255)
                let y = Double((b >> shift) & 255)
                rgb |= Int((x + f * (y - x)).rounded()) << shift
            }
            return rgb
        }
    }

    static func gradient(_ temperature: Double) -> LinearGradient {
        LinearGradient(colors: endpoints(temperature).map { color($0) },
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static func color(_ rgb: Int) -> Color {
        Color(.sRGB, red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
              blue: Double(rgb & 255) / 255)
    }
}
