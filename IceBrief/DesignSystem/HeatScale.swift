import SwiftUI

/// Sampled along the sRGB gamut boundary at OKLCH hues 38.7° and 247.2°.
/// Store the endpoints in sRGB so the map, segments and ring share a scale.
enum HeatScale {
    static let neutral = [0xf6f7fa, 0xe4e7ee]
    private static let stops = [5.0, 10, 15, 20, 30, 40, 50]
    private static let warm = [
        [0xffab90, 0xff7547], [0xff9b7b, 0xff6832], [0xff8d67, 0xff5c1a],
        [0xff7c51, 0xfe5400], [0xff6e3c, 0xf25000], [0xff642c, 0xe94c00], [0xff5811, 0xdf4900]
    ]
    private static let cold = [
        [0x85c5ff, 0x20a1ff], [0x72bcff, 0x009cfd], [0x57b1ff, 0x0097f5],
        [0x3da8ff, 0x0090e9], [0x059eff, 0x0084d7], [0x0096f3, 0x007ecd], [0x0091ec, 0x0079c5]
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
