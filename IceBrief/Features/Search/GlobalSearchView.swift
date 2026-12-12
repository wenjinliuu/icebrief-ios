import SwiftUI

struct GlobalSearchView: View {
    @Bindable var store: AppStore
    @State private var query = ""
    @State private var result: SearchResponseDTO?
    @State private var isSearching = false
    @State private var searchTask: Task<Void, Never>?

    private let quickTickers: [(symbol: String, label: String)] = [
        ("NVDA", "英伟达 · GPU"),
        ("TSM", "台积电 · 2330"),
        ("AVGO", "博通 · ASIC"),
        ("MU", "美光 · HBM 存储"),
        ("DELL", "戴尔 · AI 服务器"),
        ("CRWV", "CoreWeave · 算力云"),
    ]

    var body: some View {
        NavigationStack {
            List {
                if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Section("快速检索示例") {
                        Text("支持美股代码、双上市代码（如 2330 → TSM、000660 → SKHY、9988 → BABA）、中文简称、AI 产业链环节与冰析专题。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Section("热门 AI 链观察") {
                        ForEach(quickTickers, id: \.symbol) { item in
                            Button {
                                store.openStock(item.symbol)
                            } label: {
                                HStack(spacing: 10) {
                                    StockLogoView(symbol: item.symbol, size: 30)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.symbol)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(IcePalette.ink)
                                        Text(item.label)
                                            .font(.caption)
                                            .foregroundStyle(IcePalette.inkSecondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(IcePalette.inkSecondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else {
                    if isSearching {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("正在检索「\(query)」…")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let localSym = LocalSymbolResolver.resolve(query),
                       result?.stocks.contains(where: { $0.symbol == localSym }) != true {
                        Section("代码直达") {
                            Button {
                                store.openStock(localSym)
                            } label: {
                                Label("打开个股中心：\(localSym)", systemImage: "arrow.right.circle.fill")
                                    .foregroundStyle(IcePalette.sky)
                            }
                        }
                    }

                    if let stocks = result?.stocks, !stocks.isEmpty {
                        Section("匹配标的") {
                            ForEach(stocks) { hit in
                                Button {
                                    store.openStock(hit.symbol)
                                } label: {
                                    HStack(spacing: 10) {
                                        StockLogoView(symbol: hit.symbol, size: 32)
                                        VStack(alignment: .leading, spacing: 2) {
                                            HStack(spacing: 6) {
                                                Text(hit.symbol)
                                                    .font(.subheadline.weight(.bold))
                                                    .foregroundStyle(IcePalette.ink)
                                                if let g = hit.globalCode {
                                                    Text(g)
                                                        .font(.caption2)
                                                        .foregroundStyle(IcePalette.sky)
                                                }
                                            }
                                            Text([hit.name, hit.primarySegment].compactMap { $0 }.joined(separator: " · "))
                                                .font(.caption)
                                                .foregroundStyle(IcePalette.inkSecondary)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(IcePalette.inkSecondary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if let segments = result?.segments, !segments.isEmpty {
                        Section("AI 产业链环节") {
                            ForEach(segments) { seg in
                                Button {
                                    store.activeExploreTab = 0
                                    store.activeExploreSegment = seg.segment
                                    store.selectedTab = .explore
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(seg.segment)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(IcePalette.ink)
                                            Text("\(seg.layer) · \(seg.core.joined(separator: ", "))")
                                                .font(.caption2)
                                                .foregroundStyle(IcePalette.inkSecondary)
                                        }
                                        Spacer()
                                        IcePillBadge("\(seg.total) 只", color: IcePalette.aqua)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if let digests = result?.digests, !digests.isEmpty {
                        Section("关联冰析") {
                            ForEach(digests) { d in
                                Button {
                                    store.activeDigestSlug = d.slug
                                    store.selectedTab = .digest
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(d.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(IcePalette.ink)
                                        Text("\(d.categoryLabel) · \(d.date)")
                                            .font(.caption2)
                                            .foregroundStyle(IcePalette.inkSecondary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .navigationTitle("搜索")
            .searchable(text: $query, prompt: "输入代码（如 2330 / NVDA）、AI 环节或冰析")
            .onChange(of: query) { _, next in
                scheduleSearch(for: next)
            }
        }
    }

    private func scheduleSearch(for text: String) {
        searchTask?.cancel()
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else {
            result = nil
            isSearching = false
            return
        }
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            isSearching = true
            if let resp = try? await store.api.search(query: cleaned), !Task.isCancelled {
                result = resp
            }
            isSearching = false
        }
    }
}
