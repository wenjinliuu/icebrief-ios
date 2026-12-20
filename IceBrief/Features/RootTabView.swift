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

    // Search opens our own sheet, so request the separate circle without a system search field.
    private var searchRole: TabRole {
        if #available(iOS 27.0, *) { return .prominent }
        return .search
    }

    // Search presents over the current stack. Dismissing it must preserve the source tab.
    private var tabSelection: Binding<AppTab> {
        Binding(get: { store.selectedTab }, set: { destination in
            if destination == .search {
                store.showSearch = true
            } else {
                store.selectedTab = destination
            }
        })
    }

    var body: some View {
        TabView(selection: tabSelection) {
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

            Tab("搜索", systemImage: "magnifyingglass", value: AppTab.search, role: searchRole) {
                Color.clear
            }
        }
        .tabBarMinimizeBehavior(.never)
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
        .sheet(isPresented: $store.showSearch) {
            GlobalSearchView(store: store)
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.showIceLab) {
            IceLabView(store: store)
                .navigationTransition(.zoom(sourceID: "living_ice_core", in: iceZoomNamespace))
        }
        .sheet(item: $store.activeDailyReport) { route in
            DailyReportReaderView(route: route, store: store)
                .presentationDragIndicator(.visible)
        }
    }
}
