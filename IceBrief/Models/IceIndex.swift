import Foundation

public enum IceFacetKind: String, CaseIterable, Identifiable, Codable {
    case options = "期权"
    case aiChain = "AI 链"
    case premarket = "盘前"
    case ratings = "评级"
    case crossAsset = "跨资产"
    case macroOdds = "宏观"

    public var id: String { rawValue }

    /// 6 维冰度默认合成权重（总和 1.00）
    public var defaultWeight: Double {
        switch self {
        case .options: return 0.25
        case .aiChain: return 0.20
        case .premarket: return 0.15
        case .ratings: return 0.15
        case .crossAsset: return 0.15
        case .macroOdds: return 0.10
        }
    }

    public var apiKey: String {
        switch self {
        case .options: return "options"
        case .aiChain: return "ai_chain"
        case .premarket: return "premarket"
        case .ratings: return "ratings"
        case .crossAsset: return "cross_asset"
        case .macroOdds: return "macro_odds"
        }
    }

    public static func from(apiKey: String) -> IceFacetKind? {
        allCases.first { $0.apiKey == apiKey }
    }
}

public struct IceFacetReading: Identifiable, Equatable, Codable {
    public let kind: IceFacetKind
    /// 客观活跃度温标（0°C – 35°C）
    public let temperature: Double
    /// 30 日常态基线温标
    public let baseline30d: Double
    public let summary: String

    public var id: String { kind.rawValue }

    public init(kind: IceFacetKind, temperature: Double, baseline30d: Double, summary: String) {
        self.kind = kind
        self.temperature = IceIndexCalculator.clampTemperature(temperature)
        self.baseline30d = IceIndexCalculator.clampTemperature(baseline30d)
        self.summary = summary
    }
}

public enum IceThermalBand: String, Equatable, Codable {
    case frozen = "极寒 · 结冰"
    case melting = "微融 · 清明"
    case warming = "偏热 · 升温"
    case boiling = "躁动 · 沸腾"

    public static func from(temperature: Double) -> IceThermalBand {
        switch temperature {
        case ..<9.0: return .frozen
        case 9.0..<16.0: return .melting
        case 16.0..<25.0: return .warming
        default: return .boiling
        }
    }
}

public struct IceCrackAlert: Identifiable, Equatable, Codable {
    public let id: String
    public let hotFacet: IceFacetKind
    public let coldFacet: IceFacetKind
    public let deltaTemperature: Double
    public let description: String

    public init(hotFacet: IceFacetKind, coldFacet: IceFacetKind, deltaTemperature: Double, description: String) {
        self.id = "\(hotFacet.rawValue)-\(coldFacet.rawValue)"
        self.hotFacet = hotFacet
        self.coldFacet = coldFacet
        self.deltaTemperature = deltaTemperature
        self.description = description
    }
}

public struct IceIndexSnapshot: Equatable, Codable {
    public let compositeTemperature: Double
    public let band: IceThermalBand
    public let percentile90d: Int
    public let facets: [IceFacetReading]
    public let cracks: [IceCrackAlert]

    public init(
        compositeTemperature: Double,
        band: IceThermalBand,
        percentile90d: Int,
        facets: [IceFacetReading],
        cracks: [IceCrackAlert]
    ) {
        self.compositeTemperature = compositeTemperature
        self.band = band
        self.percentile90d = percentile90d
        self.facets = facets
        self.cracks = cracks
    }
}

public enum IceIndexCalculator {
    public static let minTemperature: Double = 0.0
    public static let maxTemperature: Double = 35.0
    public static let crackThreshold: Double = 8.0

    public static func clampTemperature(_ value: Double) -> Double {
        min(max(value, minTemperature), maxTemperature)
    }

    /// 按 6 维权重合成总冰温，并自动识别显著温差「冰裂背离」
    public static func evaluate(facets: [IceFacetReading], percentile90d: Int = 50) -> IceIndexSnapshot {
        let weightedSum = facets.reduce(0.0) { $0 + $1.temperature * $1.kind.defaultWeight }
        let totalWeight = facets.reduce(0.0) { $0 + $1.kind.defaultWeight }
        let composite = totalWeight > 0 ? clampTemperature((weightedSum / totalWeight).roundedToOneDecimal()) : 12.0

        var cracks: [IceCrackAlert] = []
        if let hottest = facets.max(by: { $0.temperature < $1.temperature }),
           let coldest = facets.min(by: { $0.temperature < $1.temperature }) {
            let spread = (hottest.temperature - coldest.temperature).roundedToOneDecimal()
            if spread >= crackThreshold && hottest.kind != coldest.kind {
                cracks.append(
                    IceCrackAlert(
                        hotFacet: hottest.kind,
                        coldFacet: coldest.kind,
                        deltaTemperature: spread,
                        description: "\(hottest.kind.rawValue)升温而\(coldest.kind.rawValue)偏冷，跨维度结构分化显著"
                    )
                )
            }
        }

        return IceIndexSnapshot(
            compositeTemperature: composite,
            band: IceThermalBand.from(temperature: composite),
            percentile90d: min(max(percentile90d, 0), 100),
            facets: facets,
            cracks: cracks
        )
    }

    public static var baselineNeutral: IceIndexSnapshot {
        evaluate(
            facets: IceFacetKind.allCases.map { kind in
                IceFacetReading(kind: kind, temperature: 12.0, baseline30d: 12.0, summary: "等待盘前数据同步")
            },
            percentile90d: 50
        )
    }

    public static func from(dto: IceIndexDTO) -> IceIndexSnapshot {
        let mappedFacets: [IceFacetReading] = dto.facets.compactMap { item in
            guard let kind = IceFacetKind.from(apiKey: item.key) else { return nil }
            return IceFacetReading(
                kind: kind,
                temperature: item.temperature,
                baseline30d: item.baseline30d,
                summary: item.summary
            )
        }
        let facets = mappedFacets.isEmpty ? baselineNeutral.facets : mappedFacets
        let mappedCracks: [IceCrackAlert] = dto.cracks.compactMap { crack in
            guard let hot = IceFacetKind.from(apiKey: crack.hotFacet),
                  let cold = IceFacetKind.from(apiKey: crack.coldFacet) else {
                return nil
            }
            return IceCrackAlert(
                hotFacet: hot,
                coldFacet: cold,
                deltaTemperature: crack.deltaTemperature,
                description: crack.description
            )
        }
        return IceIndexSnapshot(
            compositeTemperature: clampTemperature(dto.compositeTemperature),
            band: IceThermalBand.from(temperature: dto.compositeTemperature),
            percentile90d: min(max(dto.percentile90d, 0), 100),
            facets: facets,
            cracks: mappedCracks
        )
    }
}

/// 纯逻辑六面冰块雷达坐标几何计算（方便单测覆盖）
public enum IceRadarGeometry {
    public struct Point2D: Equatable, Sendable {
        public let x: Double
        public let y: Double

        public init(x: Double, y: Double) {
            self.x = x
            self.y = y
        }
    }

    public static func normalizedRadius(for temperature: Double) -> Double {
        let clamped = IceIndexCalculator.clampTemperature(temperature)
        return clamped / IceIndexCalculator.maxTemperature
    }

    /// 按顺时针从正上方（-90°）起生成 N 边形顶点
    public static func vertex(
        index: Int,
        count: Int,
        radius: Double,
        center: Point2D
    ) -> Point2D {
        guard count > 0 else { return center }
        let angle = -Double.pi / 2.0 + (2.0 * Double.pi * Double(index) / Double(count))
        return Point2D(
            x: center.x + radius * cos(angle),
            y: center.y + radius * sin(angle)
        )
    }

    public static func polygonVertices(
        temperatures: [Double],
        maxRadius: Double,
        center: Point2D
    ) -> [Point2D] {
        let count = temperatures.count
        return temperatures.enumerated().map { idx, temp in
            let r = max(0.08, normalizedRadius(for: temp)) * maxRadius
            return vertex(index: idx, count: count, radius: r, center: center)
        }
    }
}

private extension Double {
    func roundedToOneDecimal() -> Double {
        (self * 10.0).rounded() / 10.0
    }
}
