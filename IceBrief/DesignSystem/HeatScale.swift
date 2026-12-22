import SwiftUI

/// Velvety same-hue thermal gradient ramp (-50° to +50°).
/// Cold readings flow through luminous glacier blues; warm readings flow through soft apricot-corals.
/// Every stop preserves ≥ 4.5:1 contrast with `IcePalette.ink` so numbers stay razor-sharp.
enum HeatScale {
    static let neutral = [0xf4f7fc, 0xe7eef7]
    private static let stops = [5.0, 10, 15, 20, 30, 40, 50]

    // Monochromatic peach-coral ramp (no sickly neon yellow; matches poster coral family)
    private static let warm = [
        [0xfff3ec, 0xffe3d4],
        [0xffeadf, 0xffd2bc],
        [0xffe0ce, 0xffc2a4],
        [0xffd5be, 0xffb28f],
        [0xffc7a9, 0xff9f78],
        [0xffb995, 0xff8e63],
        [0xffaa82, 0xfc7d50]
    ]

    // Monochromatic crystal ice-blue ramp (matches 3D ice cube & brand sky blue)
    private static let cold = [
        [0xedf7ff, 0xd6eeff],
        [0xe0f2ff, 0xc2e6ff],
        [0xd2ecff, 0xacddff],
        [0xc2e6ff, 0x94d3ff],
        [0xaeddff, 0x78c6ff],
        [0x99d3ff, 0x5cb9ff],
        [0x82c8ff, 0x3fa9fc]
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
        LinearGradient(
            colors: endpoints(temperature).map { color($0) },
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static func color(_ rgb: Int) -> Color {
        Color(
            .sRGB,
            red: Double(rgb >> 16) / 255,
            green: Double((rgb >> 8) & 255) / 255,
            blue: Double(rgb & 255) / 255
        )
    }

    static func mix(_ rgbA: Int, _ rgbB: Int, fraction t: Double) -> Color {
        let clamped = min(max(t, 0), 1)
        let rA = Double((rgbA >> 16) & 255), gA = Double((rgbA >> 8) & 255), bA = Double(rgbA & 255)
        let rB = Double((rgbB >> 16) & 255), gB = Double((rgbB >> 8) & 255), bB = Double(rgbB & 255)
        return Color(
            .sRGB,
            red: (rA + (rB - rA) * clamped) / 255,
            green: (gA + (gB - gA) * clamped) / 255,
            blue: (bA + (bB - bA) * clamped) / 255
        )
    }
}
