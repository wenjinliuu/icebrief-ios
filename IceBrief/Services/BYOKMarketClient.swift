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
    }

    public func clearConfig() {
        secrets.remove(KeychainKeys.byokAPIKey)
        secrets.remove(KeychainKeys.byokProvider)
        memoryCache.removeAll()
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
}
