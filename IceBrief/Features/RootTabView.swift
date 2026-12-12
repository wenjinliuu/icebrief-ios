import SwiftUI

public enum AppTab: Hashable {
    case today
    case explore
    case digest
    case watchlist
    case search
}

struct RootTabView: View {
    @State private var store = AppStore()

    var body: some View {
        TabView(selection: $store.selectedTab) {
            Tab("今日", systemImage: "cube", value: AppTab.today) {
                TodayRadarView(store: store)
            }

            Tab("探索", systemImage: "safari", value: AppTab.explore) {
                ExploreView(store: store)
            }

            Tab("冰析", systemImage: "square.stack.3d.up", value: AppTab.digest) {
                DigestPlaceholderView()
            }

            Tab("自选", systemImage: "star", value: AppTab.watchlist) {
                WatchlistPlaceholderView()
            }

            Tab(value: AppTab.search, role: .search) {
                GlobalSearchView(store: store)
            }
        }
        .tint(IcePalette.sky)
        .sheet(isPresented: $store.showIceLab) {
            IceLabView(store: store)
        }
        .sheet(
            isPresented: Binding(
                get: { store.activeStockSymbol != nil },
                set: { if !$0 { store.activeStockSymbol = nil } }
            )
        ) {
            if let sym = store.activeStockSymbol {
                StockHubView(symbol: sym, store: store)
            }
        }
    }
}

private struct DigestPlaceholderView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("原创观点与专题") {
                    Text("支持纯白开放刊物阅读与 2× 高清分享海报导出。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("冰析")
        }
    }
}

private struct WatchlistPlaceholderView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("账号与云端同步") {
                    Text("支持免登录浏览，或通过 Apple / Google 登录实现跨端自选同步与雷达推送。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("合规声明") {
                    Text(AppConfig.complianceDisclaimer)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("自选")
        }
    }
}
