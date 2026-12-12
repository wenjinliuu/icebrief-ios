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
    @State private var searchText = ""

    var body: some View {
        TabView(selection: $store.selectedTab) {
            Tab("今日", systemImage: "cube", value: AppTab.today) {
                TodayRadarView(store: store)
            }

            Tab("探索", systemImage: "safari", value: AppTab.explore) {
                ExplorePlaceholderView()
            }

            Tab("冰析", systemImage: "square.stack.3d.up", value: AppTab.digest) {
                DigestPlaceholderView()
            }

            Tab("自选", systemImage: "star", value: AppTab.watchlist) {
                WatchlistPlaceholderView()
            }

            Tab(value: AppTab.search, role: .search) {
                NavigationStack {
                    List {
                        Section("全局秒搜") {
                            Text("支持美股代码、双上市代码（如 2330 → TSM）、AI 产业链环节与冰析专题")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .navigationTitle("搜索")
                    .searchable(text: $searchText, prompt: "输入代码、AI 环节或冰析关键词")
                }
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
                StockQuickPreviewSheet(symbol: sym, store: store)
            }
        }
    }
}

/// 临时个股预览弹窗（将在 M2-C 升级为完整 StockHubView + BYOK Swift Charts K 线）
private struct StockQuickPreviewSheet: View {
    let symbol: String
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("标的快捷入口") {
                    LabeledContent("代码", value: symbol)
                    if let url = AppConfig.appleStocksURL(for: symbol) {
                        Link(destination: url) {
                            Label("在 Apple 股市中查看", systemImage: "arrow.up.right.square")
                        }
                    }
                    Button {
                        store.toggleWatchlist(symbol)
                    } label: {
                        Label(
                            store.isWatched(symbol) ? "移出自选" : "加入自选",
                            systemImage: store.isWatched(symbol) ? "star.slash" : "star"
                        )
                    }
                }
            }
            .navigationTitle(symbol)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}

private struct ExplorePlaceholderView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("AI 8 层产业链") {
                    Text("芯片 · 网络与光 · 服务器 · 算力租赁 · 模型与云 · 能源 · 应用端侧 · 医疗 AI")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("宏观与跨资产脉冲") {
                    Text("黄金 · WTI 原油 · 美债 10Y · VIX · Polymarket 宏观赔率")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("探索")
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
