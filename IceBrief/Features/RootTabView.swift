import SwiftData
import SwiftUI

public enum AppTab: Hashable {
    case today
    case explore
    case digest
    case watchlist
    case settings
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

            Tab("设置", systemImage: "gearshape", value: AppTab.settings) {
                SettingsView(store: store)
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
                .presentationCornerRadius(24)
        }
        .sheet(isPresented: $store.showIceLab) {
            IceLabView(store: store)
                .navigationTransition(.zoom(sourceID: "living_ice_core", in: iceZoomNamespace))
        }
        .sheet(item: $store.activeDailyReport) { route in
            DailyReportReaderView(route: route, store: store)
                .presentationCornerRadius(24)
        }
    }
}
