import Foundation

public enum BYOKProvider: String, CaseIterable, Identifiable, Codable, Sendable {
    case massive
    case finnhub
    case twelveData = "twelvedata"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .massive: return "Massive (Polygon)"
        case .finnhub: return "Finnhub"
        case .twelveData: return "Twelve Data"
        }
    }

    public var placeholderHint: String {
        switch self {
        case .massive: return "填入个人 Massive / Polygon API Key"
        case .finnhub: return "填入个人 Finnhub Token"
        case .twelveData: return "填入个人 Twelve Data API Key"
        }
    }

    public var supportsCompanyNews: Bool {
        switch self {
        case .massive, .finnhub: return true
        case .twelveData: return false
        }
    }

    public var capabilityHint: String {
        switch self {
        case .massive: return "免费档支持日 K 线 + 端侧公司新闻（推荐）"
        case .finnhub: return "免费档支持端侧公司媒体新闻（历史 K 线需付费档）"
        case .twelveData: return "免费档支持日 K 线（不含新闻接口）"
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

public struct OHLCBar: Identifiable, Equatable, Sendable {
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

/// 端侧直连个人行情商客户端（Key 仅存本机 Keychain，绝不经由我方服务器转发）
public actor BYOKMarketClient {
    public static let shared = BYOKMarketClient()

    private let session: URLSession
    private let secrets: SecretStoring
    private var memoryCache: [String: (fetchedAt: Date, bars: [OHLCBar])] = [:]
    private var newsCache: [String: (fetchedAt: Date, items: [StockNewsItemDTO])] = [:]

    public init(session: URLSession = .shared, secrets: SecretStoring = KeychainStore.shared) {
        self.session = session
        self.secrets = secrets
    }

    public func currentConfig() -> (provider: BYOKProvider, apiKey: String)? {
        guard let key = secrets.get(KeychainKeys.byokAPIKey)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !key.isEmpty else {
            return nil
        }
        let rawProvider = secrets.get(KeychainKeys.byokProvider) ?? BYOKProvider.massive.rawValue
        let provider = BYOKProvider(rawValue: rawProvider) ?? .massive
        return (provider, key)
    }

    public func saveConfig(provider: BYOKProvider, apiKey: String) {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        secrets.set(provider.rawValue, for: KeychainKeys.byokProvider)
        if trimmed.isEmpty {
            secrets.remove(KeychainKeys.byokAPIKey)
        } else {
            secrets.set(trimmed, for: KeychainKeys.byokAPIKey)
        }
        memoryCache.removeAll()
        newsCache.removeAll()
    }

    public func clearConfig() {
        secrets.remove(KeychainKeys.byokAPIKey)
        secrets.remove(KeychainKeys.byokProvider)
        memoryCache.removeAll()
        newsCache.removeAll()
    }

    public func fetchBars(symbol: String, range: ChartTimeRange, now: Date = Date()) async throws -> [OHLCBar] {
        guard let cfg = currentConfig() else {
            throw BYOKError.missingAPIKey
        }
        let cleanSym = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let cacheKey = "\(cfg.provider.rawValue):\(cleanSym):\(range.rawValue)"
        if let hit = memoryCache[cacheKey], now.timeIntervalSince(hit.fetchedAt) < 300 {
            return hit.bars
        }

        let url = try buildURL(provider: cfg.provider, apiKey: cfg.apiKey, symbol: cleanSym, range: range, now: now)
        var req = URLRequest(url: url)
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw BYOKError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            throw BYOKError.providerRejected(http.statusCode)
        }

        let bars = try Self.parseBars(provider: cfg.provider, data: data)
        guard !bars.isEmpty else { throw BYOKError.emptySeries }
        memoryCache[cacheKey] = (now, bars)
        return bars
    }

    /// 端侧直连拉取个股媒体新闻（Finnhub / Massive 免费档均可用；Twelve Data 温和返回空数组）
    public func fetchCompanyNews(symbol: String, days: Int = 7, now: Date = Date()) async throws -> [StockNewsItemDTO] {
        guard let cfg = currentConfig() else {
            throw BYOKError.missingAPIKey
        }
        guard cfg.provider.supportsCompanyNews else {
            return []
        }
        let cleanSym = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let cacheKey = "\(cfg.provider.rawValue):news:\(cleanSym)"
        if let hit = newsCache[cacheKey], now.timeIntervalSince(hit.fetchedAt) < 300 {
            return hit.items
        }

        guard let url = buildNewsURL(provider: cfg.provider, apiKey: cfg.apiKey, symbol: cleanSym, days: days, now: now) else {
            return []
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 12
        req.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw BYOKError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            throw BYOKError.providerRejected(http.statusCode)
        }

        let items = try Self.parseNews(provider: cfg.provider, data: data)
        newsCache[cacheKey] = (now, items)
        return items
    }

    private func buildNewsURL(provider: BYOKProvider, apiKey: String, symbol: String, days: Int, now: Date) -> URL? {
        let encodedKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? apiKey
        let encodedSym = symbol.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? symbol
        switch provider {
        case .finnhub:
            let fromDate = Calendar(identifier: .gregorian).date(byAdding: .day, value: -max(1, min(days, 14)), to: now) ?? now
            let fmt = DateFormatter()
            fmt.calendar = Calendar(identifier: .gregorian)
            fmt.timeZone = TimeZone(secondsFromGMT: 0)
            fmt.dateFormat = "yyyy-MM-dd"
            let fromStr = fmt.string(from: fromDate)
            let toStr = fmt.string(from: now)
            return URL(string: "https://finnhub.io/api/v1/company-news?symbol=\(encodedSym)&from=\(fromStr)&to=\(toStr)&token=\(encodedKey)")
        case .massive:
            return URL(string: "https://api.massive.com/v2/reference/news?ticker=\(encodedSym)&limit=10&sort=published_utc&order=desc&apiKey=\(encodedKey)")
        case .twelveData:
            return nil
        }
    }

    private func buildURL(provider: BYOKProvider, apiKey: String, symbol: String, range: ChartTimeRange, now: Date) throws -> URL {
        let fromDate = Calendar(identifier: .gregorian).date(byAdding: .day, value: -range.calendarDays, to: now) ?? now
        let fmt = DateFormatter()
        fmt.calendar = Calendar(identifier: .gregorian)
        fmt.timeZone = TimeZone(secondsFromGMT: 0)
        fmt.dateFormat = "yyyy-MM-dd"
        let fromStr = fmt.string(from: fromDate)
        let toStr = fmt.string(from: now)
        let encodedKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? apiKey
        let encodedSym = symbol.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? symbol

        let urlString: String
        switch provider {
        case .massive:
            urlString = "https://api.massive.com/v2/aggs/ticker/\(encodedSym)/range/1/day/\(fromStr)/\(toStr)?adjusted=true&sort=asc&limit=365&apiKey=\(encodedKey)"
        case .finnhub:
            let fromSec = Int(fromDate.timeIntervalSince1970)
            let toSec = Int(now.timeIntervalSince1970)
            urlString = "https://finnhub.io/api/v1/stock/candle?symbol=\(encodedSym)&resolution=D&from=\(fromSec)&to=\(toSec)&token=\(encodedKey)"
        case .twelveData:
            urlString = "https://api.twelvedata.com/time_series?symbol=\(encodedSym)&interval=1day&outputsize=\(range.tradingBarLimit)&apikey=\(encodedKey)"
        }
        guard let url = URL(string: urlString) else {
            throw BYOKError.invalidResponse
        }
        return url
    }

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
        struct Resp: Decodable { let values: [Row]? }
        let decoded = try JSONDecoder().decode(Resp.self, from: data)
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
