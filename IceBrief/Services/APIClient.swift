import CryptoKit
import Foundation

public enum APIError: Error, LocalizedError, Equatable {
    case invalidURL
    case offline
    case httpStatus(Int, String?)
    case decodingFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "请求地址格式无效"
        case .offline:
            return "网络暂不可用，请检查连接后重试"
        case .httpStatus(let code, let message):
            if let message, !message.isEmpty {
                return "\(message) (HTTP \(code))"
            }
            return "服务返回异常状态 (HTTP \(code))"
        case .decodingFailed(let detail):
            return "数据解析失败：\(detail)"
        }
    }
}

public struct CachedResponse<T: Sendable>: Sendable {
    public let value: T
    public let isStale: Bool
    public let etag: String?
    public let cachedAt: Date

    public init(value: T, isStale: Bool, etag: String?, cachedAt: Date) {
        self.value = value
        self.isStale = isStale
        self.etag = etag
        self.cachedAt = cachedAt
    }
}

private struct DiskCacheRecord: Codable {
    let etag: String?
    let cachedAt: Date
    let data: Data
}

private struct APIErrorBody: Codable {
    let error: String?
}

private struct AnyCodingKey: CodingKey {
    var stringValue: String
    var intValue: Int?

    init(stringValue: String) {
        self.stringValue = stringValue
        self.intValue = nil
    }

    init?(intValue: Int) {
        self.stringValue = "\(intValue)"
        self.intValue = intValue
    }
}

public actor APIClient {
    public static let shared = APIClient()

    /// 安全的 snake_case → camelCase 转换（规避 Foundation `.convertFromSnakeCase` 把 `30d`/`90d`/`24h`/`2s10s` 错误大写为 `30D`/`90D`/`24H`/`2S10S`）
    public static func camelCaseKey(fromSnakeCase raw: String) -> String {
        guard raw.contains("_") else { return raw }
        let parts = raw.split(separator: "_", omittingEmptySubsequences: false)
        guard let first = parts.first else { return raw }
        var result = String(first)
        for part in parts.dropFirst() {
            guard let head = part.first else { continue }
            result.append(head.uppercased())
            result.append(contentsOf: part.dropFirst())
        }
        return result
    }

    private let baseURL: URL
    private let session: URLSession
    private let cacheDirectory: URL
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    private var bearerTokenProvider: (@Sendable () async -> String?)?
    private var transactionJWSProvider: (@Sendable () async -> String?)?

    public init(
        baseURL: URL = AppConfig.apiBaseURL,
        session: URLSession = .shared,
        cacheDirectory: URL? = nil
    ) {
        self.baseURL = baseURL
        self.session = session
        if let cacheDirectory {
            self.cacheDirectory = cacheDirectory
        } else {
            let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.cacheDirectory = base.appendingPathComponent("IceBriefAPICache", isDirectory: true)
        }
        let dec = JSONDecoder()
        dec.keyDecodingStrategy = .custom { codingPath in
            let raw = codingPath.last?.stringValue ?? ""
            return AnyCodingKey(stringValue: APIClient.camelCaseKey(fromSnakeCase: raw))
        }
        self.decoder = dec

        let enc = JSONEncoder()
        enc.keyEncodingStrategy = .convertToSnakeCase
        self.encoder = enc
    }

    public func configureAuth(
        bearerToken: (@Sendable () async -> String?)?,
        transactionJWS: (@Sendable () async -> String?)? = nil
    ) {
        self.bearerTokenProvider = bearerToken
        self.transactionJWSProvider = transactionJWS
    }

    // MARK: - Instant Disk Cache Reads (Stale-While-Revalidate 秒开)

    public func cachedToday(watch: [String] = [], segments: [String] = []) -> TodayResponseDTO? {
        cachedValue(for: "today", queryItems: todayQueryItems(watch: watch, segments: segments))
    }

    private func todayQueryItems(watch: [String], segments: [String]) -> [URLQueryItem] {
        var queryItems: [URLQueryItem] = []
        let cleaned = watch.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }.filter { !$0.isEmpty }
        if !cleaned.isEmpty {
            queryItems.append(URLQueryItem(name: "watch", value: cleaned.joined(separator: ",")))
        }
        let cleanedSegs = segments.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        if !cleanedSegs.isEmpty {
            queryItems.append(URLQueryItem(name: "segments", value: cleanedSegs.joined(separator: ",")))
        }
        return queryItems
    }

    public func cachedIceLab() -> IceLabResponseDTO? {
        cachedValue(for: "ice-lab")
    }

    public func cachedExplore() -> ExploreResponseDTO? {
        cachedValue(for: "explore")
    }

    public func cachedStock(symbol: String) -> StockHubResponseDTO? {
        let encoded = symbol.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? symbol
        return cachedValue(for: "stock/\(encoded)")
    }

    public func cachedCrossAssetDetail(key: String, range: String = "3m") -> CrossAssetDetailResponseDTO? {
        let encoded = key.uppercased().addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? key.uppercased()
        return cachedValue(for: "cross-asset/\(encoded)", queryItems: [URLQueryItem(name: "range", value: range)])
    }

    public func cachedDigests(category: String = "all") -> DigestListResponseDTO? {
        let items = category == "all" ? [] : [URLQueryItem(name: "category", value: category)]
        return cachedValue(for: "digests", queryItems: items)
    }

    public func cachedReports() -> DailyReportsResponseDTO? {
        cachedValue(for: "reports")
    }

    public func cachedFlashes(
        watch: [String] = [],
        segments: [String] = [],
        tier: String = "all",
        scope: String = "all",
        onlyWatch: Bool = false,
        limit: Int = 30
    ) -> FlashesResponseDTO? {
        cachedValue(for: "flashes", queryItems: flashQueryItems(watch: watch, segments: segments, tier: tier, scope: scope, onlyWatch: onlyWatch, limit: limit))
    }

    private func flashQueryItems(
        watch: [String],
        segments: [String],
        tier: String,
        scope: String,
        onlyWatch: Bool,
        limit: Int
    ) -> [URLQueryItem] {
        var items: [URLQueryItem] = []
        let cleaned = watch.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }.filter { !$0.isEmpty }
        if !cleaned.isEmpty {
            items.append(URLQueryItem(name: "watch", value: cleaned.joined(separator: ",")))
        }
        let cleanedSegs = segments.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        if !cleanedSegs.isEmpty {
            items.append(URLQueryItem(name: "segments", value: cleanedSegs.joined(separator: ",")))
        }
        if tier != "all" && !tier.isEmpty {
            items.append(URLQueryItem(name: "tier", value: tier))
        }
        if scope != "all" && !scope.isEmpty {
            items.append(URLQueryItem(name: "scope", value: scope))
        }
        if onlyWatch {
            items.append(URLQueryItem(name: "only_watch", value: "1"))
        }
        if limit != 30 {
            items.append(URLQueryItem(name: "limit", value: "\(limit)"))
        }
        return items
    }

    private func cachedValue<T: Decodable>(for path: String, queryItems: [URLQueryItem] = []) -> T? {
        guard let url = try? buildURL(path: path, queryItems: queryItems),
              let record = readDiskCache(forKey: url.absoluteString) else {
            return nil
        }
        return try? decode(T.self, from: record.data)
    }

    // MARK: - Typed Endpoint Methods

    public func fetchToday(watch: [String] = [], segments: [String] = [], forceRefresh: Bool = false) async throws -> CachedResponse<TodayResponseDTO> {
        return try await get("today", queryItems: todayQueryItems(watch: watch, segments: segments), forceRefresh: forceRefresh)
    }

    public func fetchIceLab(forceRefresh: Bool = false) async throws -> CachedResponse<IceLabResponseDTO> {
        try await get("ice-lab", forceRefresh: forceRefresh)
    }

    public func fetchExplore(forceRefresh: Bool = false) async throws -> CachedResponse<ExploreResponseDTO> {
        try await get("explore", forceRefresh: forceRefresh)
    }

    public func fetchStock(symbol: String, forceRefresh: Bool = false) async throws -> CachedResponse<StockHubResponseDTO> {
        let encoded = symbol.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? symbol
        return try await get("stock/\(encoded)", forceRefresh: forceRefresh)
    }

    public func fetchCrossAssetDetail(key: String, range: String = "3m", forceRefresh: Bool = false) async throws -> CachedResponse<CrossAssetDetailResponseDTO> {
        let encoded = key.uppercased().addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? key.uppercased()
        return try await get(
            "cross-asset/\(encoded)",
            queryItems: [URLQueryItem(name: "range", value: range)],
            forceRefresh: forceRefresh
        )
    }

    public func search(query: String) async throws -> SearchResponseDTO {
        let response: CachedResponse<SearchResponseDTO> = try await get(
            "search",
            queryItems: [URLQueryItem(name: "q", value: query)],
            forceRefresh: true,
            useDiskCache: false
        )
        return response.value
    }

    public func fetchDigests(category: String = "all", forceRefresh: Bool = false) async throws -> CachedResponse<DigestListResponseDTO> {
        let items = category == "all" ? [] : [URLQueryItem(name: "category", value: category)]
        return try await get("digests", queryItems: items, forceRefresh: forceRefresh)
    }

    public func fetchDigestDetail(slug: String, forceRefresh: Bool = false) async throws -> CachedResponse<DigestDetailResponseDTO> {
        let encoded = slug.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? slug
        return try await get("digests/\(encoded)", forceRefresh: forceRefresh)
    }

    public func fetchReports(forceRefresh: Bool = false) async throws -> CachedResponse<DailyReportsResponseDTO> {
        try await get("reports", forceRefresh: forceRefresh)
    }

    public func fetchFlashes(
        watch: [String] = [],
        segments: [String] = [],
        tier: String = "all",
        scope: String = "all",
        onlyWatch: Bool = false,
        limit: Int = 30,
        forceRefresh: Bool = false
    ) async throws -> CachedResponse<FlashesResponseDTO> {
        let items = flashQueryItems(watch: watch, segments: segments, tier: tier, scope: scope, onlyWatch: onlyWatch, limit: limit)
        return try await get("flashes", queryItems: items, forceRefresh: forceRefresh)
    }

    public func translateTexts(_ texts: [String]) async throws -> [String: String] {
        struct Req: Encodable { let texts: [String] }
        struct Res: Decodable { let ok: Bool; let translations: [String: String] }
        let res: Res = try await sendJSON(method: "POST", path: "translate", body: Req(texts: texts))
        return res.translations
    }

    public func authenticate(
        provider: String,
        idToken: String,
        nickname: String? = nil,
        mergeWatchlist: [String]? = nil,
        mergeBookmarks: [String]? = nil,
        mergeFollowedSegments: [String]? = nil
    ) async throws -> AuthSessionResponseDTO {
        struct MergeStateBody: Encodable {
            let watchlist: [String]
            let bookmarks: [String]
            let followedSegments: [String]
        }
        struct RequestBody: Encodable {
            let provider: String
            let idToken: String
            let nickname: String?
            let mergeState: MergeStateBody?
        }
        let merge: MergeStateBody? = (mergeWatchlist != nil || mergeBookmarks != nil || mergeFollowedSegments != nil)
            ? MergeStateBody(
                watchlist: mergeWatchlist ?? [],
                bookmarks: mergeBookmarks ?? [],
                followedSegments: mergeFollowedSegments ?? []
            )
            : nil
        return try await sendJSON(
            method: "POST",
            path: "auth/session",
            body: RequestBody(provider: provider, idToken: idToken, nickname: nickname, mergeState: merge)
        )
    }

    public func refreshSession(refreshToken: String) async throws -> AuthSessionResponseDTO {
        struct Body: Encodable {
            let grantType: String
            let refreshToken: String
        }
        return try await sendJSON(
            method: "POST",
            path: "auth/session",
            body: Body(grantType: "refresh_token", refreshToken: refreshToken)
        )
    }

    public func fetchUserState() async throws -> UserStateResponseDTO {
        let res: CachedResponse<UserStateResponseDTO> = try await get("user/state", forceRefresh: true, useDiskCache: false)
        return res.value
    }

    public func saveUserState(
        watchlist: [String],
        bookmarks: [String],
        followedSegments: [String] = [],
        pushRules: PushRulesDTO,
        merge: Bool = false
    ) async throws -> UserStateResponseDTO {
        struct Body: Encodable {
            let watchlist: [String]
            let bookmarks: [String]
            let followedSegments: [String]
            let pushRules: PushRulesDTO
            let merge: Bool
        }
        return try await sendJSON(
            method: "PUT",
            path: "user/state",
            body: Body(
                watchlist: watchlist,
                bookmarks: bookmarks,
                followedSegments: followedSegments,
                pushRules: pushRules,
                merge: merge
            )
        )
    }

    public func deleteAccount() async throws -> DeleteAccountResponseDTO {
        try await sendEmpty(method: "DELETE", path: "account")
    }

    public func verifySubscription(jws: String) async throws -> EntitlementDTO {
        struct Body: Encodable { let jws: String }
        struct ResponseBody: Decodable { let ok: Bool; let entitlement: EntitlementDTO }
        let res: ResponseBody = try await sendJSON(method: "POST", path: "subscription/verify", body: Body(jws: jws), extraHeaders: ["X-Apple-Transaction-JWS": jws])
        return res.entitlement
    }

    public func registerPushDevice(
        deviceToken: String,
        watchlist: [String],
        followedSegments: [String] = [],
        rules: PushRulesDTO,
        environment: String = "production"
    ) async throws {
        struct Body: Encodable {
            let deviceToken: String
            let watchlist: [String]
            let followedSegments: [String]
            let rules: PushRulesDTO
            let environment: String
        }
        struct Ack: Decodable { let ok: Bool }
        let _: Ack = try await sendJSON(
            method: "PUT",
            path: "push/device",
            body: Body(
                deviceToken: deviceToken,
                watchlist: watchlist,
                followedSegments: followedSegments,
                rules: rules,
                environment: environment
            )
        )
    }

    // MARK: - Core HTTP + ETag + Offline Disk Cache

    public func get<T: Decodable & Sendable>(
        _ path: String,
        queryItems: [URLQueryItem] = [],
        forceRefresh: Bool = false,
        useDiskCache: Bool = true
    ) async throws -> CachedResponse<T> {
        let url = try buildURL(path: path, queryItems: queryItems)
        let cacheKey = url.absoluteString
        let cachedRecord = useDiskCache ? readDiskCache(forKey: cacheKey) : nil

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if !forceRefresh, let etag = cachedRecord?.etag {
            request.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }
        await applyAuthHeaders(to: &request)

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw APIError.offline
            }

            if http.statusCode == 304, let cachedRecord {
                let decoded = try decode(T.self, from: cachedRecord.data)
                return CachedResponse(value: decoded, isStale: false, etag: cachedRecord.etag, cachedAt: cachedRecord.cachedAt)
            }

            guard (200...299).contains(http.statusCode) else {
                let errMsg = (try? decoder.decode(APIErrorBody.self, from: data))?.error
                if let cachedRecord, http.statusCode >= 500 {
                    let decoded = try decode(T.self, from: cachedRecord.data)
                    return CachedResponse(value: decoded, isStale: true, etag: cachedRecord.etag, cachedAt: cachedRecord.cachedAt)
                }
                throw APIError.httpStatus(http.statusCode, errMsg)
            }

            let decoded = try decode(T.self, from: data)
            let etag = http.value(forHTTPHeaderField: "ETag")
            let now = Date()
            if useDiskCache {
                writeDiskCache(DiskCacheRecord(etag: etag, cachedAt: now, data: data), forKey: cacheKey)
            }
            return CachedResponse(value: decoded, isStale: false, etag: etag, cachedAt: now)
        } catch let apiError as APIError {
            throw apiError
        } catch {
            // 离线或超时：优先降级到磁盘缓存并标记 isStale = true
            if let cachedRecord, let decoded = try? decode(T.self, from: cachedRecord.data) {
                return CachedResponse(value: decoded, isStale: true, etag: cachedRecord.etag, cachedAt: cachedRecord.cachedAt)
            }
            throw APIError.offline
        }
    }

    private func sendJSON<Body: Encodable, Result: Decodable>(
        method: String,
        path: String,
        body: Body,
        extraHeaders: [String: String] = [:]
    ) async throws -> Result {
        let url = try buildURL(path: path, queryItems: [])
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        for (k, v) in extraHeaders {
            request.setValue(v, forHTTPHeaderField: k)
        }
        await applyAuthHeaders(to: &request)
        request.httpBody = try encoder.encode(body)
        return try await executeMutation(request)
    }

    private func sendEmpty<Result: Decodable>(method: String, path: String) async throws -> Result {
        let url = try buildURL(path: path, queryItems: [])
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        await applyAuthHeaders(to: &request)
        return try await executeMutation(request)
    }

    private func executeMutation<Result: Decodable>(_ request: URLRequest) async throws -> Result {
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw APIError.offline
            }
            guard (200...299).contains(http.statusCode) else {
                let errMsg = (try? decoder.decode(APIErrorBody.self, from: data))?.error
                throw APIError.httpStatus(http.statusCode, errMsg)
            }
            return try decode(Result.self, from: data)
        } catch let apiError as APIError {
            throw apiError
        } catch {
            throw APIError.offline
        }
    }

    private func applyAuthHeaders(to request: inout URLRequest) async {
        if let token = await bearerTokenProvider?(), !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if request.value(forHTTPHeaderField: "X-Apple-Transaction-JWS") == nil,
           let jws = await transactionJWSProvider?(), !jws.isEmpty {
            request.setValue(jws, forHTTPHeaderField: "X-Apple-Transaction-JWS")
        }
    }

    private func buildURL(path: String, queryItems: [URLQueryItem]) throws -> URL {
        let trimmed = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let full = baseURL.appendingPathComponent(trimmed)
        guard var components = URLComponents(url: full, resolvingAgainstBaseURL: false) else {
            throw APIError.invalidURL
        }
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        guard let url = components.url else {
            throw APIError.invalidURL
        }
        return url
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw APIError.decodingFailed(error.localizedDescription)
        }
    }

    private func cacheFileURL(forKey key: String) -> URL {
        let digest = SHA256.hash(data: Data(key.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return cacheDirectory.appendingPathComponent("\(hex).cache")
    }

    private func readDiskCache(forKey key: String) -> DiskCacheRecord? {
        let file = cacheFileURL(forKey: key)
        guard let raw = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(DiskCacheRecord.self, from: raw)
    }

    private func writeDiskCache(_ record: DiskCacheRecord, forKey key: String) {
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        if let raw = try? JSONEncoder().encode(record) {
            try? raw.write(to: cacheFileURL(forKey: key), options: .atomic)
        }
    }

    public func clearCache() {
        try? FileManager.default.removeItem(at: cacheDirectory)
    }
}
