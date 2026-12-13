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

    private let quickCols = Array(repeating: GridItem(.flexible(), spacing: 10), count: 2)

    var body: some View {
        NavigationStack {
            ZStack {
                IceFrostBackground()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                        if trimmed.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("双上市代码与 AI 全链秒搜")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                Text("支持美股代码、多地映射（2330 → TSM、000660 → SKHY、9988 → BABA）、中文简称、AI 产业链环节与冰析专题。")
                                    .font(.footnote)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .lineSpacing(3)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .iceGlassCard(cornerRadius: 20, padding: 16)

                            VStack(alignment: .leading, spacing: 11) {
                                IceSectionHeader("热门 AI 链观察")

                                LazyVGrid(columns: quickCols, spacing: 10) {
                                    ForEach(quickTickers, id: \.symbol) { item in
                                        Button {
                                            store.openStock(item.symbol)
                                        } label: {
                                            HStack(spacing: 10) {
                                                StockLogoView(symbol: item.symbol, size: 34)
                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text(item.symbol)
                                                        .font(.subheadline.weight(.bold))
                                                        .foregroundStyle(IcePalette.ink)
                                                    Text(item.label)
                                                        .font(.caption)
                                                        .foregroundStyle(IcePalette.inkSecondary)
                                                        .lineLimit(1)
                                                }
                                                Spacer(minLength: 0)
                                            }
                                            .padding(12)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                    .strokeBorder(IcePalette.hairline.opacity(0.9), lineWidth: 0.75)
                                            )
                                        }
                                        .iceCrystallinePress()
                                    }
                                }
                            }
                        } else {
                            if isSearching {
                                HStack(spacing: 10) {
                                    ProgressView()
                                    Text("正在检索「\(trimmed)」…")
                                        .font(.footnote)
                                        .foregroundStyle(IcePalette.inkSecondary)
                                }
                                .padding(.vertical, 8)
                            }

                            if let localSym = LocalSymbolResolver.resolve(trimmed),
                               result?.stocks.contains(where: { $0.symbol == localSym }) != true {
                                Button {
                                    store.openStock(localSym)
                                } label: {
                                    HStack(spacing: 10) {
                                        StockLogoView(symbol: localSym, size: 32)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("直达个股中心 · \(localSym)")
                                                .font(.subheadline.weight(.bold))
                                                .foregroundStyle(IcePalette.sky)
                                            Text("点击打开全息统计与期权雷达")
                                                .font(.caption)
                                                .foregroundStyle(IcePalette.inkSecondary)
                                        }
                                        Spacer()
                                        Image(systemName: "arrow.right.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(IcePalette.sky)
                                    }
                                    .iceGlassCard(cornerRadius: 18, padding: 14)
                                }
                                .iceCrystallinePress()
                            }

                            if let stocks = result?.stocks, !stocks.isEmpty {
                                VStack(alignment: .leading, spacing: 10) {
                                    IceSectionHeader("匹配标的")
                                    VStack(spacing: 0) {
                                        ForEach(Array(stocks.enumerated()), id: \.element.id) { idx, hit in
                                            Button {
                                                store.openStock(hit.symbol)
                                            } label: {
                                                HStack(spacing: 11) {
                                                    StockLogoView(symbol: hit.symbol, size: 34)
                                                    VStack(alignment: .leading, spacing: 2) {
                                                        HStack(spacing: 6) {
                                                            Text(hit.symbol)
                                                                .font(.subheadline.weight(.bold))
                                                                .foregroundStyle(IcePalette.ink)
                                                            if let g = hit.globalCode {
                                                                Text(g)
                                                                    .font(.caption.weight(.semibold))
                                                                    .foregroundStyle(IcePalette.sky)
                                                            }
                                                        }
                                                        Text([hit.name, hit.primarySegment].compactMap { $0 }.joined(separator: " · "))
                                                            .font(.caption)
                                                            .foregroundStyle(IcePalette.inkSecondary)
                                                            .lineLimit(1)
                                                    }
                                                    Spacer()
                                                    Image(systemName: "chevron.right")
                                                        .font(.caption.weight(.bold))
                                                        .foregroundStyle(IcePalette.inkTertiary)
                                                }
                                                .padding(.vertical, 11)
                                            }
                                            .buttonStyle(.plain)

                                            if idx < stocks.count - 1 {
                                                IceHairline(insetLeading: 45)
                                            }
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 4)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                            .strokeBorder(IcePalette.hairline.opacity(0.9), lineWidth: 0.75)
                                    )
                                }
                            }

                            if let segments = result?.segments, !segments.isEmpty {
                                VStack(alignment: .leading, spacing: 10) {
                                    IceSectionHeader("AI 产业链环节")
                                    VStack(spacing: 0) {
                                        ForEach(Array(segments.enumerated()), id: \.element.id) { idx, seg in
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
                                                            .font(.caption)
                                                            .foregroundStyle(IcePalette.inkSecondary)
                                                            .lineLimit(1)
                                                    }
                                                    Spacer()
                                                    IcePillBadge("\(seg.total) 只", color: IcePalette.aqua)
                                                }
                                                .padding(.vertical, 11)
                                            }
                                            .buttonStyle(.plain)

                                            if idx < segments.count - 1 {
                                                IceHairline()
                                            }
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 4)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                            .strokeBorder(IcePalette.hairline.opacity(0.9), lineWidth: 0.75)
                                    )
                                }
                            }

                            if let digests = result?.digests, !digests.isEmpty {
                                VStack(alignment: .leading, spacing: 10) {
                                    IceSectionHeader("关联冰析")
                                    VStack(spacing: 0) {
                                        ForEach(Array(digests.enumerated()), id: \.element.id) { idx, d in
                                            Button {
                                                store.activeDigestSlug = d.slug
                                                store.selectedTab = .digest
                                            } label: {
                                                VStack(alignment: .leading, spacing: 3) {
                                                    Text(d.title)
                                                        .font(.subheadline.weight(.semibold))
                                                        .foregroundStyle(IcePalette.ink)
                                                        .lineLimit(2)
                                                    Text("\(d.categoryLabel) · \(d.date)")
                                                        .font(.caption)
                                                        .foregroundStyle(IcePalette.inkSecondary)
                                                }
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                .padding(.vertical, 11)
                                            }
                                            .buttonStyle(.plain)

                                            if idx < digests.count - 1 {
                                                IceHairline()
                                            }
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 4)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                            .strokeBorder(IcePalette.hairline.opacity(0.9), lineWidth: 0.75)
                                    )
                                }
                            }

                            if !isSearching,
                               LocalSymbolResolver.resolve(trimmed) == nil,
                               (result?.stocks.isEmpty ?? true),
                               (result?.segments.isEmpty ?? true),
                               (result?.digests.isEmpty ?? true) {
                                ContentUnavailableView.search
                                    .padding(.vertical, 32)
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                }
                .scrollIndicators(.hidden)
                .scrollEdgeEffectStyle(.soft, for: .all)
            }
            .navigationTitle("搜索")
            .searchable(text: $query, prompt: "输入代码（如 2330 / NVDA）、AI 环节或冰析")
            .onChange(of: query) { _, next in
                scheduleSearch(for: next)
            }
        }
    }

    private func scheduleSearch(for raw: String) {
        searchTask?.cancel()
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            result = nil
            isSearching = false
            return
        }
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 220_000_000)
            guard !Task.isCancelled else { return }
            isSearching = true
            defer { isSearching = false }
            if let res = try? await store.api.search(query: trimmed) {
                result = res
            }
        }
    }
}
