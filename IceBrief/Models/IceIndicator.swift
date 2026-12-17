import Foundation

/// Maps a V3 reading to artwork only. Labels and precise values come from the same response.
enum IceIndicator: Equatable {
    case rate(Double)
    case depth(Int)
    case crack(Double)

    enum Rate: String, CaseIterable {
        case freezing = "rate-freezing"
        case cooling = "rate-cooling"
        case stable = "rate-stable"
        case thaw = "rate-thaw"
        case fast = "rate-fast"

        init(change: Double) {
            switch change {
            case ...(-8): self = .freezing
            case ...(-2.5): self = .cooling
            case 8...: self = .fast
            case 2.5...: self = .thaw
            default: self = .stable
            }
        }

        var poster: String { rawValue + "-still.jpg" }
        var loop: URL? { Bundle.main.url(forResource: rawValue, withExtension: "mp4") }
    }

    enum Sequence {
        case strata, rift

        func frameName(at position: Double) -> String {
            switch self {
            case .strata:
                // Blender frames cover the server's 10...98 range in two-point increments.
                let height = Int((min(98, max(10, position)) / 2).rounded()) * 2
                return "ice-strata-\(height).jpg"
            case .rift:
                let index = Int(min(31, max(0, position)).rounded())
                return "ice-rift-\(index).jpg"
            }
        }
    }

    /// Frames 1...14 show propagation, 16...30 widen an existing fracture.
    /// Only the market spread triggers the illustration, never the AI alert count.
    static func crackPosition(_ spread: Double) -> Double {
        spread >= 28 ? 31 : spread >= 18 ? 15 : 0
    }
}
