import Foundation

/// IceBrief V3「今日冰度 · Market Risk Regime Index」（-50° ～ +50°，无 °C 后缀）
/// 6 大正交市场风险因子（总权重 1.00），采用「物理绝对锚点 + 3 年/1 年混合历史分位」映射
public enum IceFacetKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case momentum = "趋势动量"
    case breadth = "市场广度"
    case volatility = "波动结构"
    case credit = "信用偏好"
    case cyclical = "周期轮动"
    case speculation = "投机拥挤"

    public var id: String { rawValue }

    /// V3 6 维正交默认合成权重（总和 1.00）
    public var defaultWeight: Double {
        switch self {
        case .momentum: return 0.15
        case .breadth: return 0.20
        case .volatility: return 0.20
        case .credit: return 0.15
        case .cyclical: return 0.15
        case .speculation: return 0.15
        }
    }

    public var apiKey: String {
        switch self {
        case .momentum: return "momentum"
        case .breadth: return "breadth"
        case .volatility: return "volatility"
        case .credit: return "credit"
        case .cyclical: return "cyclical"
        case .speculation: return "speculation"
        }
    }

    /// 面向投资者的通俗指标名
    public var plainTitle: String {
        switch self {
        case .momentum: return "标普 500 趋势结构"
        case .breadth: return "行业参与与等权集中度"
        case .volatility: return "期权恐慌与期限结构"
        case .credit: return "高收益债全收益利差"
        case .cyclical: return "消费周期与小盘轮动"
        case .speculation: return "高 Beta 追逐与尾部偏度"
        }
    }

    /// 通俗解释（用于 ⓘ 指标说明弹窗与维度展开卡片）
    public var plainExplanation: String {
        switch self {
        case .momentum:
            return "衡量标普 500（SPY）相对 125 日与 50 日均线的偏离度，结合物理零点与 3 年/1 年分位混合计算，减少低波慢牛的误冷。"
        case .breadth:
            return "综合标普 11 大行业站上 50 日线比例、等权 RSP 趋势及 RSP/SPY 相对强弱，精准区分健康普涨与少数权重抱团。"
        case .volatility:
            return "结合 CBOE VIX 对数中枢（17.5）与 VIX/VIX3M 期限比（1.00 倒挂锚点），衡量期权盘口避险与对冲压力。"
        case .credit:
            return "跟踪高收益债与久期匹配的 3–7 年美债全收益比值（HYG/IEI，采用复权价 adjclose）20 日强弱与 125 日均线偏离。"
        case .cyclical:
            return "综合可选/必需消费（XLY/XLP）与小盘/大盘（IWM/SPY）相对强弱，衡量真金白银的周期风险偏好，免疫高通胀下股债双杀干扰。"
        case .speculation:
            return "跟踪高 Beta/低波（SPHB/SPLV）与 CBOE SKEW 偏度指数，专门补齐市场顶部追高拥挤与尾部自满的探测能力。"
        }
    }

    public static func from(apiKey: String) -> IceFacetKind? {
        allCases.first { $0.apiKey == apiKey }
    }
}

public struct IceFacetReading: Identifiable, Equatable, Codable, Sendable {
    public let kind: IceFacetKind
    /// 对称风险冰度（-50° ～ +50°，0° 为长期结构中枢）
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
    case warming = "偏暖 · 走强"
    case boiling = "高热 · 沸腾"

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
        case .warming: return "偏暖"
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

    /// 紧跟品牌状态词的客观市场含义
    public var plainSummary: String {
        switch self {
        case .deepFreeze: return "深度避险，风险偏好冰点出清"
        case .hardFrost: return "显著承压，防御与对冲占优"
        case .lightChill: return "风险偏好偏弱，资金谨慎观望"
        case .icePoint: return "接近长期中枢，多空结构均衡"
        case .earlyThaw: return "风险偏好温和扩张"
        case .warming: return "风险偏好强劲，多头趋势主导"
        case .boiling: return "风险偏好极亢，留意拥挤与均值回归"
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
            plainTitle: "美股跨资产风险温度",
            summary: "综合趋势、广度/集中度、波动对冲、高收益信用、周期轮动与高 Beta 投机拥挤 6 维正交因子，结合客观物理锚点与 3 年/1 年分位混合计算。负温表示避险承压，正温表示风险偏好扩张。",
            scaleHint: "极寒 <-30° · 冰点 ±5° · 偏暖 +15°~+30° · 高热 >+30°"
        ),
        IceGlossaryEntry(
            key: "macro_ice_bed",
            term: "宏观冰床（独立地基）",
            plainTitle: "底层美元流动性与金融条件",
            summary: "独立于日频 6 维温度之外，基于芝加哥联储 NFCI、美联储净流动性 4 周变化及 10 年期实际利率水位评估底层水文，专辨情绪/估值冲击与系统性流动性危机。",
            scaleHint: "宽松托底 ≥+12° · 中性稳态 -8°~+12° · 温和收紧 -22°~-8° · 显著紧缩 <-22°"
        ),
        IceGlossaryEntry(
            key: "ice_depth",
            term: "冰层厚度（0 – 100）",
            plainTitle: "市场结构稳固度",
            summary: "衡量当前市场抗冲击承载力：高波动与 VIX 现货倒挂会震薄冰层，跨维撕裂、极度过热自满（高 SKEW/窄幅拉升）会产生“热融变薄”，底层宏观收紧也会削弱支撑。",
            scaleHint: "≥70 厚冰稳态 · 45–69 中层承重 · <45 薄冰易碎"
        ),
        IceGlossaryEntry(
            key: "crack_index",
            term: "冰裂背离（温差 °）",
            plainTitle: "跨市场结构撕裂提醒",
            summary: "优先识别 5 类高价值跨市场结构背离：抱团空心裂、股暖债冷裂、价涨波升裂、海面与宏观冰床裂以及 AI 主线同标尺温差裂。",
            scaleHint: "≥28° 强裂背离 · ≥18° 显著背离 · <10° 冰面完整"
        ),
        IceGlossaryEntry(
            key: "melt_rate",
            term: "温变速率（Δ°）",
            plainTitle: "日度 / 5日温度斜率",
            summary: "衡量今日风险温度较前一日及 5 个交易日前的累计变化斜率，用于区分温和切换与骤冷急冻、快速升温脉冲。",
            scaleHint: "正值升温扩张，负值降温避险（单日 ≥±8° 为快速切换）"
        ),
        IceGlossaryEntry(
            key: "ai_chain_overlay",
            term: "AI 主线对照（8层全链）",
            plainTitle: "AI 产业链 vs 美股大盘",
            summary: "直接基于美股 AI 8 层 27 个环节全量核心标的（复权日线 + 现货成交额），按「相对 SPY 超额动量 + 均线趋势 + 成交额量能」自下而上三级加权，彻底剔除期权噪声，并同步展示全链扩散广度。",
            scaleHint: "温差 ≥ +18° AI 主线显著领强 · ≤ -18° AI 主线显著承压"
        ),
        IceGlossaryEntry(
            key: "core_concentration",
            term: "AI 焦点占比（%）",
            plainTitle: "期权异动池校准活跃占比",
            summary: "基于期权异动强弱加权并经经验贝叶斯平滑校准，度量全市场期权活跃度向 AI 产业链集中的程度，避免小样本单日跳变。",
            scaleHint: "≥65% AI 单核聚焦 · 40–64% 核心联动 · <40% 宽面扩散"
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

    /// 按 V3 6 维权重合成总冰度，并识别显著跨维温差「冰裂背离」
    public static func evaluate(facets: [IceFacetReading], percentile90d: Int = 50) -> IceIndexSnapshot {
        let weightedSum = facets.reduce(0.0) { $0 + $1.temperature * $1.kind.defaultWeight }
        let totalWeight = facets.reduce(0.0) { $0 + $1.kind.defaultWeight }
        let composite = totalWeight > 0 ? clampTemperature((weightedSum / totalWeight).roundedToOneDecimal()) : neutralTemperature

        var cracks: [IceCrackAlert] = []
        if let hottest = facets.max(by: { $0.temperature < $1.temperature }),
           let coldest = facets.min(by: { $0.temperature < $1.temperature }) {
            let spread = (hottest.temperature - coldest.temperature).roundedToOneDecimal()
            let unanimous = coldest.temperature >= 10.0 || hottest.temperature <= -10.0
            if spread >= crackThreshold && !unanimous && hottest.kind != coldest.kind {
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
        var byKind: [IceFacetKind: IceFacetReading] = [:]
        for item in dto.facets {
            guard let kind = IceFacetKind.from(apiKey: item.key) else { continue }
            byKind[kind] = IceFacetReading(
                kind: kind,
                temperature: item.temperature,
                baseline30d: item.baseline30d,
                summary: item.summary
            )
        }

        // 兼容旧版 V1/V2 离线缓存：缺失的 V3 维度自动补齐中性点，确保六面雷达始终完整
        let isLegacyScale = dto.scaleVersion == nil && byKind.isEmpty
        let facets: [IceFacetReading] = byKind.isEmpty
            ? baselineNeutral.facets
            : IceFacetKind.allCases.map { kind in
                byKind[kind] ?? IceFacetReading(
                    kind: kind,
                    temperature: neutralTemperature,
                    baseline30d: neutralTemperature,
                    summary: "等待 V3 数据同步"
                )
            }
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
