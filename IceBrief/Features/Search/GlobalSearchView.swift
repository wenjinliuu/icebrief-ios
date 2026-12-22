import SwiftUI

struct GlobalSearchView: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var result: SearchResponseDTO?
    @State private var isSearching = false
    @State private var searchFailed = false
    @FocusState private var isFieldFocused: Bool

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
            VStack(spacing: 0) {
                // 顶置搜索栏（自动聚焦）
                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(IcePalette.sky)
                        TextField("search.prompt", text: $query,
                                  prompt: Text("search.prompt").foregroundStyle(IcePalette.inkTertiary))
                            .font(.subheadline)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .submitLabel(.search)
                            .focused($isFieldFocused)
                            .accessibilityIdentifier("global_search_field")
                            .onSubmit {
                                if let sym = LocalSymbolResolver.resolve(query) {
                                    dismiss()
                                    store.openStock(sym)
                                }
                            }
                        if !query.isEmpty {
                            Button {
                                query = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.footnote)
                                    .foregroundStyle(IcePalette.inkTertiary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("search.clear")
                        }
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(IcePalette.subSurface, in: Capsule())
                    .overlay { Capsule().strokeBorder(IceHue.sky.cardBorder, lineWidth: 0.9).allowsHitTesting(false) }

                    Button("取消") {
                        dismiss()
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                    .accessibilityIdentifier("search_cancel")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color.white)

                IceHairline()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                        if trimmed.isEmpty {
                            Text("search.hint")
                                .font(.footnote)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineSpacing(3)
                                .padding(.horizontal, 18)
                                .padding(.top, 12)

                            VStack(alignment: .leading, spacing: 0) {
                                IceSectionHeader("热门观察", accent: .sky)
                                    .padding(.horizontal, 16)
                                    .padding(.top, 14)
                                    .padding(.bottom, 6)

                                ForEach(Array(quickTickers.enumerated()), id: \.element.symbol) { idx, item in
                                    Button {
                                        dismiss()
                                        store.openStock(item.symbol)
                                    } label: {
                                        HStack(spacing: 12) {
                                            StockLogoView(symbol: item.symbol, size: 36)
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
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(IcePalette.inkTertiary)
                                        }
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 12)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("quick_ticker_\(item.symbol)")

                                    if idx < quickTickers.count - 1 {
                                        IceHairline(insetLeading: 64)
                                    }
                                }
                            }
                            .padding(.bottom, 4)
                            .icePaperCard(cornerRadius: 20, padding: 0)
                            .padding(.horizontal, 16)
                        } else {
                            if isSearching {
                                HStack(spacing: 10) {
                                    ProgressView()
                                    Text("正在检索「\(trimmed)」…")
                                        .font(.footnote)
                                        .foregroundStyle(IcePalette.inkSecondary)
                                }
                                .padding(.horizontal, 18)
                                .padding(.top, 12)
                            }

                            if let localSym = LocalSymbolResolver.resolve(trimmed),
                               result?.stocks.contains(where: { $0.symbol == localSym }) != true {
                                Button {
                                    dismiss()
                                    store.openStock(localSym)
                                } label: {
                                    HStack(spacing: 12) {
                                        StockLogoView(symbol: localSym, size: 36)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("直达 \(localSym)")
                                                .font(.subheadline.weight(.bold))
                                                .foregroundStyle(IcePalette.sky)
                                            Text("打开全屏行情与公司档案")
                                                .font(.caption)
                                                .foregroundStyle(IcePalette.inkSecondary)
                                        }
                                        Spacer()
                                        Image(systemName: "arrow.right")
                                            .font(.footnote.weight(.bold))
                                            .foregroundStyle(IcePalette.sky)
                                    }
                                    .iceMistCard(hue: .sky, cornerRadius: 18, padding: 14)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .padding(.horizontal, 16)
                                .padding(.top, 10)
                            }

                            if let stocks = result?.stocks, !stocks.isEmpty {
                                VStack(alignment: .leading, spacing: 0) {
                                    sectionLabel("标的")
                                    ForEach(Array(stocks.enumerated()), id: \.element.id) { idx, hit in
                                        Button {
                                            dismiss()
                                            store.openStock(hit.symbol)
                                        } label: {
                                            HStack(spacing: 12) {
                                                StockLogoView(symbol: hit.symbol, size: 36)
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
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundStyle(IcePalette.inkTertiary)
                                            }
                                            .padding(.horizontal, 16)
                                            .padding(.vertical, 12)
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)

                                        if idx < stocks.count - 1 {
                                            IceHairline(insetLeading: 64)
                                        }
                                    }
                                }
                                .padding(.bottom, 4)
                                .icePaperCard(cornerRadius: 20, padding: 0)
                                .padding(.horizontal, 16)
                            }

                            if let segments = result?.segments, !segments.isEmpty {
                                VStack(alignment: .leading, spacing: 0) {
                                    sectionLabel("AI 产业链环节")
                                    ForEach(Array(segments.enumerated()), id: \.element.id) { idx, seg in
                                        Button {
                                            dismiss()
                                            store.openSegment(seg.segment)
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
                                            .padding(.horizontal, 16)
                                            .padding(.vertical, 12)
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)

                                        if idx < segments.count - 1 {
                                            IceHairline(insetLeading: 16)
                                        }
                                    }
                                }
                                .padding(.bottom, 4)
                                .icePaperCard(cornerRadius: 20, padding: 0)
                                .padding(.horizontal, 16)
                            }

                            if let digests = result?.digests, !digests.isEmpty {
                                VStack(alignment: .leading, spacing: 0) {
                                    sectionLabel("关联冰析")
                                    ForEach(Array(digests.enumerated()), id: \.element.id) { idx, d in
                                        Button {
                                            dismiss()
                                            store.openDigest(d.slug)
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
                                            .padding(.horizontal, 16)
                                            .padding(.vertical, 12)
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)

                                        if idx < digests.count - 1 {
                                            IceHairline(insetLeading: 16)
                                        }
                                    }
                                }
                                .padding(.bottom, 4)
                                .icePaperCard(cornerRadius: 20, padding: 0)
                                .padding(.horizontal, 16)
                            }

                            if searchFailed {
                                Label("search.unavailable", systemImage: "wifi.exclamationmark")
                                    .font(.footnote)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .padding(16)
                            } else if !isSearching,
                               LocalSymbolResolver.resolve(trimmed) == nil,
                               (result?.stocks.isEmpty ?? true),
                               (result?.segments.isEmpty ?? true),
                               (result?.digests.isEmpty ?? true) {
                                ContentUnavailableView(
                                    "未找到「\(trimmed)」",
                                    systemImage: "magnifyingglass",
                                    description: Text("请尝试美股代码、中文简称或 AI 产业链环节名")
                                )
                                .padding(.vertical, 48)
                            }
                        }
                    }
                    .padding(.bottom, 22)
                }
                .scrollDismissesKeyboard(.interactively)
                .scrollIndicators(.hidden)
                .background(IcePalette.canvas)
            }
            .background(IcePalette.canvas.ignoresSafeArea())
            .toolbarVisibility(.hidden, for: .navigationBar)
            .onAppear {
                isFieldFocused = true
            }
            .task(id: query) {
                await search(query)
            }
        }
    }

    private func sectionLabel(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.bold))
            .foregroundStyle(IcePalette.inkTertiary)
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 4)
    }

    private func search(_ raw: String) async {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        result = nil
        searchFailed = false
        isSearching = !trimmed.isEmpty
        guard isSearching else { return }
        do {
            try await Task.sleep(for: .milliseconds(220))
            let matches = try await store.api.search(query: trimmed)
            try Task.checkCancellation()
            guard raw == query else { return }
            result = matches
        } catch {
            guard !Task.isCancelled, raw == query else { return }
            searchFailed = true
        }
        isSearching = false
    }
}
