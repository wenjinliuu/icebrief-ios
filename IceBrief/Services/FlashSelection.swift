import Foundation
import Observation

/// 首页与全屏共用筛选条件。先从本地快讯中筛选，再用服务端完整窗口补齐低频来源。
@MainActor
@Observable
final class FlashSelection {
    struct Query: Equatable {
        let filter: FlashFilter
        let watch: [String]
        let segments: [String]
    }

    var filter: FlashFilter = .all
    private var fetched: Query?
    private var scopedItems: [FlashItemDTO]?
    private var stale = false
    private var requestID = UUID()

    func query(in store: AppStore) -> Query {
        Query(filter: filter, watch: store.watchlist, segments: store.followedSegments)
    }

    func items(in store: AppStore) -> [FlashItemDTO] {
        let source = fetched == query(in: store) ? scopedItems : nil
        return filter.apply(to: source ?? store.currentFlashes, watch: store.watchlist, segments: store.followedSegments)
    }

    func isStale(in store: AppStore) -> Bool {
        fetched == query(in: store) ? stale : store.flashesState.isStale
    }

    func refresh(_ store: AppStore, force: Bool = false) async {
        let key = query(in: store)
        let id = UUID()
        requestID = id
        if key.filter == .all {
            await store.loadFlashes(forceRefresh: force)
            return
        }
        do {
            let response = try await store.api.fetchFlashes(
                watch: key.watch, segments: key.segments, scope: key.filter.rawValue, forceRefresh: force
            )
            guard requestID == id, key == query(in: store), !Task.isCancelled else { return }
            scopedItems = response.value.items
            stale = response.isStale
        } catch {
            guard requestID == id, key == query(in: store), !Task.isCancelled else { return }
            if fetched != key { scopedItems = nil }
            stale = true
        }
        fetched = key
    }
}
