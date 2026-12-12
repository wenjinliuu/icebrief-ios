import Foundation
import Observation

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

    // Tab 导航与跨页路由
    public var selectedTab: AppTab = .today
    public var showIceLab = false
    public var activeStockSymbol: String?
    public var activeDigestSlug: String?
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

    // 自选列表与收藏（M2-E 升级接入 SwiftData + CloudKit + D1 同步）
    public var watchlist: [String] {
        didSet {
            UserDefaults.standard.set(watchlist, forKey: Self.watchlistDefaultsKey)
        }
    }

    public var bookmarkedSlugs: [String] {
        didSet {
            UserDefaults.standard.set(bookmarkedSlugs, forKey: Self.bookmarksDefaultsKey)
        }
    }

    public var pushRules: PushRulesDTO {
        didSet {
            if let data = try? JSONEncoder().encode(pushRules) {
                UserDefaults.standard.set(data, forKey: Self.pushRulesDefaultsKey)
            }
        }
    }

    private static let watchlistDefaultsKey = "icebrief.watchlist.v1"
    private static let bookmarksDefaultsKey = "icebrief.bookmarks.v1"
    private static let pushRulesDefaultsKey = "icebrief.push_rules.v1"

    public init(api: APIClient = .shared) {
        self.api = api
        let savedWatch = UserDefaults.standard.stringArray(forKey: Self.watchlistDefaultsKey)
        self.watchlist = savedWatch ?? ["NVDA", "TSM", "DELL", "MU"]
        self.bookmarkedSlugs = UserDefaults.standard.stringArray(forKey: Self.bookmarksDefaultsKey) ?? []
        if let raw = UserDefaults.standard.data(forKey: Self.pushRulesDefaultsKey),
           let decoded = try? JSONDecoder().decode(PushRulesDTO.self, from: raw) {
            self.pushRules = decoded
        } else {
            self.pushRules = PushRulesDTO()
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

    public func toggleWatchlist(_ symbol: String) {
        let clean = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !clean.isEmpty else { return }
        if let idx = watchlist.firstIndex(of: clean) {
            watchlist.remove(at: idx)
        } else {
            watchlist.insert(clean, at: 0)
        }
        Task { await loadToday(forceRefresh: true) }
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

    public func openStock(_ symbol: String) {
        activeStockSymbol = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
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
        if today == nil { todayState = .loading }
        do {
            let res = try await api.fetchToday(watch: watchlist, forceRefresh: forceRefresh)
            today = res.value
            todayState = .loaded(isStale: res.isStale)
        } catch {
            todayState = .failed(error.localizedDescription)
        }
    }

    public func loadIceLab(forceRefresh: Bool = false) async {
        if iceLab == nil { iceLabState = .loading }
        do {
            let res = try await api.fetchIceLab(forceRefresh: forceRefresh)
            iceLab = res.value
            iceLabState = .loaded(isStale: res.isStale)
        } catch {
            iceLabState = .failed(error.localizedDescription)
        }
    }

    public func loadExplore(forceRefresh: Bool = false) async {
        if explore == nil { exploreState = .loading }
        do {
            let res = try await api.fetchExplore(forceRefresh: forceRefresh)
            explore = res.value
            exploreState = .loaded(isStale: res.isStale)
        } catch {
            exploreState = .failed(error.localizedDescription)
        }
    }
}
