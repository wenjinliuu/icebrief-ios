import Foundation

public enum BYOKProvider: String, CaseIterable, Identifiable, Codable, Sendable {
    case finnhub
    case twelveData = "twelvedata"
    case massive

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .finnhub: return "Finnhub"
        case .twelveData: return "Twelve Data"
        case .massive: return "Massive (Polygon)"
        }
    }

    public var placeholderHint: String {
        switch self {
        case .finnhub: return "填入个人 Finnhub Token（推荐主力）"
        case .twelveData: return "填入个人 Twelve Data API Key（推荐 K 线）"
        case .massive: return "填入个人 Massive / Polygon API Key（备选）"
        }
    }

    public var supportsCompanyNews: Bool {
        switch self {
        case .finnhub, .massive: return true
        case .twelveData: return false
        }
    }

    public var supportsFreeDailyChart: Bool {
        switch self {
        case .twelveData, .massive: return true
        case .finnhub: return false
        }
    }

    public var capabilityHint: String {
        switch self {
        case .finnhub: return "60次/分 · 实时价 + 公司新闻 + 估值/评级/内部人/财报日历"
        case .twelveData: return "800次/天 · 免费日 K 线（配交易日缓存防限流）+ 实时价兜底"
        case .massive: return "5次/分 · 近 2 年日 K 线备选兜底（兼容旧 Polygon Key）"
        }
    }

    public var freeQuotaBadge: String {
        switch self {
        case .finnhub: return "免费 · 60次/分"
        case .twelveData: return "免费 · 800次/天"
        case .massive: return "免费 · 5次/分"
        }
    }

    public var registerURL: URL {
        switch self {
        case .finnhub: return URL(string: "https://finnhub.io/register")!
        case .twelveData: return URL(string: "https://twelvedata.com/register")!
        case .massive: return URL(string: "https://massive.com/dashboard/signup")!
        }
    }

    public var dashboardURL: URL {
        switch self {
        case .finnhub: return URL(string: "https://finnhub.io/dashboard")!
        case .twelveData: return URL(string: "https://twelvedata.com/account/api-keys")!
        case .massive: return URL(string: "https://massive.com/dashboard/keys")!
        }
    }

    public var freeTierSteps: [String] {
        switch self {
        case .finnhub:
            return [
                "点击「免费注册」用邮箱或 Google 登录 Finnhub（无需绑卡）",
                "进入 Dashboard 首页即可直接看到你的 API Key（点复制按钮）",
                "回到此处点击「粘贴」并保存，立刻解锁自选与个股实时报价、PE/估值与媒体新闻",
            ]
        case .twelveData:
            return [
                "点击「免费注册」创建 Twelve Data 免费账户（Basic 档 800 次/天、无需绑卡）",
                "打开控制台 API Keys 页面，复制 Default API Key",
                "回到此处粘贴并保存，解锁专业日 K 线与 MA/EMA/BOLL/MACD/RSI/KDJ 指标",
            ]
        case .massive:
            return [
                "点击「免费注册」登录 Massive（原 Polygon.io，兼容旧 Polygon Key）",
                "在 Keys 页面复制个人 API Key，用作日 K 线备选兜底数据源",
            ]
        }
    }

    var keychainAccount: String {
        switch self {
        case .finnhub: return KeychainKeys.byokFinnhubKey
        case .twelveData: return KeychainKeys.byokTwelveDataKey
        case .massive: return KeychainKeys.byokMassiveKey
        }
    }
}

/// 多 API 槽位配置（各数据源独立存放于本机 Keychain，自动按能力分工协作）
public struct BYOKMultiConfig: Equatable, Sendable {
    public var finnhubKey: String
    public var twelveDataKey: String
    public var massiveKey: String

    public init(finnhubKey: String = "", twelveDataKey: String = "", massiveKey: String = "") {
        self.finnhubKey = finnhubKey.trimmingCharacters(in: .whitespacesAndNewlines)
        self.twelveDataKey = twelveDataKey.trimmingCharacters(in: .whitespacesAndNewlines)
        self.massiveKey = massiveKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var hasFinnhub: Bool { !finnhubKey.isEmpty }
    public var hasTwelveData: Bool { !twelveDataKey.isEmpty }
    public var hasMassive: Bool { !massiveKey.isEmpty }
    public var hasAnyKey: Bool { hasFinnhub || hasTwelveData || hasMassive }

    public var configuredProviders: [BYOKProvider] {
        var list: [BYOKProvider] = []
        if hasFinnhub { list.append(.finnhub) }
        if hasTwelveData { list.append(.twelveData) }
        if hasMassive { list.append(.massive) }
        return list
    }

    /// K 线路由优先级：Twelve Data (800/天) -> Massive (5/分备选) -> Finnhub (仅当单配 Finnhub 付费档时尝试)
    public var chartProvidersOrdered: [(provider: BYOKProvider, apiKey: String)] {
        var list: [(BYOKProvider, String)] = []
        if hasTwelveData { list.append((.twelveData, twelveDataKey)) }
        if hasMassive { list.append((.massive, massiveKey)) }
        if list.isEmpty && hasFinnhub { list.append((.finnhub, finnhubKey)) }
        return list
    }

    public var primaryChartProvider: BYOKProvider? {
        chartProvidersOrdered.first?.provider
    }

    /// 实时报价路由优先级：Finnhub (60/分，不消耗 Twelve Data 日额度) -> Twelve Data 兜底
    public var quoteProvider: (provider: BYOKProvider, apiKey: String)? {
        if hasFinnhub { return (.finnhub, finnhubKey) }
        if hasTwelveData { return (.twelveData, twelveDataKey) }
        return nil
    }

    /// 公司新闻路由优先级：Finnhub (覆盖全、60/分) -> Massive 兜底
    public var newsProvider: (provider: BYOKProvider, apiKey: String)? {
        if hasFinnhub { return (.finnhub, finnhubKey) }
        if hasMassive { return (.massive, massiveKey) }
        return nil
    }

    public var statusSummary: String {
        switch (hasFinnhub, hasTwelveData, hasMassive) {
        case (true, true, _): return "Finnhub + Twelve Data 双核"
        case (true, false, true): return "Finnhub + Massive 双核"
        case (true, false, false): return "Finnhub（实时价/新闻/估值）"
        case (false, true, _): return "Twelve Data（K 线/实时价）"
        case (false, false, true): return "Massive（日 K 线）"
        case (false, false, false): return "未配置"
        }
    }
}

public enum ChartTimeRange: String, CaseIterable, Identifiable, Sendable {
    case oneMonth = "1M"
    case threeMonths = "3M"
    case sixMonths = "6M"
    case oneYear = "1Y"

    public var id: String { rawValue }

    public var calendarDays: Int {
        switch self {
        case .oneMonth: return 32
        case .threeMonths: return 95
        case .sixMonths: return 185
        case .oneYear: return 366
        }
    }

    public var tradingBarLimit: Int {
        switch self {
        case .oneMonth: return 22
        case .threeMonths: return 65
        case .sixMonths: return 130
        case .oneYear: return 252
        }
    }
}

public struct OHLCBar: Identifiable, Codable, Equatable, Sendable {
    public let date: String
    public let open: Double
    public let high: Double
    public let low: Double
    public let close: Double
    public let volume: Double

    public var id: String { date }
    public var isGain: Bool { close >= open }

    public init(date: String, open: Double, high: Double, low: Double, close: Double, volume: Double) {
        self.date = date
        self.open = open
        self.high = high
        self.low = low
        self.close = close
        self.volume = volume
    }
}

public struct ChartEventMarker: Identifiable, Equatable, Sendable {
    public enum Kind: String, Sendable {
        case optionSurge
        case ratingUpdate
    }

    public let id: String
    public let date: String
    public let price: Double
    public let kind: Kind
    public let label: String

    public init(id: String, date: String, price: Double, kind: Kind, label: String) {
        self.id = id
        self.date = date
        self.price = price
        self.kind = kind
        self.label = label
    }
}

// MARK: - Finnhub / Twelve Data 端侧增强模型（全部免费端点）

public struct BYOKLiveQuote: Codable, Equatable, Sendable {
    public let price: Double
    public let change: Double?
    public let changePct: Double?
    public let high: Double?
    public let low: Double?
    public let open: Double?
    public let prevClose: Double?
    public let source: String
}

public struct BYOKCompanyProfile: Codable, Equatable, Sendable {
    public let name: String?
    public let exchange: String?
    public let industry: String?
    public let ipo: String?
    public let marketCapM: Double?
    public let shareOutstandingM: Double?
    public let webUrl: String?
    public let country: String?
}

public struct BYOKKeyMetrics: Codable, Equatable, Sendable {
    public let peTTM: Double?
    public let forwardPE: Double?
    public let psTTM: Double?
    public let pbQuarterly: Double?
    public let grossMarginTTM: Double?
    public let netMarginTTM: Double?
    public let roeTTM: Double?
    public let revenueGrowthYoy: Double?
    public let epsGrowthYoy: Double?
    public let debtToEquity: Double?
    public let week52High: Double?
    public let week52Low: Double?
    public let beta: Double?
    public let dividendYield: Double?

    public var hasAnyMetric: Bool {
        [peTTM, forwardPE, psTTM, pbQuarterly, grossMarginTTM, netMarginTTM, roeTTM,
         revenueGrowthYoy, epsGrowthYoy, debtToEquity, week52High, week52Low, beta,
         dividendYield].contains { $0 != nil }
    }
}

public struct BYOKRecommendationTrend: Codable, Equatable, Sendable {
    public let period: String
    public let strongBuy: Int
    public let buy: Int
    public let hold: Int
    public let sell: Int
    public let strongSell: Int

    public var total: Int { strongBuy + buy + hold + sell + strongSell }
    public var bullishCount: Int { strongBuy + buy }
    public var bearishCount: Int { sell + strongSell }
}

public struct BYOKInsiderSentiment: Codable, Equatable, Sendable {
    public let latestPeriod: String
    public let netChangeShares: Double
    public let avgMspr: Double
    public let monthsCount: Int
}

public struct BYOKUpcomingEarnings: Codable, Equatable, Sendable {
    public let date: String
    public let hour: String?
    public let epsEstimate: Double?
    public let revenueEstimate: Double?
    public let quarter: Int?
    public let year: Int?

    public var sessionLabel: String {
        switch (hour ?? "").lowercased() {
        case "bmo": return "盘前发布"
        case "amc": return "盘后发布"
        case "dmh": return "盘中发布"
        default: return "待定"
        }
    }
}

public struct BYOKStockEnrichment: Equatable, Sendable {
    public var quote: BYOKLiveQuote?
    public var profile: BYOKCompanyProfile?
    public var metrics: BYOKKeyMetrics?
    public var recommendation: BYOKRecommendationTrend?
    public var insiderSentiment: BYOKInsiderSentiment?
    public var upcomingEarnings: BYOKUpcomingEarnings?

    var hasRangeOrConsensus: Bool {
        if let lo = metrics?.week52Low, let hi = metrics?.week52High, hi > lo { return true }
        return (recommendation?.total ?? 0) > 0
    }

    public var hasFundamentals: Bool {
        profile != nil || (metrics?.hasAnyMetric == true) || recommendation != nil || insiderSentiment != nil || upcomingEarnings != nil
    }
}

public enum BYOKChartOverlay {
    /// 将期权强异动日与外资公开目标价更新日对齐到对应交易日 K 线上（纯逻辑函数）
    public static func annotate(
        bars: [OHLCBar],
        options: [StockOptionDayDTO],
        targets: [StockTargetPriceDTO]
    ) -> [ChartEventMarker] {
        let barByDate = Dictionary(uniqueKeysWithValues: bars.map { ($0.date, $0) })
        var markers: [ChartEventMarker] = []

        for opt in options where opt.present && opt.volX >= 1.8 {
            if let bar = barByDate[opt.date] {
                markers.append(
                    ChartEventMarker(
                        id: "opt-\(opt.date)",
                        date: opt.date,
                        price: bar.high,
                        kind: .optionSurge,
                        label: String(format: "异动 %.1fx", opt.volX)
                    )
                )
            }
        }

        for tp in targets {
            if let bar = barByDate[tp.date] {
                markers.append(
                    ChartEventMarker(
                        id: "tp-\(tp.org)-\(tp.date)",
                        date: tp.date,
                        price: bar.high,
                        kind: .ratingUpdate,
                        label: "\(tp.org) \(IceFormat.currencyAmount(tp.tp, currency: tp.currency))"
                    )
                )
            }
        }

        return markers.sorted { $0.date < $1.date }
    }
}

public enum BYOKStockNewsMerger {
    /// 合并服务端默认公开催化/官方一手源与端侧 BYOK 公司媒体新闻，按规范化标题与链接去重
    public static func merge(
        official: [StockNewsItemDTO],
        byok: [StockNewsItemDTO],
        limit: Int = 10
    ) -> [StockNewsItemDTO] {
        var result: [StockNewsItemDTO] = []
        var seenHeadlines: Set<String> = []
        var seenURLs: Set<String> = []

        func appendIfUnique(_ item: StockNewsItemDTO) {
            let trimmed = item.headline.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count >= 4 else { return }
            let key = normalizeKey(trimmed)
            guard !key.isEmpty, !seenHeadlines.contains(key) else { return }
            if let url = item.url?.trimmingCharacters(in: .whitespacesAndNewlines), !url.isEmpty {
                let normURL = url.lowercased()
                if seenURLs.contains(normURL) { return }
                seenURLs.insert(normURL)
            }
            seenHeadlines.insert(key)
            result.append(item)
        }

        for item in official {
            if result.count >= limit { break }
            appendIfUnique(item)
        }
        for item in byok {
            if result.count >= limit { break }
            appendIfUnique(item)
        }
        return result
    }

    private static func normalizeKey(_ text: String) -> String {
        let scalars = text.lowercased().unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0) || (0x4E00...0x9FFF).contains($0.value)
        }
        return String(String.UnicodeScalarView(scalars.prefix(36)))
    }
}

public enum BYOKError: Error, LocalizedError, Equatable {
    case missingAPIKey
    case invalidResponse
    case providerRejected(Int)
    case emptySeries

    public var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "尚未配置个人行情 API Key"
        case .invalidResponse:
            return "行情接口返回格式异常"
        case .providerRejected(let code):
            return "个人行情接口拒绝请求 (HTTP \(code))，请检查 Key 或免费额度"
        case .emptySeries:
            return "该区间暂无可用 K 线数据"
        }
    }
}

private struct DiskCacheEnvelope<T: Codable>: Codable {
    let savedAt: Date
    let dayKey: String
    let value: T
}

/// 端侧直连多数据源 BYOK 客户端（所有 Key 仅存本机 Keychain，绝不经由我方服务器转发）
public actor BYOKMarketClient {
    public static let shared = BYOKMarketClient()

    private let session: URLSession
    private let secrets: SecretStoring
    private let cacheDirectory: URL?

    private var barMemCache: [String: (fetchedAt: Date, dayKey: String, bars: [OHLCBar])] = [:]
    private var newsMemCache: [String: (fetchedAt: Date, items: [StockNewsItemDTO])] = [:]
    private var quoteMemCache: [String: (fetchedAt: Date, quote: BYOKLiveQuote)] = [:]

    public init(
        session: URLSession = .shared,
        secrets: SecretStoring = KeychainStore.shared,
        cacheDirectory: URL? = nil
    ) {
        self.session = session
        self.secrets = secrets
        if let cacheDirectory {
            self.cacheDirectory = cacheDirectory
        } else {
            self.cacheDirectory = FileManager.default
                .urls(for: .cachesDirectory, in: .userDomainMask)
                .first?
                .appendingPathComponent("IceBriefBYOK", isDirectory: true)
        }
    }

    // MARK: - Multi-Key Configuration (with Legacy Single-Key Migration)

    public func multiConfig() -> BYOKMultiConfig {
        var fh = secrets.get(KeychainKeys.byokFinnhubKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        var td = secrets.get(KeychainKeys.byokTwelveDataKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        var ms = secrets.get(KeychainKeys.byokMassiveKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        // 平滑迁移老版本单 Key 配置
        if fh.isEmpty && td.isEmpty && ms.isEmpty,
           let legacyKey = secrets.get(KeychainKeys.byokAPIKey)?.trimmingCharacters(in: .whitespacesAndNewlines),
           !legacyKey.isEmpty {
            let legacyProvider = BYOKProvider(rawValue: secrets.get(KeychainKeys.byokProvider) ?? "") ?? .massive
            switch legacyProvider {
            case .finnhub: fh = legacyKey
            case .twelveData: td = legacyKey
            case .massive: ms = legacyKey
            }
            secrets.set(legacyKey, for: legacyProvider.keychainAccount)
        }

        return BYOKMultiConfig(finnhubKey: fh, twelveDataKey: td, massiveKey: ms)
    }

    public func saveMultiConfig(_ config: BYOKMultiConfig) {
        saveSlot(config.finnhubKey, account: KeychainKeys.byokFinnhubKey)
        saveSlot(config.twelveDataKey, account: KeychainKeys.byokTwelveDataKey)
        saveSlot(config.massiveKey, account: KeychainKeys.byokMassiveKey)
        // 清理旧单 Key，避免删空某槽后被旧 Key 复活
        secrets.remove(KeychainKeys.byokAPIKey)
        secrets.remove(KeychainKeys.byokProvider)
        clearMemoryCaches()
    }

    public func clearAllConfigs() {
        secrets.remove(KeychainKeys.byokFinnhubKey)
        secrets.remove(KeychainKeys.byokTwelveDataKey)
        secrets.remove(KeychainKeys.byokMassiveKey)
        secrets.remove(KeychainKeys.byokAPIKey)
        secrets.remove(KeychainKeys.byokProvider)
        clearMemoryCaches()
    }

    // 兼容既有单配置接口（保留给单测及老调用方）
    public func currentConfig() -> (provider: BYOKProvider, apiKey: String)? {
        let multi = multiConfig()
        if multi.hasFinnhub { return (.finnhub, multi.finnhubKey) }
        if multi.hasTwelveData { return (.twelveData, multi.twelveDataKey) }
        if multi.hasMassive { return (.massive, multi.massiveKey) }
        return nil
    }

    public func saveConfig(provider: BYOKProvider, apiKey: String) {
        var next = multiConfig()
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        switch provider {
        case .finnhub: next.finnhubKey = trimmed
        case .twelveData: next.twelveDataKey = trimmed
        case .massive: next.massiveKey = trimmed
        }
        saveMultiConfig(next)
    }

    public func clearConfig() {
        clearAllConfigs()
    }

    private func saveSlot(_ raw: String, account: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            secrets.remove(account)
        } else {
            secrets.set(trimmed, for: account)
        }
    }

    private func clearMemoryCaches() {
        barMemCache.removeAll()
        newsMemCache.removeAll()
        quoteMemCache.removeAll()
    }

    // MARK: - Daily OHLCV Bars (Twelve Data -> Massive Failover + Trading-Day Disk Cache)

    /// 拉取多年全量日线（Twelve Data 单次最多 ~6 年 1500 根；Massive 免费档安全上限 2 年），
    /// 同交易日落盘缓存，供端侧瞬切 日K / 周K / 月K / 年K 与双指缩放平移，零额外额度消耗。
    public func fetchMultiYearDailyBars(symbol: String, now: Date = Date()) async throws -> [OHLCBar] {
        try await fetchFullDailyBars(symbol: symbol, range: .oneYear, multiYear: true, now: now)
    }

    /// 拉取带技术指标预热窗口（+65 交易日）的 K 线全量序列，同交易日单次拉取缓存在本机磁盘，
    /// 切换周期零额外消耗 Twelve Data 额度，并让 MA60/MACD/BOLL/RSI/KDJ 从首根蜡烛即精准。
    public func fetchBarsWithWarmup(symbol: String, range: ChartTimeRange, now: Date = Date()) async throws -> (bars: [OHLCBar], visibleCount: Int) {
        let allBars = try await fetchFullDailyBars(symbol: symbol, range: range, multiYear: false, now: now)
        let warmup = 65
        let targetVisible = min(allBars.count, range.tradingBarLimit)
        let needed = min(allBars.count, targetVisible + warmup)
        let sliced = needed < allBars.count ? Array(allBars.suffix(needed)) : allBars
        return (sliced, targetVisible)
    }

    public func fetchBars(symbol: String, range: ChartTimeRange, now: Date = Date()) async throws -> [OHLCBar] {
        let allBars = try await fetchFullDailyBars(symbol: symbol, range: range, multiYear: false, now: now)
        if allBars.count > range.tradingBarLimit {
            return Array(allBars.suffix(range.tradingBarLimit))
        }
        return allBars
    }

    private func fetchFullDailyBars(symbol: String, range: ChartTimeRange, multiYear: Bool, now: Date) async throws -> [OHLCBar] {
        let multi = multiConfig()
        let candidates = multi.chartProvidersOrdered
        guard !candidates.isEmpty else {
            throw BYOKError.missingAPIKey
        }
        let cleanSym = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let todayKey = Self.isoDay(fromUnixSeconds: now.timeIntervalSince1970)

        var lastError: Error = BYOKError.emptySeries
        for (provider, apiKey) in candidates {
            let cacheKey = (multiYear ? "bars_multi_v3_" : "bars_full_v2_") + "\(provider.rawValue)_\(cleanSym)"

            // 1. 内存缓存命中（同交易日且 18 小时内免重复请求，切周期零消耗）
            if let hit = barMemCache[cacheKey], hit.dayKey == todayKey, now.timeIntervalSince(hit.fetchedAt) < 18 * 3600 {
                return hit.bars
            }
            // 2. 磁盘缓存命中（跨重启复用当日日 K，彻底防 429）
            if let diskBars: [OHLCBar] = readDiskCache(key: cacheKey, expectedDayKey: todayKey, maxAgeSeconds: 18 * 3600, now: now),
               !diskBars.isEmpty {
                barMemCache[cacheKey] = (now, todayKey, diskBars)
                return diskBars
            }

            do {
                let url: URL
                if multiYear {
                    url = try buildMultiYearURL(provider: provider, apiKey: apiKey, symbol: cleanSym, now: now)
                } else {
                    url = try buildURL(provider: provider, apiKey: apiKey, symbol: cleanSym, range: .oneYear, extraWarmupDays: 95, now: now)
                }
                let data = try await performGET(url: url, timeout: 16)
                let bars = try Self.parseBars(provider: provider, data: data)
                guard !bars.isEmpty else {
                    lastError = BYOKError.emptySeries
                    continue
                }
                barMemCache[cacheKey] = (now, todayKey, bars)
                writeDiskCache(bars, key: cacheKey, dayKey: todayKey, now: now)
                return bars
            } catch {
                lastError = error
                continue
            }
        }
        throw lastError
    }

    /// 批量拉取自选股实时报价（仅在已配置 Finnhub 或 Twelve Data 时生效，带 45s 缓存且限制并发数防限流）
    public func fetchBatchLiveQuotes(symbols: [String], now: Date = Date()) async -> [String: BYOKLiveQuote] {
        let multi = multiConfig()
        guard let target = multi.quoteProvider else { return [:] }
        // Finnhub 60次/分可查最多 12 只；Twelve Data 8次/分保守限 4 只避免触发分钟限流
        let maxCount = target.provider == .finnhub ? 12 : 4
        let unique = Array(NSOrderedSet(array: symbols.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }.filter { !$0.isEmpty }).array as? [String] ?? []).prefix(maxCount)

        var out: [String: BYOKLiveQuote] = [:]
        await withTaskGroup(of: (String, BYOKLiveQuote?).self) { group in
            for sym in unique {
                group.addTask {
                    let quote = try? await self.fetchLiveQuote(symbol: sym, now: now)
                    return (sym, quote)
                }
            }
            for await (sym, quote) in group {
                if let quote {
                    out[sym] = quote
                }
            }
        }
        return out
    }

    /// 即时连通性测试：用于 BYOK 配置页保存前验证用户刚申请的免费 API Key 是否有效
    public func testConnection(provider: BYOKProvider, apiKey: String) async -> (ok: Bool, message: String) {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return (false, "请先粘贴 API Key")
        }
        let encodedKey = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
        do {
            switch provider {
            case .finnhub:
                guard let url = URL(string: "https://finnhub.io/api/v1/quote?symbol=AAPL&token=\(encodedKey)") else {
                    return (false, "请求地址无效")
                }
                let data = try await performGET(url: url, timeout: 10)
                if let q = try Self.parseFinnhubQuote(data) {
                    return (true, String(format: "连通成功 · AAPL $%.2f", q.price))
                }
                return (false, "密钥无效或未返回行情，请检查 Finnhub Token")
            case .twelveData:
                guard let url = URL(string: "https://api.twelvedata.com/time_series?symbol=AAPL&interval=1day&outputsize=3&apikey=\(encodedKey)") else {
                    return (false, "请求地址无效")
                }
                let data = try await performGET(url: url, timeout: 12)
                let bars = try Self.parseBars(provider: .twelveData, data: data)
                if let last = bars.last {
                    return (true, String(format: "连通成功 · AAPL 日K最新 $%.2f", last.close))
                }
                return (false, "接口返回空序列，请核对 Twelve Data Key")
            case .massive:
                let url = try buildURL(provider: .massive, apiKey: trimmed, symbol: "AAPL", range: .oneMonth, extraWarmupDays: 0, now: Date())
                let data = try await performGET(url: url, timeout: 12)
                let bars = try Self.parseBars(provider: .massive, data: data)
                if let last = bars.last {
                    return (true, String(format: "连通成功 · AAPL 日K最新 $%.2f", last.close))
                }
                return (false, "接口未返回数据，请核对 Massive Key")
            }
        } catch let err as BYOKError {
            return (false, err.localizedDescription)
        } catch {
            return (false, "网络异常：\(error.localizedDescription)")
        }
    }

    // MARK: - Live Quote (Finnhub 优先 -> Twelve Data 兜底)

    public func fetchLiveQuote(symbol: String, now: Date = Date()) async throws -> BYOKLiveQuote? {
        let multi = multiConfig()
        guard let target = multi.quoteProvider else { return nil }
        let cleanSym = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let cacheKey = "\(target.provider.rawValue):\(cleanSym)"
        if let hit = quoteMemCache[cacheKey], now.timeIntervalSince(hit.fetchedAt) < 45 {
            return hit.quote
        }

        let encodedKey = target.apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? target.apiKey
        let encodedSym = cleanSym.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? cleanSym

        switch target.provider {
        case .finnhub:
            guard let url = URL(string: "https://finnhub.io/api/v1/quote?symbol=\(encodedSym)&token=\(encodedKey)") else {
                return nil
            }
            let data = try await performGET(url: url, timeout: 10)
            guard let quote = try Self.parseFinnhubQuote(data) else { return nil }
            quoteMemCache[cacheKey] = (now, quote)
            return quote

        case .twelveData:
            guard let url = URL(string: "https://api.twelvedata.com/quote?symbol=\(encodedSym)&apikey=\(encodedKey)") else {
                return nil
            }
            let data = try await performGET(url: url, timeout: 10)
            guard let quote = try Self.parseTwelveDataQuote(data) else { return nil }
            quoteMemCache[cacheKey] = (now, quote)
            return quote

        case .massive:
            return nil
        }
    }

    // MARK: - Company Media News (Finnhub 优先 -> Massive 兜底)

    public func fetchCompanyNews(symbol: String, days: Int = 7, now: Date = Date()) async throws -> [StockNewsItemDTO] {
        let multi = multiConfig()
        guard let target = multi.newsProvider else {
            if multi.hasAnyKey { return [] }
            throw BYOKError.missingAPIKey
        }
        let cleanSym = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let cacheKey = "\(target.provider.rawValue):news:\(cleanSym)"
        if let hit = newsMemCache[cacheKey], now.timeIntervalSince(hit.fetchedAt) < 300 {
            return hit.items
        }

        guard let url = buildNewsURL(provider: target.provider, apiKey: target.apiKey, symbol: cleanSym, days: days, now: now) else {
            return []
        }
        let data = try await performGET(url: url, timeout: 12)
        let items = try Self.parseNews(provider: target.provider, data: data)
        newsMemCache[cacheKey] = (now, items)
        return items
    }

    // MARK: - Finnhub 6-in-1 Free Stock Enrichment (独立降级 + 磁盘长缓存)

    private func fetchLiveQuoteOrNil(symbol: String, now: Date) async -> BYOKLiveQuote? {
        try? await fetchLiveQuote(symbol: symbol, now: now)
    }

    public func fetchStockEnrichment(symbol: String, now: Date = Date()) async -> BYOKStockEnrichment {
        let multi = multiConfig()
        guard multi.hasAnyKey else { return BYOKStockEnrichment() }
        let cleanSym = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

        async let quoteTask = fetchLiveQuoteOrNil(symbol: cleanSym, now: now)

        guard multi.hasFinnhub else {
            return BYOKStockEnrichment(quote: await quoteTask)
        }

        let fhKey = multi.finnhubKey
        async let profileTask = fetchFinnhubProfile(symbol: cleanSym, apiKey: fhKey, now: now)
        async let metricsTask = fetchFinnhubMetrics(symbol: cleanSym, apiKey: fhKey, now: now)
        async let recTask = fetchFinnhubRecommendation(symbol: cleanSym, apiKey: fhKey, now: now)
        async let insiderTask = fetchFinnhubInsiderSentiment(symbol: cleanSym, apiKey: fhKey, now: now)
        async let earnTask = fetchFinnhubUpcomingEarnings(symbol: cleanSym, apiKey: fhKey, now: now)

        return BYOKStockEnrichment(
            quote: await quoteTask,
            profile: await profileTask,
            metrics: await metricsTask,
            recommendation: await recTask,
            insiderSentiment: await insiderTask,
            upcomingEarnings: await earnTask
        )
    }

    private func fetchFinnhubProfile(symbol: String, apiKey: String, now: Date) async -> BYOKCompanyProfile? {
        let cacheKey = "fh_profile_\(symbol)"
        if let hit: BYOKCompanyProfile = readDiskCache(key: cacheKey, expectedDayKey: nil, maxAgeSeconds: 7 * 86400, now: now) {
            return hit
        }
        let encSym = symbol.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? symbol
        let encKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? apiKey
        guard let url = URL(string: "https://finnhub.io/api/v1/stock/profile2?symbol=\(encSym)&token=\(encKey)"),
              let data = try? await performGET(url: url, timeout: 10),
              let parsed = try? Self.parseFinnhubProfile(data) else {
            return nil
        }
        writeDiskCache(parsed, key: cacheKey, dayKey: Self.isoDay(fromUnixSeconds: now.timeIntervalSince1970), now: now)
        return parsed
    }

    private func fetchFinnhubMetrics(symbol: String, apiKey: String, now: Date) async -> BYOKKeyMetrics? {
        let cacheKey = "fh_metrics_\(symbol)"
        if let hit: BYOKKeyMetrics = readDiskCache(key: cacheKey, expectedDayKey: nil, maxAgeSeconds: 24 * 3600, now: now) {
            return hit
        }
        let encSym = symbol.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? symbol
        let encKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? apiKey
        guard let url = URL(string: "https://finnhub.io/api/v1/stock/metric?symbol=\(encSym)&metric=all&token=\(encKey)"),
              let data = try? await performGET(url: url, timeout: 10),
              let parsed = try? Self.parseFinnhubMetrics(data),
              parsed.hasAnyMetric else {
            return nil
        }
        writeDiskCache(parsed, key: cacheKey, dayKey: Self.isoDay(fromUnixSeconds: now.timeIntervalSince1970), now: now)
        return parsed
    }

    private func fetchFinnhubRecommendation(symbol: String, apiKey: String, now: Date) async -> BYOKRecommendationTrend? {
        let cacheKey = "fh_rec_\(symbol)"
        if let hit: BYOKRecommendationTrend = readDiskCache(key: cacheKey, expectedDayKey: nil, maxAgeSeconds: 24 * 3600, now: now) {
            return hit
        }
        let encSym = symbol.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? symbol
        let encKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? apiKey
        guard let url = URL(string: "https://finnhub.io/api/v1/stock/recommendation?symbol=\(encSym)&token=\(encKey)"),
              let data = try? await performGET(url: url, timeout: 10),
              let parsed = try? Self.parseFinnhubRecommendation(data) else {
            return nil
        }
        writeDiskCache(parsed, key: cacheKey, dayKey: Self.isoDay(fromUnixSeconds: now.timeIntervalSince1970), now: now)
        return parsed
    }

    private func fetchFinnhubInsiderSentiment(symbol: String, apiKey: String, now: Date) async -> BYOKInsiderSentiment? {
        let cacheKey = "fh_insider_\(symbol)"
        if let hit: BYOKInsiderSentiment = readDiskCache(key: cacheKey, expectedDayKey: nil, maxAgeSeconds: 24 * 3600, now: now) {
            return hit
        }
        let fromDate = Calendar(identifier: .gregorian).date(byAdding: .month, value: -6, to: now) ?? now
        let fromStr = Self.isoDay(fromUnixSeconds: fromDate.timeIntervalSince1970)
        let toStr = Self.isoDay(fromUnixSeconds: now.timeIntervalSince1970)
        let encSym = symbol.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? symbol
        let encKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? apiKey
        guard let url = URL(string: "https://finnhub.io/api/v1/stock/insider-sentiment?symbol=\(encSym)&from=\(fromStr)&to=\(toStr)&token=\(encKey)"),
              let data = try? await performGET(url: url, timeout: 10),
              let parsed = try? Self.parseFinnhubInsiderSentiment(data) else {
            return nil
        }
        writeDiskCache(parsed, key: cacheKey, dayKey: toStr, now: now)
        return parsed
    }

    private func fetchFinnhubUpcomingEarnings(symbol: String, apiKey: String, now: Date) async -> BYOKUpcomingEarnings? {
        let cacheKey = "fh_earn_\(symbol)"
        if let hit: BYOKUpcomingEarnings = readDiskCache(key: cacheKey, expectedDayKey: nil, maxAgeSeconds: 12 * 3600, now: now) {
            return hit
        }
        let toDate = Calendar(identifier: .gregorian).date(byAdding: .day, value: 95, to: now) ?? now
        let fromStr = Self.isoDay(fromUnixSeconds: now.timeIntervalSince1970)
        let toStr = Self.isoDay(fromUnixSeconds: toDate.timeIntervalSince1970)
        let encSym = symbol.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? symbol
        let encKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? apiKey
        guard let url = URL(string: "https://finnhub.io/api/v1/calendar/earnings?symbol=\(encSym)&from=\(fromStr)&to=\(toStr)&token=\(encKey)"),
              let data = try? await performGET(url: url, timeout: 10),
              let parsed = try? Self.parseFinnhubUpcomingEarnings(data) else {
            return nil
        }
        writeDiskCache(parsed, key: cacheKey, dayKey: fromStr, now: now)
        return parsed
    }

    // MARK: - HTTP & Disk Cache Helpers

    private func performGET(url: URL, timeout: TimeInterval) async throws -> Data {
        var req = URLRequest(url: url)
        req.timeoutInterval = timeout
        req.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw BYOKError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            throw BYOKError.providerRejected(http.statusCode)
        }
        return data
    }

    private func cacheFileURL(for key: String) -> URL? {
        guard let dir = cacheDirectory else { return nil }
        let safe = key.replacingOccurrences(of: "[^A-Za-z0-9._-]", with: "_", options: .regularExpression)
        return dir.appendingPathComponent("\(safe).json")
    }

    private func readDiskCache<T: Codable>(key: String, expectedDayKey: String?, maxAgeSeconds: TimeInterval, now: Date) -> T? {
        guard let url = cacheFileURL(for: key),
              let data = try? Data(contentsOf: url),
              let env = try? JSONDecoder().decode(DiskCacheEnvelope<T>.self, from: data) else {
            return nil
        }
        if let expectedDayKey, env.dayKey != expectedDayKey { return nil }
        let age = now.timeIntervalSince(env.savedAt)
        guard age >= 0, age <= maxAgeSeconds else { return nil }
        return env.value
    }

    private func writeDiskCache<T: Codable>(_ value: T, key: String, dayKey: String, now: Date) {
        guard let dir = cacheDirectory, let url = cacheFileURL(for: key) else { return }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let env = DiskCacheEnvelope(savedAt: now, dayKey: dayKey, value: value)
        if let data = try? JSONEncoder().encode(env) {
            try? data.write(to: url, options: .atomic)
        }
    }

    // MARK: - URL Builders

    private func buildNewsURL(provider: BYOKProvider, apiKey: String, symbol: String, days: Int, now: Date) -> URL? {
        let encodedKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? apiKey
        let encodedSym = symbol.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? symbol
        switch provider {
        case .finnhub:
            let fromDate = Calendar(identifier: .gregorian).date(byAdding: .day, value: -max(1, min(days, 14)), to: now) ?? now
            let fromStr = Self.isoDay(fromUnixSeconds: fromDate.timeIntervalSince1970)
            let toStr = Self.isoDay(fromUnixSeconds: now.timeIntervalSince1970)
            return URL(string: "https://finnhub.io/api/v1/company-news?symbol=\(encodedSym)&from=\(fromStr)&to=\(toStr)&token=\(encodedKey)")
        case .massive:
            return URL(string: "https://api.massive.com/v2/reference/news?ticker=\(encodedSym)&limit=10&sort=published_utc&order=desc&apiKey=\(encodedKey)")
        case .twelveData:
            return nil
        }
    }

    private func buildMultiYearURL(provider: BYOKProvider, apiKey: String, symbol: String, now: Date) throws -> URL {
        let encodedKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? apiKey
        let encodedSym = symbol.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? symbol
        let urlString: String
        switch provider {
        case .twelveData:
            // Twelve Data single-credit outputsize up to 1500 (~6 years of daily bars for 日K/周K/月K/年K)
            urlString = "https://api.twelvedata.com/time_series?symbol=\(encodedSym)&interval=1day&outputsize=1500&apikey=\(encodedKey)"
        case .massive:
            // Massive free tier covers 2 years; keep safely under 730 days to avoid 403
            let fromDate = Calendar(identifier: .gregorian).date(byAdding: .day, value: -720, to: now) ?? now
            let fromStr = Self.isoDay(fromUnixSeconds: fromDate.timeIntervalSince1970)
            let toStr = Self.isoDay(fromUnixSeconds: now.timeIntervalSince1970)
            urlString = "https://api.massive.com/v2/aggs/ticker/\(encodedSym)/range/1/day/\(fromStr)/\(toStr)?adjusted=true&sort=asc&limit=1000&apiKey=\(encodedKey)"
        case .finnhub:
            let fromDate = Calendar(identifier: .gregorian).date(byAdding: .day, value: -720, to: now) ?? now
            let fromSec = Int(fromDate.timeIntervalSince1970)
            let toSec = Int(now.timeIntervalSince1970)
            urlString = "https://finnhub.io/api/v1/stock/candle?symbol=\(encodedSym)&resolution=D&from=\(fromSec)&to=\(toSec)&token=\(encodedKey)"
        }
        guard let url = URL(string: urlString) else {
            throw BYOKError.invalidResponse
        }
        return url
    }

    private func buildURL(provider: BYOKProvider, apiKey: String, symbol: String, range: ChartTimeRange, extraWarmupDays: Int = 0, now: Date) throws -> URL {
        let totalCalendarDays = range.calendarDays + extraWarmupDays
        let fromDate = Calendar(identifier: .gregorian).date(byAdding: .day, value: -totalCalendarDays, to: now) ?? now
        let fromStr = Self.isoDay(fromUnixSeconds: fromDate.timeIntervalSince1970)
        let toStr = Self.isoDay(fromUnixSeconds: now.timeIntervalSince1970)
        let encodedKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? apiKey
        let encodedSym = symbol.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? symbol

        let urlString: String
        switch provider {
        case .massive:
            urlString = "https://api.massive.com/v2/aggs/ticker/\(encodedSym)/range/1/day/\(fromStr)/\(toStr)?adjusted=true&sort=asc&limit=400&apiKey=\(encodedKey)"
        case .finnhub:
            let fromSec = Int(fromDate.timeIntervalSince1970)
            let toSec = Int(now.timeIntervalSince1970)
            urlString = "https://finnhub.io/api/v1/stock/candle?symbol=\(encodedSym)&resolution=D&from=\(fromSec)&to=\(toSec)&token=\(encodedKey)"
        case .twelveData:
            let barsLimit = min(330, range.tradingBarLimit + (extraWarmupDays > 0 ? 65 : 0))
            urlString = "https://api.twelvedata.com/time_series?symbol=\(encodedSym)&interval=1day&outputsize=\(barsLimit)&apikey=\(encodedKey)"
        }
        guard let url = URL(string: urlString) else {
            throw BYOKError.invalidResponse
        }
        return url
    }

    // MARK: - Parsers (Bars / Quote / Finnhub Fundamentals / News)

    public static func parseBars(provider: BYOKProvider, data: Data) throws -> [OHLCBar] {
        switch provider {
        case .massive:
            return try parseMassive(data)
        case .finnhub:
            return try parseFinnhub(data)
        case .twelveData:
            return try parseTwelveData(data)
        }
    }

    private static func isoDay(fromUnixSeconds sec: TimeInterval) -> String {
        let fmt = DateFormatter()
        fmt.calendar = Calendar(identifier: .gregorian)
        fmt.timeZone = TimeZone(secondsFromGMT: 0)
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt.string(from: Date(timeIntervalSince1970: sec))
    }

    private static func parseMassive(_ data: Data) throws -> [OHLCBar] {
        struct Bar: Decodable { let t: Double; let o: Double; let h: Double; let l: Double; let c: Double; let v: Double? }
        struct Resp: Decodable { let results: [Bar]? }
        let decoded = try JSONDecoder().decode(Resp.self, from: data)
        return (decoded.results ?? [])
            .map { OHLCBar(date: isoDay(fromUnixSeconds: $0.t / 1000.0), open: $0.o, high: $0.h, low: $0.l, close: $0.c, volume: $0.v ?? 0) }
            .sorted { $0.date < $1.date }
    }

    private static func parseFinnhub(_ data: Data) throws -> [OHLCBar] {
        struct Resp: Decodable {
            let s: String?
            let t: [Double]?
            let o: [Double]?
            let h: [Double]?
            let l: [Double]?
            let c: [Double]?
            let v: [Double]?
        }
        let d = try JSONDecoder().decode(Resp.self, from: data)
        guard d.s == "ok", let ts = d.t, let os = d.o, let hs = d.h, let ls = d.l, let cs = d.c else {
            return []
        }
        let count = min(ts.count, os.count, hs.count, ls.count, cs.count)
        let vs = d.v ?? []
        var out: [OHLCBar] = []
        out.reserveCapacity(count)
        for i in 0..<count {
            out.append(OHLCBar(
                date: isoDay(fromUnixSeconds: ts[i]),
                open: os[i],
                high: hs[i],
                low: ls[i],
                close: cs[i],
                volume: i < vs.count ? vs[i] : 0
            ))
        }
        return out.sorted { $0.date < $1.date }
    }

    private static func parseTwelveData(_ data: Data) throws -> [OHLCBar] {
        struct Row: Decodable {
            let datetime: String
            let open: String
            let high: String
            let low: String
            let close: String
            let volume: String?
        }
        struct Resp: Decodable {
            let status: String?
            let code: Int?
            let values: [Row]?
        }
        let decoded = try JSONDecoder().decode(Resp.self, from: data)
        if decoded.status == "error", let code = decoded.code {
            throw BYOKError.providerRejected(code)
        }
        return (decoded.values ?? []).compactMap { row in
            guard let o = Double(row.open),
                  let h = Double(row.high),
                  let l = Double(row.low),
                  let c = Double(row.close) else { return nil }
            let day = String(row.datetime.prefix(10))
            return OHLCBar(date: day, open: o, high: h, low: l, close: c, volume: Double(row.volume ?? "") ?? 0)
        }
        .sorted { $0.date < $1.date }
    }

    public static func parseFinnhubQuote(_ data: Data) throws -> BYOKLiveQuote? {
        struct Resp: Decodable {
            let c: Double?
            let d: Double?
            let dp: Double?
            let h: Double?
            let l: Double?
            let o: Double?
            let pc: Double?
        }
        let r = try JSONDecoder().decode(Resp.self, from: data)
        guard let price = r.c, price > 0 else { return nil }
        return BYOKLiveQuote(
            price: price,
            change: r.d,
            changePct: r.dp,
            high: r.h,
            low: r.l,
            open: r.o,
            prevClose: r.pc,
            source: "Finnhub 实时"
        )
    }

    public static func parseTwelveDataQuote(_ data: Data) throws -> BYOKLiveQuote? {
        struct Resp: Decodable {
            let close: String?
            let change: String?
            let percent_change: String?
            let high: String?
            let low: String?
            let open: String?
            let previous_close: String?
        }
        let r = try JSONDecoder().decode(Resp.self, from: data)
        guard let rawClose = r.close, let price = Double(rawClose), price > 0 else { return nil }
        return BYOKLiveQuote(
            price: price,
            change: r.change.flatMap(Double.init),
            changePct: r.percent_change.flatMap(Double.init),
            high: r.high.flatMap(Double.init),
            low: r.low.flatMap(Double.init),
            open: r.open.flatMap(Double.init),
            prevClose: r.previous_close.flatMap(Double.init),
            source: "Twelve Data 实时"
        )
    }

    public static func parseFinnhubProfile(_ data: Data) throws -> BYOKCompanyProfile? {
        struct Resp: Decodable {
            let name: String?
            let exchange: String?
            let finnhubIndustry: String?
            let ipo: String?
            let marketCapitalization: Double?
            let shareOutstanding: Double?
            let weburl: String?
            let country: String?
        }
        let r = try JSONDecoder().decode(Resp.self, from: data)
        guard (r.name != nil && !(r.name ?? "").isEmpty) || r.marketCapitalization != nil else { return nil }
        return BYOKCompanyProfile(
            name: r.name,
            exchange: r.exchange,
            industry: r.finnhubIndustry,
            ipo: r.ipo,
            marketCapM: r.marketCapitalization,
            shareOutstandingM: r.shareOutstanding,
            webUrl: safeHTTPSURL(r.weburl),
            country: r.country
        )
    }

    public static func parseFinnhubMetrics(_ data: Data) throws -> BYOKKeyMetrics? {
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let m = obj["metric"] as? [String: Any] else {
            return nil
        }
        func num(_ keys: String...) -> Double? {
            for k in keys {
                if let v = m[k] as? Double, v.isFinite { return v }
                if let v = m[k] as? NSNumber {
                    let d = v.doubleValue
                    if d.isFinite { return d }
                }
            }
            return nil
        }
        let res = BYOKKeyMetrics(
            peTTM: num("peTTM", "peBasicExclExtraTTM"),
            forwardPE: num("forwardPE"),
            psTTM: num("psTTM"),
            pbQuarterly: num("pbQuarterly", "pbAnnual"),
            grossMarginTTM: num("grossMarginTTM"),
            netMarginTTM: num("netProfitMarginTTM"),
            roeTTM: num("roeTTM"),
            revenueGrowthYoy: num("revenueGrowthTTMYoy", "revenueGrowthQuarterlyYoy"),
            epsGrowthYoy: num("epsGrowthTTMYoy", "epsGrowthQuarterlyYoy"),
            debtToEquity: num("totalDebt/totalEquityQuarterly", "totalDebt/totalEquityAnnual"),
            week52High: num("52WeekHigh"),
            week52Low: num("52WeekLow"),
            beta: num("beta"),
            dividendYield: num("dividendYieldIndicatedAnnual")
        )
        return res.hasAnyMetric ? res : nil
    }

    public static func parseFinnhubRecommendation(_ data: Data) throws -> BYOKRecommendationTrend? {
        struct Row: Decodable {
            let period: String
            let strongBuy: Int
            let buy: Int
            let hold: Int
            let sell: Int
            let strongSell: Int
        }
        let rows = try JSONDecoder().decode([Row].self, from: data)
        guard let latest = rows.sorted(by: { $0.period > $1.period }).first else { return nil }
        let trend = BYOKRecommendationTrend(
            period: latest.period,
            strongBuy: latest.strongBuy,
            buy: latest.buy,
            hold: latest.hold,
            sell: latest.sell,
            strongSell: latest.strongSell
        )
        return trend.total > 0 ? trend : nil
    }

    public static func parseFinnhubInsiderSentiment(_ data: Data) throws -> BYOKInsiderSentiment? {
        struct Row: Decodable {
            let year: Int
            let month: Int
            let change: Double
            let mspr: Double
        }
        struct Resp: Decodable { let data: [Row]? }
        let decoded = try JSONDecoder().decode(Resp.self, from: data)
        let rows = (decoded.data ?? []).sorted { ($0.year, $0.month) < ($1.year, $1.month) }
        guard !rows.isEmpty else { return nil }
        let recent = Array(rows.suffix(6))
        let netChange = recent.reduce(0.0) { $0 + $1.change }
        let avgMspr = recent.reduce(0.0) { $0 + $1.mspr } / Double(recent.count)
        let last = recent.last!
        let period = String(format: "%04d-%02d", last.year, last.month)
        return BYOKInsiderSentiment(
            latestPeriod: period,
            netChangeShares: netChange,
            avgMspr: avgMspr,
            monthsCount: recent.count
        )
    }

    public static func parseFinnhubUpcomingEarnings(_ data: Data) throws -> BYOKUpcomingEarnings? {
        struct Row: Decodable {
            let date: String
            let hour: String?
            let epsEstimate: Double?
            let revenueEstimate: Double?
            let quarter: Int?
            let year: Int?
        }
        struct Resp: Decodable { let earningsCalendar: [Row]? }
        let decoded = try JSONDecoder().decode(Resp.self, from: data)
        guard let next = (decoded.earningsCalendar ?? []).sorted(by: { $0.date < $1.date }).first else {
            return nil
        }
        return BYOKUpcomingEarnings(
            date: next.date,
            hour: next.hour,
            epsEstimate: next.epsEstimate,
            revenueEstimate: next.revenueEstimate,
            quarter: next.quarter,
            year: next.year
        )
    }

    // MARK: - BYOK Company News Parsers (Finnhub / Massive)

    private static let trustedNewsPublishers: Set<String> = [
        "reuters", "bloomberg", "cnbc", "wsj", "wall street journal", "barron's", "barrons",
        "financial times", "ft", "marketwatch", "yahoo", "seekingalpha", "seeking alpha",
        "techcrunch", "the information", "associated press", "ap", "dow jones", "benzinga",
        "globe newswire", "globenewswire", "business wire", "pr newswire",
    ]

    public static func parseNews(provider: BYOKProvider, data: Data) throws -> [StockNewsItemDTO] {
        switch provider {
        case .finnhub:
            return try parseFinnhubNews(data)
        case .massive:
            return try parseMassiveNews(data)
        case .twelveData:
            return []
        }
    }

    private static func safeHTTPSURL(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), url.scheme?.lowercased() == "https" else { return nil }
        return trimmed
    }

    private static func shortMonthDay(from date: Date) -> String {
        let fmt = DateFormatter()
        fmt.calendar = Calendar(identifier: .gregorian)
        fmt.timeZone = TimeZone(secondsFromGMT: 0)
        fmt.dateFormat = "MM-dd"
        return fmt.string(from: date)
    }

    private static func isoTimestamp(from date: Date) -> String {
        let fmt = ISO8601DateFormatter()
        fmt.formatOptions = [.withInternetDateTime]
        return fmt.string(from: date)
    }

    private static func parseFinnhubNews(_ data: Data) throws -> [StockNewsItemDTO] {
        struct Row: Decodable {
            let id: Int?
            let headline: String?
            let summary: String?
            let source: String?
            let datetime: Double?
            let url: String?
        }
        let rows = try JSONDecoder().decode([Row].self, from: data)
        let sorted = rows
            .filter { ($0.headline ?? "").trimmingCharacters(in: .whitespacesAndNewlines).count >= 6 }
            .sorted { a, b in
                let aTrust = trustedNewsPublishers.contains((a.source ?? "").lowercased()) ? 1 : 0
                let bTrust = trustedNewsPublishers.contains((b.source ?? "").lowercased()) ? 1 : 0
                if aTrust != bTrust { return aTrust > bTrust }
                return (a.datetime ?? 0) > (b.datetime ?? 0)
            }

        var out: [StockNewsItemDTO] = []
        var seen: Set<String> = []
        for (idx, r) in sorted.enumerated() {
            if out.count >= 8 { break }
            let head = (r.headline ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let dedupe = head.lowercased()
            if seen.contains(dedupe) { continue }
            seen.insert(dedupe)
            let tsDate = (r.datetime ?? 0) > 0 ? Date(timeIntervalSince1970: r.datetime ?? 0) : nil
            out.append(
                StockNewsItemDTO(
                    id: "byok-fh-\(r.id.map(String.init) ?? "\(idx)")",
                    headline: String(head.prefix(180)),
                    headlineZh: nil,
                    summary: String((r.summary ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(220)),
                    summaryZh: nil,
                    lang: "en",
                    source: String((r.source ?? "Finnhub").prefix(32)),
                    publishedAt: tsDate.map(isoTimestamp(from:)) ?? "",
                    timeLabel: tsDate.map(shortMonthDay(from:)) ?? "",
                    tag: "BYOK 媒体",
                    url: safeHTTPSURL(r.url)
                )
            )
        }
        return out
    }

    private static func parseMassiveNews(_ data: Data) throws -> [StockNewsItemDTO] {
        struct Publisher: Decodable { let name: String? }
        struct Row: Decodable {
            let id: String?
            let title: String?
            let description: String?
            let publisher: Publisher?
            let publishedUtc: String?
            let articleUrl: String?

            enum CodingKeys: String, CodingKey {
                case id, title, description, publisher
                case publishedUtc = "published_utc"
                case articleUrl = "article_url"
            }
        }
        struct Resp: Decodable { let results: [Row]? }
        let decoded = try JSONDecoder().decode(Resp.self, from: data)
        var out: [StockNewsItemDTO] = []
        var seen: Set<String> = []
        let isoParser = ISO8601DateFormatter()

        for (idx, r) in (decoded.results ?? []).enumerated() {
            if out.count >= 8 { break }
            let head = (r.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard head.count >= 6 else { continue }
            let dedupe = head.lowercased()
            if seen.contains(dedupe) { continue }
            seen.insert(dedupe)
            let pub = r.publishedUtc ?? ""
            let timeLabel: String = {
                if let dt = isoParser.date(from: pub) { return shortMonthDay(from: dt) }
                return pub.count >= 10 ? String(pub.dropFirst(5).prefix(5)) : ""
            }()
            out.append(
                StockNewsItemDTO(
                    id: "byok-ms-\(r.id ?? "\(idx)")",
                    headline: String(head.prefix(180)),
                    headlineZh: nil,
                    summary: String((r.description ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(220)),
                    summaryZh: nil,
                    lang: "en",
                    source: String((r.publisher?.name ?? "Massive").prefix(32)),
                    publishedAt: pub,
                    timeLabel: timeLabel,
                    tag: "BYOK 媒体",
                    url: safeHTTPSURL(r.articleUrl)
                )
            )
        }
        return out
    }
}
