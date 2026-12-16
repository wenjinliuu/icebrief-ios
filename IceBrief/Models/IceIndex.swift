import Foundation

/// IceBrief V2「今日冰度 · Market Ice Index」（-50° ～ +50°，无 °C 后缀）
/// 6 大公认客观市场情绪维度（总权重 1.00），以近 1 年滚动分位映射：冰度 = 分位(0~100) - 50
public enum IceFacetKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case momentum = "趋势动量"
    case breadth = "市场广度"
    case volatility = "波动结构"
    case credit = "信用偏好"
    case safehaven = "避险轮动"
    case financialConditions = "金融条件"

    public var id: String { rawValue }

    /// 6 维冰度默认合成权重（总和 1.00）
    public var defaultWeight: Double {
        switch self {
        case .momentum: return 0.20
        case .breadth: return 0.20
        case .volatility: return 0.20
        case .credit: return 0.15
        case .safehaven: return 0.15
        case .financialConditions: return 0.10
        }
    }

    public var apiKey: String {
        switch self {
        case .momentum: return "momentum"
        case .breadth: return "breadth"
        case .volatility: return "volatility"
        case .credit: return "credit"
        case .safehaven: return "safehaven"
        case .financialConditions: return "financial_conditions"
        }
    }

    /// 面向普通投资者的通俗指标名
    public var plainTitle: String {
        switch self {
        case .momentum: return "标普 500 趋势强弱"
        case .breadth: return "11 大行业参与广度"
        case .volatility: return "期权恐慌与期限结构"
        case .credit: return "高收益债风险偏好"
        case .safehaven: return "股债避险资金轮动"
        case .financialConditions: return "联储金融条件与实际利率"
        }
    }

    /// 通俗解释（用于 ⓘ 指标说明弹窗与维度展开卡片）
    public var plainExplanation: String {
        switch self {
        case .momentum:
            return "衡量标普 500（SPY）相对 125 日均线的偏离度。高于均线升温，深度跌破均线结冰。"
        case .breadth:
            return "统计标普 11 个一级行业 ETF 站上 50 日均线的比例与等权指数（RSP）强弱，区分健康普涨与少数权重股撑盘。"
        case .volatility:
            return "结合 CBOE VIX 恐慌指数与 VIX/VIX3M 期限比。VIX 飙升或现货倒挂（>1.0）代表期权盘口避险急剧升温，冰度转冷。"
        case .credit:
            return "跟踪高收益企业债（HYG）相对中期美债（IEF）的 20 日强弱与 1 年水位。资金追捧高收益债升温，抛售避险转冷。"
        case .safehaven:
            return "比较美股（SPY）与长期美债（TLT）近 20 日相对回报。资金撤离股市流向长债避险时冰度走低，反之回暖。"
        case .financialConditions:
            return "基于芝加哥联储官方 NFCI 指数与 10 年期实际利率变化，区分纯股市情绪杀跌与底层银行间流动性紧缩。"
        }
    }

    public static func from(apiKey: String) -> IceFacetKind? {
        allCases.first { $0.apiKey == apiKey }
    }
}

public struct IceFacetReading: Identifiable, Equatable, Codable, Sendable {
    public let kind: IceFacetKind
    /// 对称情绪冰度（-50° ～ +50°，0° 为近 1 年中位冰点）
    public let temperature: Double
    /// 近 30 日常态基线冰度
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

/// 7 档对称冰度区间（-50° ～ +50°，以 0° 冰点为精确中轴）
public enum IceThermalBand: String, CaseIterable, Equatable, Codable, Sendable {
    case deepFreeze = "极寒 · 冰封"
    case hardFrost = "严寒 · 结冰"
    case lightChill = "微寒 · 凝霜"
    case icePoint = "冰点 · 均衡"
    case earlyThaw = "初融 · 回暖"
    case warming = "偏热 · 升温"
    case boiling = "躁动 · 沸腾"

    public static func from(temperature: Double) -> IceThermalBand {
        let t = IceIndexCalculator.clampTemperature(temperature)
        switch t {
        case ..<(-30.0): return .deepFreeze
        case (-30.0)..<(-15.0): return .hardFrost
        case (-15.0)..<(-5.0): return .lightChill
        case (-5.0)...5.0: return .icePoint
        case ...15.0: return .earlyThaw
        case ...30.0: return .warming
        default: return .boiling
        }
    }

    public var shortLabel: String {
        switch self {
        case .deepFreeze: return "极寒"
        case .hardFrost: return "严寒"
        case .lightChill: return "微寒"
        case .icePoint: return "冰点"
        case .earlyThaw: return "初融"
        case .warming: return "偏热"
        case .boiling: return "沸腾"
        }
    }

    public var rangeLabel: String {
        switch self {
        case .deepFreeze: return "-50° ~ -30°"
        case .hardFrost: return "-30° ~ -15°"
        case .lightChill: return "-15° ~ -5°"
        case .icePoint: return "-5° ~ +5°"
        case .earlyThaw: return "+5° ~ +15°"
        case .warming: return "+15° ~ +30°"
        case .boiling: return "+30° ~ +50°"
        }
    }

    /// 紧跟品牌状态词的通俗市场含义
    public var plainSummary: String {
        switch self {
        case .deepFreeze: return "极度恐慌，避险高度集中"
        case .hardFrost: return "显著承压，防御资产占优"
        case .lightChill: return "情绪偏冷，资金谨慎观望"
        case .icePoint: return "接近近一年常态，多空平衡"
        case .earlyThaw: return "风险偏好温和抬升"
        case .warming: return "乐观情绪扩散，追涨活跃"
        case .boiling: return "极度贪婪，交易趋于拥挤"
        }
    }

    /// 代表色采样温度
    public var representativeTemperature: Double {
        switch self {
        case .deepFreeze: return -40.0
        case .hardFrost: return -22.0
        case .lightChill: return -10.0
        case .icePoint: return 0.0
        case .earlyThaw: return 10.0
        case .warming: return 22.0
        case .boiling: return 40.0
        }
    }
}

public struct IceCrackAlert: Identifiable, Equatable, Codable, Sendable {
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

public struct IceIndexSnapshot: Equatable, Codable, Sendable {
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

public struct IceGlossaryEntry: Identifiable, Equatable, Sendable {
    public let key: String
    public let term: String
    public let plainTitle: String
    public let summary: String
    public let scaleHint: String

    public var id: String { key }

    public init(key: String, term: String, plainTitle: String, summary: String, scaleHint: String) {
        self.key = key
        self.term = term
        self.plainTitle = plainTitle
        self.summary = summary
        self.scaleHint = scaleHint
    }

    public static let defaultEntries: [IceGlossaryEntry] = [
        IceGlossaryEntry(
            key: "ice_index",
            term: "今日冰度（-50° ～ +50°）",
            plainTitle: "美股综合情绪温度",
            summary: "以近 1 年历史中位为 0° 冰点，公式为「综合历史分位 - 50」。负值表示恐慌避险、越冷承压越深；正值表示风险偏好升温、越热情绪越乐观。",
            scaleHint: "极寒 <-30° · 冰点 ±5° · 沸腾 >+30°"
        ),
        IceGlossaryEntry(
            key: "ice_depth",
            term: "冰层厚度（0 – 100）",
            plainTitle: "市场稳固度",
            summary: "综合 VIX 波动率压力与六大维度方向一致性计算。数值高代表趋势稳健、多市场共振；低于 45 为「薄冰易碎」，提示高波动或内部分歧较大。",
            scaleHint: "≥70 厚冰稳态 · 45–69 中层均衡 · <45 薄冰易碎"
        ),
        IceGlossaryEntry(
            key: "crack_index",
            term: "冰裂背离（温差 °）",
            plainTitle: "跨市场结构分歧",
            summary: "度量不同维度或大盘与 AI 主线之间的情绪温差。例如股市动量深度结冰但联储金融条件平稳，或大盘偏冷但 AI 局部抱团，均会触发冰裂提示。",
            scaleHint: "≥28° 强裂背离 · ≥18° 显著背离 · <10° 冰面完整"
        ),
        IceGlossaryEntry(
            key: "melt_rate",
            term: "融冰速率（Δ°）",
            plainTitle: "情绪变化斜率",
            summary: "今日综合冰度较上一交易日及近 5 日均值的变化幅度，用于识别情绪是缓慢回暖还是骤冷急冻。",
            scaleHint: "正值代表升温融冰，负值代表降温结冰"
        ),
        IceGlossaryEntry(
            key: "ai_chain_overlay",
            term: "AI 主线对照（-50° ～ +50°）",
            plainTitle: "AI 产业链 vs 美股大盘温差",
            summary: "采用同一套 -50°～+50° 标尺单独测算 AI 8 层 26 环节的股价与期权情绪，和大盘冰度并排对照，一眼分辨普涨普跌还是 AI 局部抱团或领跌。",
            scaleHint: "温差 ≥ +15° 主线明显抗跌/领涨 · ≤ -15° 主线领跌"
        ),
    ]
}

public enum IceIndexCalculator {
    public static let minTemperature: Double = -50.0
    public static let maxTemperature: Double = 50.0
    public static let neutralTemperature: Double = 0.0
    public static let crackThreshold: Double = 18.0

    public static func clampTemperature(_ value: Double) -> Double {
        min(max(value, minTemperature), maxTemperature)
    }

    /// 将 -50° ～ +50° 线性归一化到 0.0 ～ 1.0（0° 精确对应 0.50）
    public static func normalizedProgress(for temperature: Double) -> Double {
        let clamped = clampTemperature(temperature)
        return (clamped - minTemperature) / (maxTemperature - minTemperature)
    }

    /// 按 6 维权重合成总冰度，并自动识别显著温差「冰裂背离」
    public static func evaluate(facets: [IceFacetReading], percentile90d: Int = 50) -> IceIndexSnapshot {
        let weightedSum = facets.reduce(0.0) { $0 + $1.temperature * $1.kind.defaultWeight }
        let totalWeight = facets.reduce(0.0) { $0 + $1.kind.defaultWeight }
        let composite = totalWeight > 0 ? clampTemperature((weightedSum / totalWeight).roundedToOneDecimal()) : neutralTemperature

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
                        description: "\(hottest.kind.rawValue)（\(IceFormat.temperature(hottest.temperature, decimals: 1))）显著高于\(coldest.kind.rawValue)（\(IceFormat.temperature(coldest.temperature, decimals: 1))），跨市场结构分歧达 \(String(format: "%.1f°", spread))"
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
                IceFacetReading(kind: kind, temperature: neutralTemperature, baseline30d: neutralTemperature, summary: "等待公开市场数据同步")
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
        // 兼容旧版离线缓存：若未匹配到 V2 6 维 key，回退到中性冰点等待新数据
        let isLegacyScale = dto.scaleVersion == nil && mappedFacets.isEmpty
        let facets = mappedFacets.isEmpty ? baselineNeutral.facets : mappedFacets
        let composite = isLegacyScale ? neutralTemperature : clampTemperature(dto.compositeTemperature)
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
            compositeTemperature: composite,
            band: IceThermalBand.from(temperature: composite),
            percentile90d: min(max(dto.percentile90d, 0), 100),
            facets: facets,
            cracks: isLegacyScale ? [] : mappedCracks
        )
    }
}

/// 纯逻辑六面冰晶雷达坐标几何计算（-50°→0.0，0°冰点→0.5，+50°→1.0）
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
        IceIndexCalculator.normalizedProgress(for: temperature)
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
            let r = max(0.10, normalizedRadius(for: temp)) * maxRadius
            return vertex(index: idx, count: count, radius: r, center: center)
        }
    }
}

private extension Double {
    func roundedToOneDecimal() -> Double {
        (self * 10.0).rounded() / 10.0
    }
}
