import SwiftUI

public enum AppTab: Hashable {
    case today
    case explore
    case digest
    case watchlist
    case search
}

struct RootTabView: View {
    @State private var selectedTab: AppTab = .today
    @State private var searchText = ""
    @State private var showIceLab = false
    @State private var snapshot = IceIndexCalculator.baselineNeutral

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("今日", systemImage: "cube", value: AppTab.today) {
                TodayRadarView(snapshot: snapshot, onOpenIceLab: { showIceLab = true })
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
        .sheet(isPresented: $showIceLab) {
            IceLabSheetView(snapshot: snapshot)
        }
    }
}

private struct TodayRadarView: View {
    let snapshot: IceIndexSnapshot
    let onOpenIceLab: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Button(action: onOpenIceLab) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label("今日冰度 · 6 维合成", systemImage: "cube.transparent")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(IcePalette.sky)
                                Spacer()
                                Text("展开全景")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(IcePalette.sky)
                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(IcePalette.sky)
                            }

                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text("\(Int(snapshot.compositeTemperature.rounded()))°C")
                                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(.primary)
                                Text(snapshot.band.rawValue)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(IcePalette.aqua)
                            }

                            Text("客观市场活跃度温标 · 非交易建议")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .iceGlassCard()
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("ice_index_card")

                    VStack(alignment: .leading, spacing: 8) {
                        Label("我的自选雷达", systemImage: "dot.radiowaves.left.and.right")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(IcePalette.sky)
                        Text("添加自选股后，盘前焦点、期权放量、公开目标价调整与关联冰析将在此聚合展示。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .iceGlassCard()

                    Text(AppConfig.complianceDisclaimer)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(
                LinearGradient(colors: [IcePalette.frostTop, IcePalette.frostBottom], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
            )
            .navigationTitle("冰块简报")
        }
    }
}

private struct IceLabSheetView: View {
    let snapshot: IceIndexSnapshot
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("六面冰块切面") {
                    ForEach(snapshot.facets) { facet in
                        HStack {
                            Text(facet.kind.rawValue)
                                .font(.body.weight(.semibold))
                            Spacer()
                            Text(String(format: "%.1f°C", facet.temperature))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.sky)
                        }
                    }
                }
                Section("说明") {
                    Text(AppConfig.complianceDisclaimer)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("冰度全景")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .accessibilityIdentifier("ice_lab_sheet")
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
