import SwiftData
import SwiftUI

public enum AppTab: Hashable {
    case today
    case explore
    case digest
    case watchlist
    case search
}

struct RootTabView: View {
    var appDelegate: IceBriefAppDelegate?
    @Environment(\.modelContext) private var modelContext
    @State private var store = AppStore()
    @Namespace private var iceZoomNamespace

    var body: some View {
        TabView(selection: $store.selectedTab) {
            Tab("今日", systemImage: "cube.transparent", value: AppTab.today) {
                TodayRadarView(store: store, zoomNamespace: iceZoomNamespace)
            }

            Tab("探索", systemImage: "safari", value: AppTab.explore) {
                ExploreView(store: store)
            }

            Tab("冰析", systemImage: "square.stack.3d.up", value: AppTab.digest) {
                DigestListView(store: store)
            }

            Tab("自选", systemImage: "star", value: AppTab.watchlist) {
                WatchlistAndSettingsView(store: store)
            }

            Tab(value: AppTab.search, role: .search) {
                GlobalSearchView(store: store)
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tint(IcePalette.sky)
        .task {
            store.attachPersistence(modelContext)
            appDelegate?.onReceiveDeviceToken = { [store] tokenData in
                Task { @MainActor in
                    store.push.didRegisterForRemoteNotifications(
                        deviceToken: tokenData,
                        api: store.api,
                        watchlist: store.watchlist,
                        followedSegments: store.followedSegments,
                        rules: store.pushRules
                    )
                }
            }
            await store.bootstrap()
        }
        .sheet(isPresented: $store.showIceLab) {
            IceLabView(store: store)
                .navigationTransition(.zoom(sourceID: "living_ice_core", in: iceZoomNamespace))
        }
        .sheet(item: $store.activeDailyReport) { route in
            DailyReportReaderView(route: route, store: store)
                .presentationCornerRadius(28)
        }
        .sheet(
            isPresented: Binding(
                get: { store.activeStockSymbol != nil },
                set: { if !$0 { store.activeStockSymbol = nil } }
            )
        ) {
            if let sym = store.activeStockSymbol {
                StockHubView(symbol: sym, store: store) { slug in
                    store.activeStockSymbol = nil
                    store.activeDigestSlug = slug
                    store.selectedTab = .digest
                }
                .presentationCornerRadius(28)
            }
        }
    }
}
