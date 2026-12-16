import Foundation
import Observation
import SwiftData
import SwiftUI

public struct StockRoute: Hashable, Sendable {
    public let symbol: String

    public init(_ symbol: String) {
        self.symbol = symbol
    }
}

public struct DigestRoute: Hashable, Sendable {
    public let slug: String

    public init(_ slug: String) {
        self.slug = slug
    }
}

public enum LoadState: Equatable {
    case idle
    case loading
    case loaded(isStale: Bool)
    case failed(String)

    public var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }

    public var errorMessage: String? {
        if case .failed(let msg) = self { return msg }
        return nil
    }

    public var isStale: Bool {
        if case .loaded(let stale) = self { return stale }
        return false
    }
}

@MainActor
@Observable
public final class AppStore {
    public let api: APIClient
    public let auth: AuthService
    public let storeKit: StoreKitManager
    public let push: PushNotificationService
    private var modelContext: ModelContext?

    // Tab 导航、全屏 Push 路由栈与右上角浮动搜索
    public var selectedTab: AppTab = .today
    public var todayPath = NavigationPath()
    public var explorePath = NavigationPath()
    public var digestPath = NavigationPath()
    public var watchlistPath = NavigationPath()
    public var showSearch = false
    public var showIceLab = false
    public var activeDigestSlug: String?
    public var activeDailyReport: DailyReportRoute?
    public var activeExploreSegment: String?
    public var activeExploreLayer: String?
    public var activeExploreTab: Int = 0

    // 数据状态
    public var today: TodayResponseDTO?
    public var todayState: LoadState = .idle

    public var iceLab: IceLabResponseDTO?
    public var iceLabState: LoadState = .idle

    public var explore: ExploreResponseDTO?
    public var exploreState: LoadState = .idle

    public var dailyReports: [DailyReportChannelDTO] = []

    public var flashes: [FlashItemDTO] = []

    var currentFlashes: [FlashItemDTO] {
        if case .loaded = flashesState { return flashes }
        return flashes.isEmpty ? (today?.flashes ?? []) : flashes
    }

    private var flashRequestID = UUID()
    public var flashesState: LoadState = .idle

    // 新闻语言显示偏好（默认双语：中文译文 + 英文原文）
    public var newsLanguageMode: NewsLanguageMode {
        didSet {
            UserDefaults.standard.set(newsLanguageMode.rawValue, forKey: Self.newsLanguageDefaultsKey)
        }
    }

    // 自选列表、收藏与推送规则（SwiftData + CloudKit 本地持久化 + 登录后同步 Cloudflare D1）
    public var watchlist: [String] {
        didSet {
            UserDefaults.standard.set(watchlist, forKey: Self.watchlistDefaultsKey)
            if let ctx = modelContext {
                IceBriefPersistence.saveWatchlist(watchlist, in: ctx)
            }
            syncRemoteStateIfNeeded()
        }
    }

    public var bookmarkedSlugs: [String] {
        didSet {
            UserDefaults.standard.set(bookmarkedSlugs, forKey: Self.bookmarksDefaultsKey)
            if let ctx = modelContext {
                IceBriefPersistence.saveBookmarks(bookmarkedSlugs, in: ctx)
            }
            syncRemoteStateIfNeeded()
        }
    }

    public var followedSegments: [String] {
        didSet {
            UserDefaults.standard.set(followedSegments, forKey: Self.followedSegmentsDefaultsKey)
            if let ctx = modelContext {
                IceBriefPersistence.saveFollowedSegments(followedSegments, in: ctx)
            }
            syncRemoteStateIfNeeded()
        }
    }

    public var pushRules: PushRulesDTO {
        didSet {
            if let data = try? JSONEncoder().encode(pushRules) {
                UserDefaults.standard.set(data, forKey: Self.pushRulesDefaultsKey)
            }
            syncRemoteStateIfNeeded()
        }
    }

    private var suppressRemoteSync = false
    private var didBootstrap = false

    private static let watchlistDefaultsKey = "icebrief.watchlist.v1"
    private static let bookmarksDefaultsKey = "icebrief.bookmarks.v1"
    private static let followedSegmentsDefaultsKey = "icebrief.followed_segments.v1"
    private static let pushRulesDefaultsKey = "icebrief.push_rules.v1"
    private static let newsLanguageDefaultsKey = "icebrief.news_lang.v1"

    public init(
        api: APIClient = .shared,
        auth: AuthService? = nil,
        storeKit: StoreKitManager? = nil,
        push: PushNotificationService? = nil
    ) {
        self.api = api
        self.auth = auth ?? AuthService(api: api)
        self.storeKit = storeKit ?? StoreKitManager(api: api)
        self.push = push ?? .shared

        let savedWatch = UserDefaults.standard.stringArray(forKey: Self.watchlistDefaultsKey)
        self.watchlist = savedWatch ?? ["NVDA", "TSM", "DELL", "MU"]
        self.bookmarkedSlugs = UserDefaults.standard.stringArray(forKey: Self.bookmarksDefaultsKey) ?? []
        let savedSegs = UserDefaults.standard.stringArray(forKey: Self.followedSegmentsDefaultsKey)
        self.followedSegments = savedSegs ?? ["GPU/加速器", "存储", "光模块"]
        if let raw = UserDefaults.standard.data(forKey: Self.pushRulesDefaultsKey),
           let decoded = try? JSONDecoder().decode(PushRulesDTO.self, from: raw) {
            self.pushRules = decoded
        } else {
            self.pushRules = PushRulesDTO()
        }
        if let rawLang = UserDefaults.standard.string(forKey: Self.newsLanguageDefaultsKey),
           let mode = NewsLanguageMode(rawValue: rawLang) {
            self.newsLanguageMode = mode
        } else {
            self.newsLanguageMode = .bilingual
        }
    }

    public func attachPersistence(_ context: ModelContext) {
        guard modelContext == nil else { return }
        modelContext = context
        suppressRemoteSync = true
        defer { suppressRemoteSync = false }

        let persistedWatch = IceBriefPersistence.fetchWatchlist(from: context)
        if !persistedWatch.isEmpty {
            watchlist = persistedWatch
        } else {
            IceBriefPersistence.saveWatchlist(watchlist, in: context)
        }

        let persistedMarks = IceBriefPersistence.fetchBookmarks(from: context)
        if !persistedMarks.isEmpty {
            bookmarkedSlugs = persistedMarks
        } else if !bookmarkedSlugs.isEmpty {
            IceBriefPersistence.saveBookmarks(bookmarkedSlugs, in: context)
        }

        let persistedSegs = IceBriefPersistence.fetchFollowedSegments(from: context)
        if !persistedSegs.isEmpty {
            followedSegments = persistedSegs
        } else if !followedSegments.isEmpty {
            IceBriefPersistence.saveFollowedSegments(followedSegments, in: context)
        }
    }

    public func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true
        auth.configureGoogleSDK()
        let authSvc = auth
        let skMgr = storeKit
        await api.configureAuth(
            bearerToken: { authSvc.currentAccessToken() },
            transactionJWS: { await MainActor.run { skMgr.activeTransactionJWS } }
        )
        storeKit.startObserving()
        await push.refreshAuthorizationStatus()
    }

    public func applyMergedCloudState(_ state: UserStateDTO) {
        suppressRemoteSync = true
        defer { suppressRemoteSync = false }
        if !state.watchlist.isEmpty {
            watchlist = state.watchlist
        }
        bookmarkedSlugs = state.bookmarks
        if let segs = state.followedSegments, !segs.isEmpty {
            followedSegments = segs
        }
        pushRules = state.pushRules
        Task {
            await loadToday(forceRefresh: true)
            await loadFlashes(forceRefresh: true)
        }
    }

    public var currentIceSnapshot: IceIndexSnapshot {
        if let dto = today?.iceIndex {
            return IceIndexCalculator.from(dto: dto)
        }
        if let dto = iceLab?.iceIndex {
            return IceIndexCalculator.from(dto: dto)
        }
        return IceIndexCalculator.baselineNeutral
    }

    public func isWatched(_ symbol: String) -> Bool {
        watchlist.contains(symbol.uppercased())
    }

    public func addWatchlistSymbol(_ raw: String) -> String? {
        guard let resolved = LocalSymbolResolver.resolve(raw) else { return nil }
        if !watchlist.contains(resolved) {
            watchlist.insert(resolved, at: 0)
            Task {
                await loadToday(forceRefresh: true)
                await loadFlashes(forceRefresh: true)
            }
        }
        return resolved
    }

    public func toggleWatchlist(_ symbol: String) {
        let clean = LocalSymbolResolver.resolve(symbol) ?? symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !clean.isEmpty else { return }
        if let idx = watchlist.firstIndex(of: clean) {
            watchlist.remove(at: idx)
        } else {
            watchlist.insert(clean, at: 0)
        }
        Task {
            await loadToday(forceRefresh: true)
            await loadFlashes(forceRefresh: true)
        }
    }

    public func removeWatchlist(at offsets: IndexSet) {
        var next = watchlist
        for idx in offsets.sorted(by: >) where idx < next.count {
            next.remove(at: idx)
        }
        watchlist = next
        Task {
            await loadToday(forceRefresh: true)
            await loadFlashes(forceRefresh: true)
        }
    }

    public func toggleBookmark(_ slug: String) {
        if let idx = bookmarkedSlugs.firstIndex(of: slug) {
            bookmarkedSlugs.remove(at: idx)
        } else {
            bookmarkedSlugs.insert(slug, at: 0)
        }
    }

    public func isBookmarked(_ slug: String) -> Bool {
        bookmarkedSlugs.contains(slug)
    }

    public func isFollowingSegment(_ segment: String) -> Bool {
        followedSegments.contains(segment)
    }

    public func toggleFollowSegment(_ segment: String) {
        let clean = segment.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        if let idx = followedSegments.firstIndex(of: clean) {
            followedSegments.remove(at: idx)
        } else {
            followedSegments.insert(clean, at: 0)
        }
        Task {
            await loadToday(forceRefresh: true)
            await loadFlashes(forceRefresh: true)
        }
    }

    public func removeFollowedSegments(at offsets: IndexSet) {
        var next = followedSegments
        for idx in offsets.sorted(by: >) where idx < next.count {
            next.remove(at: idx)
        }
        followedSegments = next
        Task {
            await loadToday(forceRefresh: true)
            await loadFlashes(forceRefresh: true)
        }
    }

    public func openSegment(_ segment: String) {
        showSearch = false
        activeExploreTab = 0
        activeExploreSegment = segment
        activeExploreLayer = nil
        selectedTab = .explore
    }

    /// 全屏证券详情推入：告别抽屉弹窗，直接压入当前 Tab 的原生 NavigationStack（支持左滑返回与同链连续跳转）
    public func openStock(_ symbol: String) {
        let clean = LocalSymbolResolver.resolve(symbol) ?? symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !clean.isEmpty else { return }
        showSearch = false
        let route = StockRoute(clean)
        switch selectedTab {
        case .today:
            todayPath.append(route)
        case .explore:
            explorePath.append(route)
        case .digest:
            digestPath.append(route)
        case .watchlist:
            watchlistPath.append(route)
        case .settings:
            selectedTab = .today
            todayPath.append(route)
        }
    }

    public func openDigest(_ slug: String) {
        showSearch = false
        selectedTab = .digest
        digestPath.append(DigestRoute(slug))
    }

    public func openDailyReport(kind: DailyReportKind, date: String? = nil) {
        showSearch = false
        activeDailyReport = DailyReportRoute(kind: kind, date: date)
    }

    public func loadReports(forceRefresh: Bool = false) async {
        if dailyReports.isEmpty {
            if let cached = await api.cachedReports() {
                dailyReports = cached.channels
            } else if let fromToday = today?.dailyReports, !fromToday.isEmpty {
                dailyReports = fromToday
            }
        }
        if let res = try? await api.fetchReports(forceRefresh: forceRefresh) {
            dailyReports = res.value.channels
        }
    }

    public func loadFlashes(forceRefresh: Bool = false) async {
        let requestID = UUID()
        flashRequestID = requestID
        let watch = watchlist
        let segments = followedSegments
        if flashes.isEmpty {
            let cachedResponse = await api.cachedFlashes(watch: watch, segments: segments)
            guard requestID == flashRequestID else { return }
            if let cached = cachedResponse {
                flashes = cached.items
                flashesState = .loaded(isStale: false)
            } else if let fromToday = today?.flashes, !fromToday.isEmpty {
                flashes = fromToday
                flashesState = .loaded(isStale: false)
            } else {
                flashesState = .loading
            }
        }
        do {
            let res = try await api.fetchFlashes(watch: watch, segments: segments, forceRefresh: forceRefresh)
            guard requestID == flashRequestID else { return }
            flashes = res.value.items
            flashesState = .loaded(isStale: res.isStale)
        } catch {
            guard requestID == flashRequestID else { return }
            flashesState = flashes.isEmpty ? .failed(error.localizedDescription) : .loaded(isStale: true)
        }
    }

    public func handleMatrixDrill(tile: IceMatrixTileDTO) {
        showIceLab = false
        switch tile.drillType {
        case "macro":
            activeExploreTab = 1
            activeExploreLayer = nil
            activeExploreSegment = nil
            selectedTab = .explore
        case "layer":
            activeExploreTab = 0
            activeExploreLayer = tile.drillTarget
            activeExploreSegment = nil
            selectedTab = .explore
        case "segment":
            activeExploreTab = 0
            activeExploreSegment = tile.drillTarget
            activeExploreLayer = nil
            selectedTab = .explore
        default:
            selectedTab = .explore
        }
    }

    public func loadToday(forceRefresh: Bool = false) async {
        if today == nil {
            if let cached = await api.cachedToday(watch: watchlist, segments: followedSegments) {
                today = cached
                todayState = .loaded(isStale: false)
            } else {
                todayState = .loading
            }
        }
        do {
            let res = try await api.fetchToday(watch: watchlist, segments: followedSegments, forceRefresh: forceRefresh)
            today = res.value
            if let reports = res.value.dailyReports, !reports.isEmpty, dailyReports.isEmpty {
                dailyReports = reports
            }
            todayState = .loaded(isStale: res.isStale)
        } catch {
            if today == nil {
                todayState = .failed(error.localizedDescription)
            }
        }
    }

    public func loadIceLab(forceRefresh: Bool = false) async {
        if iceLab == nil {
            if let cached = await api.cachedIceLab() {
                iceLab = cached
                iceLabState = .loaded(isStale: false)
            } else {
                iceLabState = .loading
            }
        }
        do {
            let res = try await api.fetchIceLab(forceRefresh: forceRefresh)
            iceLab = res.value
            iceLabState = .loaded(isStale: res.isStale)
        } catch {
            if iceLab == nil {
                iceLabState = .failed(error.localizedDescription)
            }
        }
    }

    public func loadExplore(forceRefresh: Bool = false) async {
        if explore == nil {
            if let cached = await api.cachedExplore() {
                explore = cached
                exploreState = .loaded(isStale: false)
            } else {
                exploreState = .loading
            }
        }
        do {
            let res = try await api.fetchExplore(forceRefresh: forceRefresh)
            explore = res.value
            exploreState = .loaded(isStale: res.isStale)
        } catch {
            if explore == nil {
                exploreState = .failed(error.localizedDescription)
            }
        }
    }

    private func syncRemoteStateIfNeeded() {
        guard !suppressRemoteSync else { return }
        let wl = watchlist
        let bm = bookmarkedSlugs
        let fs = followedSegments
        let pr = pushRules
        Task {
            await auth.pushState(watchlist: wl, bookmarks: bm, followedSegments: fs, pushRules: pr)
            await push.syncDevice(api: api, watchlist: wl, followedSegments: fs, rules: pr)
        }
    }
}
