import SwiftUI

/// Near-neutral readings stay pale. Even the warmest and coldest tiles use dark ink.
enum HeatScale {
    static let neutral = [0xf4f8fb, 0xe5eef5]
    private static let stops = [5.0, 10, 15, 20, 30, 40, 50]
    private static let warm = [
        [0xfff4eb, 0xffe7db], [0xffecdf, 0xffd5c1], [0xffe0cf, 0xffc3a8],
        [0xffd3bc, 0xffb296], [0xffbfa7, 0xff9a80], [0xffac96, 0xff896f], [0xff9787, 0xfa7666]
    ]
    private static let cold = [
        [0xe8faff, 0xd2efff], [0xd6f5ff, 0xb6e7ff], [0xc2efff, 0x99dcff],
        [0xa6eaff, 0x79cffe], [0x83dfff, 0x56bcfb], [0x67d6ff, 0x39acf8], [0x49caff, 0x249cf4]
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
