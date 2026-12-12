import Foundation

public enum ExploreTierFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case core = "core"
    case edge = "edge"
    case cross = "cross"

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .all: return "全部"
        case .core: return "核心 Core"
        case .edge: return "关联 Edge"
        case .cross: return "跨界 Cross"
        }
    }

    public var shortBadge: String {
        switch self {
        case .all: return "全部"
        case .core: return "核心"
        case .edge: return "关联"
        case .cross: return "跨界"
        }
    }
}

public enum ExploreFilterEngine {
    public static func filterMembers(
        _ members: [SegmentTickerDTO],
        tier: ExploreTierFilter
    ) -> [SegmentTickerDTO] {
        guard tier != .all else { return members }
        return members.filter { $0.tier.lowercased() == tier.rawValue }
    }

    public static func visibleSegments(
        in layers: [ExploreLayerDTO],
        selectedLayer: String?
    ) -> [ExploreSegmentDTO] {
        if let selectedLayer, !selectedLayer.isEmpty {
            return layers
                .first(where: { $0.layer == selectedLayer })?
                .segments ?? []
        }
        return layers.flatMap(\.segments)
    }

    public static func findSegment(
        named name: String,
        in layers: [ExploreLayerDTO]
    ) -> ExploreSegmentDTO? {
        for layer in layers {
            if let hit = layer.segments.first(where: { $0.segment == name }) {
                return hit
            }
        }
        return nil
    }
}
