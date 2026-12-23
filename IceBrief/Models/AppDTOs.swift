import Foundation

// MARK: - Shared Formatting Helpers

public enum IceFormat {
    public static func signedPercent(_ value: Double?, digits: Int = 1) -> String {
        guard let value else { return "—" }
        let sign = value >= 0 ? "+" : ""
        return "\(sign)\(String(format: "%.\(digits)f", value))%"
    }

    public static func temperature(_ value: Double, decimals: Int = 0) -> String {
        if decimals == 0 {
            let rounded = Int(value.rounded())
            if rounded == 0 { return "0°" }
            let sign = rounded > 0 ? "+" : ""
            return "\(sign)\(rounded)°"
        }
        if abs(value) < 0.05 {
            return String(format: "%.\(decimals)f°", 0.0)
        }
        let sign = value > 0 ? "+" : ""
        return "\(sign)\(String(format: "%.\(decimals)f°", value))"
    }

    public static func deltaTemperature(_ value: Double, decimals: Int = 1) -> String {
        if abs(value) < 0.05 {
            return String(format: "%.\(decimals)f°", 0.0)
        }
        let sign = value > 0 ? "+" : ""
        return "\(sign)\(String(format: "%.\(decimals)f°", value))"
    }

    public static func currencyAmount(_ value: Double?, currency: String? = "美元") -> String {
        guard let value else { return "—" }
        let cur = currency ?? "美元"
        let formatted = value >= 100 ? String(format: "%.0f", value) : String(format: "%.2f", value)
        if cur == "美元" || cur.uppercased() == "USD" || cur == "$" {
            return "$\(formatted)"
        }
        return "\(formatted) \(cur)"
    }
}

// MARK: - /app/v1/today

public struct EntitlementDTO: Codable, Equatable, Sendable {
    public let isPro: Bool
    public let status: String
    public let productId: String?
    public let expiresAt: String?
    public let source: String?
}

public struct CrossAssetDTO: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let key: String
    public let name: String
    public let price: Double?
    public let change: Double?
    public let changePct: Double?
    public let displayValue: String
    public let deltaText: String
    public let tone: String
    public let source: String
    public let asOf: String?
    public let isDelayedReference: Bool

    public var id: String { key }
}

public struct CrossAssetDetailStatsDTO: Codable, Equatable, Sendable {
    public let latestPrice: Double?
    public let prevClose: Double?
    public let dayOpen: Double?
    public let dayHigh: Double?
    public let dayLow: Double?
    public let highPeriod: Double?
    public let lowPeriod: Double?
    public let high52w: Double?
    public let low52w: Double?
}

public struct CrossAssetDetailResponseDTO: Codable, Equatable, Sendable {
    public let asOf: String
    public let key: String
    public let symbol: String
    public let name: String
    public let unit: String
    public let range: String
    public let visibleCount: Int
    public let quote: CrossAssetDTO
    public let stats: CrossAssetDetailStatsDTO
    public let macroRole: String
    public let iceLinkHint: String
    public let bars: [OHLCBar]
    public let isDelayedReference: Bool
    public let disclaimer: String
}

public struct WatchlistQuoteDTO: Codable, Equatable, Sendable {
    public let price: Double?
    public let changePct: Double?
    public let refClose: Double?
    public let session: String?
    public let isDelayedReference: Bool?

    public init(
        price: Double? = nil,
        changePct: Double? = nil,
        refClose: Double? = nil,
        session: String? = nil,
        isDelayedReference: Bool? = true
    ) {
        self.price = price
        self.changePct = changePct
        self.refClose = refClose
        self.session = session
        self.isDelayedReference = isDelayedReference
    }
}

public struct IceFacetDTO: Codable, Equatable, Identifiable, Sendable {
    public let key: String
    public let label: String
    public let temperature: Double
    public let weight: Double
    public let baseline30d: Double
    public let summary: String

    public var id: String { key }
}

public struct IceCrackDTO: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let kind: String?
    public let title: String
    public let hotLabel: String
    public let coldLabel: String
    public let hotFacet: String
    public let coldFacet: String
    public let deltaTemperature: Double
    public let description: String
}

public struct IceFacetCalloutDTO: Codable, Equatable, Sendable {
    public let key: String
    public let label: String
    public let temperature: Double
    public let summary: String
}

public struct IceMatrixTileDTO: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let label: String
    public let temperature: Double
    public let band: String
    public let drillType: String
    public let drillTarget: String
}

public struct CryoMetricsDTO: Codable, Equatable, Sendable {
    public let meltRate1d: Double
    public let meltRate5d: Double
    public let meltTrendLabel: String
    public let iceDepth: Int
    public let iceDepthLabel: String
    public let crackIndex: Double
    public let crackLevel: String
    public let coreConcentrationPct: Int
    public let coreConcentrationLabel: String
    public let surfaceSummary: String
}

public struct MacroIceBedDTO: Codable, Equatable, Sendable {
    public let temperature: Double
    public let statusLabel: String
    public let nfci: Double?
    public let dfii10: Double?
    public let netLiquidity4wB: Double?
    public let spreadVsMarket: Double?
    public let summary: String
    public let regimeNote: String?

    public init(
        temperature: Double,
        statusLabel: String,
        nfci: Double? = nil,
        dfii10: Double? = nil,
        netLiquidity4wB: Double? = nil,
        spreadVsMarket: Double? = nil,
        summary: String,
        regimeNote: String? = nil
    ) {
        self.temperature = temperature
        self.statusLabel = statusLabel
        self.nfci = nfci
        self.dfii10 = dfii10
        self.netLiquidity4wB = netLiquidity4wB
        self.spreadVsMarket = spreadVsMarket
        self.summary = summary
        self.regimeNote = regimeNote
    }
}

public struct IceChainOverlayDTO: Codable, Equatable, Sendable {
    public let temperature: Double
    public let band: String
    public let spreadVsMarket: Double
    public let spreadLabel: String
    public let regimeLabel: String?
    public let breadthLabel: String?
    public let warmSegments: Int?
    public let activeSegments: Int?
    public let warmLayers: Int?
    public let activeLayers: Int?
    public let activeTickers: Int?
    public let pulseTemperature: Double?
    public let pulseLabel: String?
    public let scaleMode: String?
    public let hottestLayer: String?
    public let coldestLayer: String?
    public let hottestSegment: String?
    public let coldestSegment: String?
    public let summary: String
}

public struct IceGlossaryItemDTO: Codable, Equatable, Identifiable, Sendable {
    public let key: String
    public let term: String
    public let plainTitle: String
    public let summary: String
    public let scaleHint: String

    public var id: String { key }
}

public struct IceIndexDTO: Codable, Equatable, Sendable {
    public let scaleVersion: Int?
    public let minTemperature: Double?
    public let maxTemperature: Double?
    public let day: String
    public let compositeTemperature: Double
    public let band: String
    public let plainSummary: String?
    public let percentile90d: Int
    public let dispersionStd: Double?
    public let dispersionLabel: String?
    public let hottestFacet: IceFacetCalloutDTO?
    public let coldestFacet: IceFacetCalloutDTO?
    public let facets: [IceFacetDTO]
    public let cracks: [IceCrackDTO]
    public let macroIceBed: MacroIceBedDTO?
    public let aiChainOverlay: IceChainOverlayDTO?
    public let matrix: [IceMatrixTileDTO]?
    public let anchorLabel: String?
    public let cryoMetrics: CryoMetricsDTO?
    public let dataSource: String?

    public init(
        day: String,
        compositeTemperature: Double,
        band: String,
        percentile90d: Int,
        dispersionStd: Double?,
        dispersionLabel: String?,
        hottestFacet: IceFacetCalloutDTO?,
        coldestFacet: IceFacetCalloutDTO?,
        facets: [IceFacetDTO],
        cracks: [IceCrackDTO],
        matrix: [IceMatrixTileDTO]?,
        anchorLabel: String?,
        cryoMetrics: CryoMetricsDTO? = nil,
        scaleVersion: Int? = 3,
        minTemperature: Double? = -50.0,
        maxTemperature: Double? = 50.0,
        plainSummary: String? = nil,
        macroIceBed: MacroIceBedDTO? = nil,
        aiChainOverlay: IceChainOverlayDTO? = nil,
        dataSource: String? = nil
    ) {
        self.scaleVersion = scaleVersion
        self.minTemperature = minTemperature
        self.maxTemperature = maxTemperature
        self.day = day
        self.compositeTemperature = compositeTemperature
        self.band = band
        self.plainSummary = plainSummary
        self.percentile90d = percentile90d
        self.dispersionStd = dispersionStd
        self.dispersionLabel = dispersionLabel
        self.hottestFacet = hottestFacet
        self.coldestFacet = coldestFacet
        self.facets = facets
        self.cracks = cracks
        self.macroIceBed = macroIceBed
        self.aiChainOverlay = aiChainOverlay
        self.matrix = matrix
        self.anchorLabel = anchorLabel
        self.cryoMetrics = cryoMetrics
        self.dataSource = dataSource
    }
}

public struct WatchlistRadarItemDTO: Codable, Equatable, Identifiable, Sendable {
    public let symbol: String
    public let name: String
    public let segment: String
    public let headline: String
    public let detail: String
    public let category: String
    public let badge: String
    public let deltaText: String
    public let tone: String
    public let timestampLabel: String
    public let matchKind: String?
    public let segmentMatch: String?
    public let url: String?
    public let sourceCount: Int?
    public let price: Double?
    public let changePct: Double?
    public let refClose: Double?
    public let session: String?

    public var id: String { "\(symbol)-\(segmentMatch ?? "")-\(category)-\(headline)" }
}

public struct PremarketHighlightDTO: Codable, Equatable, Identifiable, Sendable {
    public let symbol: String
    public let name: String
    public let segment: String
    public let price: Double?
    public let changePct: Double?
    public let reason: String
    public let source: String
    public let url: String?

    public var id: String { symbol }
}

public struct PremarketNewsDTO: Codable, Equatable, Identifiable, Sendable {
    public let tier: String
    public let text: String
    public let source: String
    public let symbols: [String]
    public let url: String?

    public var id: String { "\(source)-\(text.prefix(24))" }
}

public struct PremarketFocusDTO: Codable, Equatable, Sendable {
    public let date: String?
    public let headline: String
    public let mood: String
    public let summary: String
    public let moveCount: Int
    public let highlights: [PremarketHighlightDTO]
    public let news: [PremarketNewsDTO]
}

public struct OptionRadarItemDTO: Codable, Equatable, Identifiable, Sendable {
    public let symbol: String
    public let name: String
    public let segment: String
    public let activity: String
    public let volumeX: Double?
    public let premiumX: Double?
    public let cp: Double?
    public let cpBase: Double?
    public let callSharePct: Int?
    public let leanLabel: String
    public let biasDetail: String
    public let leapLabel: String?
    public let hotSummary: String?
    public let why: String

    public var id: String { symbol }
}

public struct OptionRadarDTO: Codable, Equatable, Sendable {
    public let date: String?
    public let marketCp: Double?
    public let marketCpBase: Double?
    public let marketVolX: Double?
    public let strongCount: Int
    public let aiStrongCount: Int
    public let top: [OptionRadarItemDTO]
}

public struct RatingBriefItemDTO: Codable, Equatable, Identifiable, Sendable {
    public let symbol: String
    public let origCode: String
    public let name: String
    public let segment: String
    public let org: String
    public let rating: String
    public let ratingText: String
    public let tpOld: Double?
    public let tpNew: Double?
    public let currency: String
    public let view: String
    public let date: String

    public var id: String { "\(symbol)-\(org)-\(date)" }
}

public struct RatingsBriefDTO: Codable, Equatable, Sendable {
    public let day: String?
    public let items: [RatingBriefItemDTO]
}

public struct PolymarketOutcomeDTO: Codable, Equatable, Identifiable, Sendable {
    public let label: String
    public let labelZh: String?
    public let prob: Double?
    public let chg24h: Double?

    public var id: String { label }

    public var displayLabel: String {
        if let zh = labelZh, !zh.isEmpty { return zh }
        return label
    }
}

public struct MacroOddsPreviewDTO: Codable, Equatable, Identifiable, Sendable {
    public let slug: String
    public let tag: String
    public let title: String
    public let titleZh: String?
    public let leadLabel: String
    public let leadLabelZh: String?
    public let leadProb: Double?
    public let chg24h: Double?
    public let summary: String
    public let summaryZh: String?
    public let outcomes: [PolymarketOutcomeDTO]?
    public let url: String?

    public var id: String { slug }

    public var displayTitle: String {
        if let zh = titleZh, !zh.isEmpty { return zh }
        return title
    }

    public var displayLeadLabel: String {
        if let zh = leadLabelZh, !zh.isEmpty { return zh }
        return leadLabel
    }

    public var displaySummary: String {
        if let zh = summaryZh, !zh.isEmpty { return zh }
        return summary
    }
}

public struct DigestSourceDTO: Codable, Equatable, Identifiable, Sendable {
    public let label: String
    public let url: String?

    public var id: String { "\(label)-\(url ?? "")" }
}

public struct DigestSummaryDTO: Codable, Equatable, Identifiable, Sendable {
    public let slug: String
    public let title: String
    public let subtitle: String
    public let date: String
    public let time: String
    public let contentKind: String
    public let categoryLabel: String
    public let tags: [String]
    public let hero: String
    public let heroLabel: String
    public let heroTone: String
    public let market: String
    public let author: String
    public let tickers: [String]
    public let sources: [DigestSourceDTO]
    public let thumbUrl: String?
    public let posterUrl: String
    public let posterDownloadUrl: String
    public let updatedAt: String?

    public var id: String { slug }
}

// MARK: - Daily Full Reports & Bilingual News Preferences

public enum DailyReportKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case premarket
    case option
    case research

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .premarket: return "美股盘前日报"
        case .option: return "期权异动日报"
        case .research: return "AI 链研报日报"
        }
    }

    public var shortTitle: String {
        switch self {
        case .premarket: return "盘前日报"
        case .option: return "期权日报"
        case .research: return "研报日报"
        }
    }

    public var systemImage: String {
        switch self {
        case .premarket: return "sunrise.fill"
        case .option: return "waveform.path.ecg"
        case .research: return "doc.text.magnifyingglass"
        }
    }

    public var iceIcon: IceIcon {
        switch self {
        case .premarket: return .sunrise
        case .option: return .activitySparkles
        case .research: return .bookSparkles
        }
    }
}

public struct DailyReportChannelDTO: Codable, Equatable, Identifiable, Sendable {
    public let kind: String
    public let title: String
    public let shortTitle: String
    public let subtitle: String
    public let accent: String
    public let latestDate: String?
    public let headline: String
    public let mood: String
    public let summary: String
    public let statLabel: String
    public let dates: [String]
    public let latestUrl: String

    public var id: String { kind }
    public var reportKind: DailyReportKind { DailyReportKind(rawValue: kind) ?? .premarket }
}

public struct DailyReportsResponseDTO: Codable, Equatable, Sendable {
    public let asOf: String
    public let channels: [DailyReportChannelDTO]
    public let disclaimer: String
}

public struct DailyReportRoute: Identifiable, Equatable, Sendable {
    public let kind: DailyReportKind
    public let date: String?
    public var id: String { "\(kind.rawValue)-\(date ?? "latest")" }

    public init(kind: DailyReportKind, date: String? = nil) {
        self.kind = kind
        self.date = date
    }
}

public enum NewsLanguageMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case bilingual
    case chinese
    case original

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .bilingual: return "双语"
        case .chinese: return "中文"
        case .original: return "原文"
        }
    }
}

public struct FlashSourceLinkDTO: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let source: String
    public let url: String
    public let title: String?

    public var id: String { "\(source)|\(url)" }

    public init(source: String, url: String, title: String? = nil) {
        self.source = source
        self.url = url
        self.title = title
    }
}

public struct FlashItemDTO: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let clusterId: String?
    public let publishedAt: String
    public let updatedAt: String?
    public let timeLabel: String
    public let source: String
    public let sourceKind: String
    public let sourceCount: Int?
    public let sources: [String]?
    public let sourceLinks: [FlashSourceLinkDTO]?
    public let importanceScore: Double?
    public let tier: String
    public let lang: String?
    public let headline: String
    public let headlineZh: String?
    public let summary: String
    public let summaryZh: String?
    public let keyPoints: [String]?
    public let tickers: [String]
    public let segments: [String]?
    public let layers: [String]?
    public let tags: [String]
    public let url: String?
    public let inWatchlist: Bool
    public let inFollowedSegment: Bool?
    public let matchedSegments: [String]?

    public init(
        id: String,
        clusterId: String? = nil,
        publishedAt: String,
        updatedAt: String? = nil,
        timeLabel: String,
        source: String,
        sourceKind: String,
        sourceCount: Int? = nil,
        sources: [String]? = nil,
        sourceLinks: [FlashSourceLinkDTO]? = nil,
        importanceScore: Double? = nil,
        tier: String,
        lang: String? = nil,
        headline: String,
        headlineZh: String? = nil,
        summary: String = "",
        summaryZh: String? = nil,
        keyPoints: [String]? = nil,
        tickers: [String] = [],
        segments: [String]? = nil,
        layers: [String]? = nil,
        tags: [String] = [],
        url: String? = nil,
        inWatchlist: Bool = false,
        inFollowedSegment: Bool? = nil,
        matchedSegments: [String]? = nil
    ) {
        self.id = id
        self.clusterId = clusterId
        self.publishedAt = publishedAt
        self.updatedAt = updatedAt
        self.timeLabel = timeLabel
        self.source = source
        self.sourceKind = sourceKind
        self.sourceCount = sourceCount
        self.sources = sources
        self.sourceLinks = sourceLinks
        self.importanceScore = importanceScore
        self.tier = tier
        self.lang = lang
        self.headline = headline
        self.headlineZh = headlineZh
        self.summary = summary
        self.summaryZh = summaryZh
        self.keyPoints = keyPoints
        self.tickers = tickers
        self.segments = segments
        self.layers = layers
        self.tags = tags
        self.url = url
        self.inWatchlist = inWatchlist
        self.inFollowedSegment = inFollowedSegment
        self.matchedSegments = matchedSegments
    }

    public var isEnglishSource: Bool {
        if let lang { return lang.lowercased() == "en" }
        return !headline.unicodeScalars.contains(where: { (0x4E00...0x9FFF).contains($0.value) })
    }

    public var resolvedSourceCount: Int {
        max(sourceCount ?? 1, max(sources?.count ?? 1, sourceLinks?.count ?? 1))
    }

    public var resolvedSegments: [String] {
        segments ?? []
    }

    public var resolvedKeyPoints: [String] {
        guard let keyPoints else { return [] }
        let mainHead = (headlineZh ?? headline).trimmingCharacters(in: .whitespacesAndNewlines)
        var seen = Set<String>()
        var out: [String] = []
        for raw in keyPoints {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count >= 6 else { continue }
            if trimmed.hasPrefix("无相关财经") || trimmed.hasPrefix("没有提供") || trimmed.hasPrefix("无法翻译") { continue }
            if trimmed.caseInsensitiveCompare(mainHead) == .orderedSame { continue }
            if seen.insert(trimmed).inserted {
                out.append(trimmed)
            }
            if out.count >= 3 { break }
        }
        return out
    }

    public var resolvedSourceLinks: [FlashSourceLinkDTO] {
        if let sourceLinks, !sourceLinks.isEmpty {
            return sourceLinks
        }
        if let url, !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return [FlashSourceLinkDTO(source: source, url: url, title: headline)]
        }
        return []
    }

    public var isUpdatedEvent: Bool {
        guard let updatedAt, !updatedAt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return false
        }
        return true
    }

    public var isOfficialPrimary: Bool {
        sourceKind == "sec" || sourceKind == "wire" || sourceKind == "macro"
    }

    /// 过滤 SEC 纯编号元数据或异常占位词后，按当前语言模式返回副标题/摘要（空则返回 nil）
    public func displaySummary(mode: NewsLanguageMode) -> String? {
        let raw = (!isEnglishSource || mode == .original) ? summary : (summaryZh ?? summary)
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 4 else { return nil }
        if trimmed.hasPrefix("Filed:") && trimmed.contains("AccNo:") { return nil }
        if trimmed.hasPrefix("无相关财经") || trimmed.hasPrefix("没有提供") || trimmed.hasPrefix("无法翻译") { return nil }
        let mainHead = (!isEnglishSource || mode == .original) ? headline : (headlineZh ?? headline)
        if trimmed.caseInsensitiveCompare(mainHead.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame {
            return nil
        }
        return trimmed
    }

    /// 列表行优先展示精炼摘要；若摘要为空但有结构化要点，则回退展示第 1 条核心事实
    public func listPreviewLine(mode: NewsLanguageMode) -> String? {
        if let summary = displaySummary(mode: mode) {
            return summary
        }
        if mode != .original, let firstPoint = resolvedKeyPoints.first {
            return firstPoint
        }
        return nil
    }

    public var sourceKindLabel: String {
        switch sourceKind {
        case "sec": return "SEC 公告"
        case "macro": return "宏观官方"
        case "media": return "主流财经"
        case "pulse": return "赔率脉冲"
        default: return "官方通讯社"
        }
    }
}

public struct FlashesResponseDTO: Codable, Equatable, Sendable {
    public let asOf: String
    public let total: Int
    public let items: [FlashItemDTO]
    public let disclaimer: String
}

public struct TodayResponseDTO: Codable, Equatable, Sendable {
    public let asOf: String
    public let date: String
    public let sessionLabel: String
    public let entitlement: EntitlementDTO
    public let crossAssets: [CrossAssetDTO]
    public let macroCalendar: [OfficialMacroCalendarEventDTO]?
    public let iceIndex: IceIndexDTO
    public let iceHistory: [IceHistoryPointDTO]?
    public let watchlistCount: Int
    public let watchlistQuotes: [String: WatchlistQuoteDTO]?
    public let followedSegments: [String]?
    public let importantAlerts: [FlashItemDTO]?
    public let watchlistRadar: [WatchlistRadarItemDTO]
    public let flashes: [FlashItemDTO]?
    public let premarketFocus: PremarketFocusDTO
    public let optionRadar: OptionRadarDTO
    public let ratingsBrief: RatingsBriefDTO
    public let macroPulsePreview: [MacroOddsPreviewDTO]
    public let dailyReports: [DailyReportChannelDTO]?
    public let featuredDigests: [DigestSummaryDTO]
    public let disclaimer: String
}

// MARK: - /app/v1/ice-lab

public struct IceHistoryPointDTO: Codable, Equatable, Identifiable, Sendable {
    public let day: String
    public let composite: Double
    public let band: String
    public let anchorLabel: String?
    public let meltRate1d: Double?
    public let iceDepth: Int?
    public let crackIndex: Double?
    public let macroBedTemp: Double?

    public var id: String { day }

    public init(
        day: String,
        composite: Double,
        band: String,
        anchorLabel: String? = nil,
        meltRate1d: Double? = nil,
        iceDepth: Int? = nil,
        crackIndex: Double? = nil,
        macroBedTemp: Double? = nil
    ) {
        self.day = day
        self.composite = composite
        self.band = band
        self.anchorLabel = anchorLabel
        self.meltRate1d = meltRate1d
        self.iceDepth = iceDepth
        self.crackIndex = crackIndex
        self.macroBedTemp = macroBedTemp
    }
}

public struct IceLabResponseDTO: Codable, Equatable, Sendable {
    public let asOf: String
    public let iceIndex: IceIndexDTO
    public let macroIceBed: MacroIceBedDTO?
    public let cracks: [IceCrackDTO]
    public let history30d: [IceHistoryPointDTO]
    public let history1y: [IceHistoryPointDTO]?
    public let matrix: [IceMatrixTileDTO]
    public let aiChainOverlay: IceChainOverlayDTO?
    public let glossary: [IceGlossaryItemDTO]?
    public let disclaimer: String
}

// MARK: - /app/v1/explore

public struct SegmentTickerDTO: Codable, Equatable, Identifiable, Sendable {
    public let symbol: String
    public let globalCode: String?
    public let name: String
    public let tier: String
    public let price: Double?
    public let changePct: Double?
    public let optionVolX: Double?
    public let optionLeanLabel: String?
    public let optionActivity: String?

    public var id: String { "\(symbol)-\(tier)" }
}

public struct ExploreSegmentDTO: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let layer: String
    public let segment: String
    public let temperature: Double
    public let band: String
    public let heatSource: String?
    public let relSpy20dPct: Double?
    public let rvolRatio: Double?
    public let above50maPct: Int?
    public let optionHeatX: Double?
    public let optionCp: Double?
    public let optionCpDev: Double?
    public let optionLeanLabel: String?
    public let premarketMedPct: Double?
    public let researchStance: String?
    public let researchView: String?
    public let coreCount: Int
    public let edgeCount: Int
    public let crossCount: Int
    public let members: [SegmentTickerDTO]

    public init(
        id: String,
        layer: String,
        segment: String,
        temperature: Double,
        band: String,
        optionHeatX: Double?,
        optionCp: Double?,
        optionCpDev: Double?,
        optionLeanLabel: String?,
        premarketMedPct: Double?,
        researchStance: String?,
        researchView: String?,
        coreCount: Int,
        edgeCount: Int,
        crossCount: Int,
        members: [SegmentTickerDTO],
        heatSource: String? = nil,
        relSpy20dPct: Double? = nil,
        rvolRatio: Double? = nil,
        above50maPct: Int? = nil
    ) {
        self.id = id
        self.layer = layer
        self.segment = segment
        self.temperature = temperature
        self.band = band
        self.heatSource = heatSource
        self.relSpy20dPct = relSpy20dPct
        self.rvolRatio = rvolRatio
        self.above50maPct = above50maPct
        self.optionHeatX = optionHeatX
        self.optionCp = optionCp
        self.optionCpDev = optionCpDev
        self.optionLeanLabel = optionLeanLabel
        self.premarketMedPct = premarketMedPct
        self.researchStance = researchStance
        self.researchView = researchView
        self.coreCount = coreCount
        self.edgeCount = edgeCount
        self.crossCount = crossCount
        self.members = members
    }
}

public struct ExploreLayerDTO: Codable, Equatable, Identifiable, Sendable {
    public let layer: String
    public let temperature: Double
    public let band: String
    public let weight: Double?
    public let warmSegments: Int?
    public let activeSegments: Int?
    public let segmentCount: Int
    public let tickerCount: Int
    public let segments: [ExploreSegmentDTO]

    public init(
        layer: String,
        temperature: Double,
        band: String,
        segmentCount: Int,
        tickerCount: Int,
        segments: [ExploreSegmentDTO],
        weight: Double? = nil,
        warmSegments: Int? = nil,
        activeSegments: Int? = nil
    ) {
        self.layer = layer
        self.temperature = temperature
        self.band = band
        self.weight = weight
        self.warmSegments = warmSegments
        self.activeSegments = activeSegments
        self.segmentCount = segmentCount
        self.tickerCount = tickerCount
        self.segments = segments
    }

    public var id: String { layer }
}

public struct PolymarketEventDTO: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let slug: String
    public let tag: String
    public let symbol: String?
    public let title: String
    public let titleZh: String?
    public let summary: String
    public let summaryZh: String?
    public let leadLabel: String
    public let leadLabelZh: String?
    public let leadProb: Double?
    public let chg24h: Double?
    public let vol24h: Double
    public let alert: Bool
    public let outcomes: [PolymarketOutcomeDTO]?
    public let url: String?

    public var displayTitle: String {
        if let zh = titleZh, !zh.isEmpty { return zh }
        return title
    }

    public var displaySummary: String {
        if let zh = summaryZh, !zh.isEmpty { return zh }
        return summary
    }

    public var displayLeadLabel: String {
        if let zh = leadLabelZh, !zh.isEmpty { return zh }
        return leadLabel
    }
}

public struct MacroAlertDTO: Codable, Equatable, Identifiable, Sendable {
    public let key: String
    public let name: String
    public let metric: String
    public let reason: String

    public var id: String { "\(key)-\(metric)" }
}

public struct AsiaIndexDTO: Codable, Equatable, Identifiable, Sendable {
    public let key: String
    public let name: String
    public let price: Double?
    public let changePct: Double?
    public let stale: Bool

    public var id: String { key }
}

public struct MacroRatesDTO: Codable, Equatable, Sendable {
    public struct YieldQuote: Codable, Equatable, Sendable {
        public let price: Double?
        public let chg: Double?
    }
    public struct RatePoint: Codable, Equatable, Sendable {
        public let value: Double?
        public let delta: Double?
    }
    public let us10y: YieldQuote?
    public let us30y: YieldQuote?
    public let us2y: RatePoint?
    public let spread2s10s: Double?
    public let hyOas: RatePoint?
    public let t10yie: RatePoint?
}

public struct OfficialMacroValueDTO: Codable, Equatable, Sendable {
    public let date: String?
    public let value: Double?
    public let delta: Double?
}

public struct OfficialMacroSeriesPointDTO: Codable, Equatable, Identifiable, Sendable {
    public let date: String
    public let value: Double

    public var id: String { date }
}

public struct OfficialCurvePointDTO: Codable, Equatable, Identifiable, Sendable {
    public let tenor: String
    public let months: Int
    public let current: Double
    public let prev1m: Double?
    public let date: String?

    public var id: String { tenor }
}

public struct OfficialMacroCalendarEventDTO: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let date: String
    public let timeEt: String?
    public let dateBj: String?
    public let timeBj: String?
    public let releaseAt: String?
    public let title: String
    public let agency: String?
    public let category: String?
    public let importance: String?
    public let sourceUrl: String?
    public let daysUntil: Int?
    public let countdownLabel: String?

    /// 优先展示精确北京时间（如「2026-12-23 · 21:30 北京时间」），回退美东时间
    public var displayScheduleText: String {
        if let dbj = dateBj, let tbj = timeBj, !dbj.isEmpty, !tbj.isEmpty {
            return "\(dbj) · \(tbj)"
        }
        if let tet = timeEt, !tet.isEmpty {
            return "\(date) · \(tet)"
        }
        return date
    }

    public var categoryLabel: String? {
        guard let cat = category, !cat.isEmpty else { return nil }
        switch cat.lowercased() {
        case "rates": return "利率"
        case "jobs": return "就业"
        case "inflation": return "通胀"
        default: return cat
        }
    }
}

public struct OfficialYieldCurveDTO: Codable, Equatable, Sendable {
    public let effr: OfficialMacroValueDTO?
    public let sofr: OfficialMacroValueDTO?
    public let us2y: OfficialMacroValueDTO?
    public let us5y: OfficialMacroValueDTO?
    public let us10y: OfficialMacroValueDTO?
    public let us20y: OfficialMacroValueDTO?
    public let us30y: OfficialMacroValueDTO?
    public let spread10y2y: OfficialMacroValueDTO?
    public let real10y: OfficialMacroValueDTO?
    public let usdBroad: OfficialMacroValueDTO?
    public let curvePoints: [OfficialCurvePointDTO]?
    public let spreadSeries30d: [OfficialMacroSeriesPointDTO]?
}

public struct OfficialLiquidityPointDTO: Codable, Equatable, Identifiable, Sendable {
    public let date: String
    public let netT: Double?
    public let fedAssetsT: Double?
    public let tgaB: Double?
    public let rrpB: Double?

    public var id: String { date }
}

public struct OfficialLiquidityDTO: Codable, Equatable, Sendable {
    public let asOf: String?
    public let fedAssetsT: Double?
    public let tgaB: Double?
    public let onRrpB: Double?
    public let netLiquidityT: Double?
    public let netDelta4wB: Double?
    public let series12w: [OfficialLiquidityPointDTO]?
}

public struct OfficialMacroFundamentalsDTO: Codable, Equatable, Sendable {
    public let cpiYoy: OfficialMacroValueDTO?
    public let corePceYoy: OfficialMacroValueDTO?
    public let unemploymentRate: OfficialMacroValueDTO?
}

public struct OfficialMacroDTO: Codable, Equatable, Sendable {
    public let asOf: String
    public let attribution: String
    public let yieldCurve: OfficialYieldCurveDTO?
    public let liquidity: OfficialLiquidityDTO?
    public let fundamentals: OfficialMacroFundamentalsDTO?
    public let calendar: [OfficialMacroCalendarEventDTO]?
}

public struct MacroPulseDTO: Codable, Equatable, Sendable {
    public let crossAssets: [CrossAssetDTO]
    public let rates: MacroRatesDTO?
    public let polymarketMacro: [PolymarketEventDTO]
    public let polymarketTopics: [PolymarketEventDTO]
    public let macroAlerts: [MacroAlertDTO]
    public let asiaSummary: String
    public let asiaIndices: [AsiaIndexDTO]
    public let officialMacro: OfficialMacroDTO?
}

public struct SectorTopicDTO: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let temperature: Double
    public let band: String
    public let layerKeys: [String]
    public let tickers: [String]
    public let digestCount: Int
    public let digests: [DigestSummaryDTO]
}

public struct ExploreResponseDTO: Codable, Equatable, Sendable {
    public let asOf: String
    public let totalLayers: Int
    public let totalSegments: Int
    public let totalTickers: Int
    public let layers: [ExploreLayerDTO]
    public let macroPulse: MacroPulseDTO
    public let sectors: [SectorTopicDTO]
    public let disclaimer: String
}

// MARK: - /app/v1/stock/:symbol & /app/v1/search

public struct StockExposureDTO: Codable, Equatable, Identifiable, Sendable {
    public let layer: String
    public let segment: String
    public let tier: String

    public var id: String { "\(layer)-\(segment)-\(tier)" }
}

public struct StockQuoteSnapshotDTO: Codable, Equatable, Sendable {
    public let session: String
    public let price: Double?
    public let refClose: Double?
    public let changePct: Double?
    public let asOf: String?
    public let isDelayedReference: Bool
}

public struct StockTargetPriceDTO: Codable, Equatable, Identifiable, Sendable {
    public let org: String
    public let tp: Double
    public let tpOld: Double?
    public let currency: String
    public let rating: String
    public let ratingText: String
    public let date: String
    public let view: String?
    public let points: [String]?

    public var id: String { "\(org)-\(date)-\(tp)" }

    public init(
        org: String,
        tp: Double,
        tpOld: Double? = nil,
        currency: String,
        rating: String,
        ratingText: String,
        date: String,
        view: String? = nil,
        points: [String]? = nil
    ) {
        self.org = org
        self.tp = tp
        self.tpOld = tpOld
        self.currency = currency
        self.rating = rating
        self.ratingText = ratingText
        self.date = date
        self.view = view
        self.points = points
    }
}

public struct StockResearchViewDTO: Codable, Equatable, Identifiable, Sendable {
    public let org: String
    public let date: String
    public let stance: String
    public let rating: String
    public let ratingText: String
    public let tp: Double?
    public let tpOld: Double?
    public let currency: String
    public let view: String
    public let points: [String]

    public var id: String { "\(org)-\(date)-\(view.prefix(16))" }
}

public struct StockRatingsDTO: Codable, Equatable, Sendable {
    public let count: Int
    public let currency: String
    public let low: Double?
    public let median: Double?
    public let high: Double?
    public let latestDate: String?
    public let targets: [StockTargetPriceDTO]
    public let recentViews: [StockResearchViewDTO]
}

public struct StockOptionDayDTO: Codable, Equatable, Identifiable, Sendable {
    public let date: String
    public let present: Bool
    public let vol: Int
    public let volX: Double
    public let callShare: Double?
    public let cp: Double?
    public let leapVol: Int
    public let hotSummary: String?

    public var id: String { date }
}

public struct StockOptionsDTO: Codable, Equatable, Sendable {
    public let latestDate: String?
    public let activity: String
    public let leanLabel: String
    public let volumeX: Double?
    public let premiumX: Double?
    public let cp: Double?
    public let cpBase: Double?
    public let callSharePct: Int?
    public let leapTrendPct: Int?
    public let hotSummary: String?
    public let series30d: [StockOptionDayDTO]
}

public struct StockNewsItemDTO: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let headline: String
    public let headlineZh: String?
    public let summary: String
    public let summaryZh: String?
    public let keyPoints: [String]?
    public let sourceLinks: [FlashSourceLinkDTO]?
    public let updatedAt: String?
    public let lang: String?
    public let source: String
    public let publishedAt: String
    public let timeLabel: String
    public let tag: String
    public let tier: String?
    public let sourceCount: Int?
    public let tickers: [String]?
    public let segments: [String]?
    public let tags: [String]?
    public let url: String?

    public init(
        id: String,
        headline: String,
        headlineZh: String? = nil,
        summary: String = "",
        summaryZh: String? = nil,
        keyPoints: [String]? = nil,
        sourceLinks: [FlashSourceLinkDTO]? = nil,
        updatedAt: String? = nil,
        lang: String? = nil,
        source: String,
        publishedAt: String = "",
        timeLabel: String = "",
        tag: String = "官方公告",
        tier: String? = nil,
        sourceCount: Int? = nil,
        tickers: [String]? = nil,
        segments: [String]? = nil,
        tags: [String]? = nil,
        url: String? = nil
    ) {
        self.id = id
        self.headline = headline
        self.headlineZh = headlineZh
        self.summary = summary
        self.summaryZh = summaryZh
        self.keyPoints = keyPoints
        self.sourceLinks = sourceLinks
        self.updatedAt = updatedAt
        self.lang = lang
        self.source = source
        self.publishedAt = publishedAt
        self.timeLabel = timeLabel
        self.tag = tag
        self.tier = tier
        self.sourceCount = sourceCount
        self.tickers = tickers
        self.segments = segments
        self.tags = tags
        self.url = url
    }

    public var isEnglishSource: Bool {
        if let lang { return lang.lowercased() == "en" }
        return !headline.unicodeScalars.contains(where: { (0x4E00...0x9FFF).contains($0.value) })
    }

    public var isBYOK: Bool {
        tag.hasPrefix("BYOK")
    }

    public var resolvedKeyPoints: [String] {
        guard let keyPoints else { return [] }
        let mainHead = (headlineZh ?? headline).trimmingCharacters(in: .whitespacesAndNewlines)
        var seen = Set<String>()
        var out: [String] = []
        for raw in keyPoints {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count >= 6 else { continue }
            if trimmed.caseInsensitiveCompare(mainHead) == .orderedSame { continue }
            if seen.insert(trimmed).inserted {
                out.append(trimmed)
            }
            if out.count >= 3 { break }
        }
        return out
    }

    public var resolvedSourceLinks: [FlashSourceLinkDTO] {
        if let sourceLinks, !sourceLinks.isEmpty {
            return sourceLinks
        }
        if let url, !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return [FlashSourceLinkDTO(source: source, url: url, title: headline)]
        }
        return []
    }

    public var resolvedSourceCount: Int {
        max(sourceCount ?? 1, resolvedSourceLinks.count)
    }

    /// 兼容媒体快讯 summary 为空但 summaryZh 有值的情况（修复先前仅检查 summary 非空导致中文摘要不显示的问题）
    public func displaySummary(mode: NewsLanguageMode, translatedSummary: String? = nil) -> String? {
        let raw: String
        if !isEnglishSource || mode == .original {
            raw = summary.isEmpty ? (summaryZh ?? "") : summary
        } else {
            raw = summaryZh ?? translatedSummary ?? summary
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 4 else { return nil }
        if trimmed.hasPrefix("Filed:") && trimmed.contains("AccNo:") { return nil }
        if trimmed.hasPrefix("无相关财经") || trimmed.hasPrefix("没有提供") || trimmed.hasPrefix("无法翻译") { return nil }
        let mainHead = (!isEnglishSource || mode == .original) ? headline : (headlineZh ?? headline)
        if trimmed.caseInsensitiveCompare(mainHead.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame {
            return nil
        }
        return trimmed
    }
}

public struct StockPeerDTO: Codable, Equatable, Identifiable, Sendable {
    public let symbol: String
    public let name: String
    public let tier: String
    public let price: Double?
    public let changePct: Double?

    public var id: String { symbol }
}

public struct StockCompanyProfileDTO: Codable, Equatable, Sendable {
    public let cik: String?
    public let entityName: String
    public let industryZh: String?
    public let sicDescription: String?
    public let exchange: String?
    public let fiscalYearEnd: String?
    public let headquarters: String?
    public let summaryZh: String?
    public let wikipediaUrl: String?
}

public struct StockFinancialPeriodDTO: Codable, Equatable, Identifiable, Sendable {
    public let periodEnd: String
    public let label: String
    public let revenue: Double?
    public let grossProfit: Double?
    public let grossMarginPct: Double?
    public let rdExpense: Double?
    public let rdRatioPct: Double?
    public let operatingIncome: Double?
    public let operatingMarginPct: Double?
    public let netIncome: Double?
    public let netMarginPct: Double?
    public let epsDiluted: Double?
    public let operatingCashFlow: Double?
    public let capex: Double?
    public let freeCashFlow: Double?
    public let fcfMarginPct: Double?
    public let shareBuyback: Double?
    public let dilutedShares: Double?
    public let dilutedSharesYoyPct: Double?
    public let revenueYoyPct: Double?
    public let netIncomeYoyPct: Double?

    public var id: String { periodEnd }
}

public struct StockBalanceSheetDTO: Codable, Equatable, Sendable {
    public let asOf: String
    public let cashAndShortTerm: Double?
    public let totalDebt: Double?
    public let netCash: Double?
    public let totalLiabilities: Double?
    public let stockholdersEquity: Double?
}

public struct StockFinancialsDTO: Codable, Equatable, Sendable {
    public let currency: String
    public let periodType: String
    public let periods: [StockFinancialPeriodDTO]
    public let balanceSheet: StockBalanceSheetDTO?
}

public struct StockSecFilingDTO: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let form: String
    public let label: String
    public let filingDate: String
    public let reportDate: String?
    public let description: String
    public let url: String
}

public struct StockFundamentalsDTO: Codable, Equatable, Sendable {
    public let hasSecData: Bool
    public let asOf: String
    public let source: String
    public let profile: StockCompanyProfileDTO?
    public let financials: StockFinancialsDTO?
    public let recentFilings: [StockSecFilingDTO]?
}

public struct StockHubResponseDTO: Codable, Equatable, Sendable {
    public let asOf: String
    public let symbol: String
    public let resolvedFrom: String
    public let globalCode: String?
    public let name: String
    public let aliases: [String]
    public let appleStocksUrl: String
    public let logoUrl: String?
    public let primaryLayer: String?
    public let primarySegment: String?
    public let primaryTier: String?
    public let exposures: [StockExposureDTO]
    public let quoteSnapshot: StockQuoteSnapshotDTO?
    public let ratings: StockRatingsDTO
    public let options: StockOptionsDTO
    public let news: [StockNewsItemDTO]?
    public let fundamentals: StockFundamentalsDTO?
    public let relatedDigests: [DigestSummaryDTO]
    public let peers: [StockPeerDTO]
    public let disclaimer: String
}

public struct SearchStockHitDTO: Codable, Equatable, Identifiable, Sendable {
    public let symbol: String
    public let globalCode: String?
    public let name: String
    public let primaryLayer: String?
    public let primarySegment: String?
    public let primaryTier: String?

    public var id: String { symbol }
}

public struct SearchSegmentHitDTO: Codable, Equatable, Identifiable, Sendable {
    public let layer: String
    public let segment: String
    public let core: [String]
    public let total: Int

    public var id: String { "\(layer)-\(segment)" }
}

public struct SearchResponseDTO: Codable, Equatable, Sendable {
    public let query: String
    public let stocks: [SearchStockHitDTO]
    public let segments: [SearchSegmentHitDTO]
    public let digests: [DigestSummaryDTO]
}

// MARK: - /app/v1/digests

public struct DigestCategoryDTO: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let label: String
}

public struct DigestListResponseDTO: Codable, Equatable, Sendable {
    public let category: String
    public let total: Int
    public let categories: [DigestCategoryDTO]
    public let items: [DigestSummaryDTO]
    public let disclaimer: String
}

public struct DigestSectionDTO: Codable, Equatable, Identifiable, Sendable {
    public let title: String
    public let body: String

    public var id: String { title }
}

public struct DigestDiagramNodeDTO: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String?
    public let ticker: String?
    public let tone: String?
    public let role: String? // "core" | "peripheral"
}

public struct DigestDiagramEdgeDTO: Codable, Equatable, Identifiable, Sendable {
    public let from: String
    public let to: String
    public let label: String?
    public let tone: String?

    public var id: String { "\(from)->\(to)-\(label ?? "")" }
}

public struct DigestDiagramDTO: Codable, Equatable, Sendable {
    public let title: String
    public let subtitle: String?
    public let nodes: [DigestDiagramNodeDTO]
    public let edges: [DigestDiagramEdgeDTO]?
    public let footnote: String?
}

public struct DigestDetailResponseDTO: Codable, Equatable, Sendable {
    public let slug: String
    public let title: String
    public let subtitle: String
    public let date: String
    public let time: String
    public let contentKind: String
    public let categoryLabel: String
    public let tags: [String]
    public let hero: String
    public let heroLabel: String
    public let heroTone: String
    public let market: String
    public let author: String
    public let tickers: [String]
    public let sources: [DigestSourceDTO]
    public let thumbUrl: String?
    public let posterUrl: String
    public let posterDownloadUrl: String
    public let summary: String
    public let points: [String]
    public let sections: [DigestSectionDTO]
    public let diagram: DigestDiagramDTO?
    public let disclaimer: String
}

// MARK: - Auth & User State

public struct PushRulesDTO: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var premarketDigest: Bool
    public var optionSurge: Bool
    public var ratingChange: Bool
    public var quietHoursStart: String
    public var quietHoursEnd: String

    public init(
        enabled: Bool = false,
        premarketDigest: Bool = true,
        optionSurge: Bool = true,
        ratingChange: Bool = true,
        quietHoursStart: String = "23:00",
        quietHoursEnd: String = "07:00"
    ) {
        self.enabled = enabled
        self.premarketDigest = premarketDigest
        self.optionSurge = optionSurge
        self.ratingChange = ratingChange
        self.quietHoursStart = quietHoursStart
        self.quietHoursEnd = quietHoursEnd
    }
}

public struct UserStateDTO: Codable, Equatable, Sendable {
    public let watchlist: [String]
    public let bookmarks: [String]
    public let followedSegments: [String]?
    public let pushRules: PushRulesDTO
    public let updatedAt: String?
}

public struct AuthUserDTO: Codable, Equatable, Sendable {
    public let userId: String
    public let provider: String
    public let email: String?
    public let nickname: String?
}

public struct AuthSessionResponseDTO: Codable, Equatable, Sendable {
    public let ok: Bool
    public let accessToken: String
    public let refreshToken: String
    public let tokenType: String
    public let expiresIn: Int
    public let user: AuthUserDTO
    public let state: UserStateDTO
}

public struct UserStateResponseDTO: Codable, Equatable, Sendable {
    public let ok: Bool
    public let userId: String
    public let state: UserStateDTO
}

public struct DeleteAccountResponseDTO: Codable, Equatable, Sendable {
    public let ok: Bool
    public let deleted: Bool
}
