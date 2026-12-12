import SwiftUI

struct DigestListView: View {
    @Bindable var store: AppStore
    @State private var selectedCategory = "all"
    @State private var listData: DigestListResponseDTO?
    @State private var loadState: LoadState = .idle
    @State private var activeSlug: String?

    private let defaultCategories: [DigestCategoryDTO] = [
        DigestCategoryDTO(id: "all", label: "全部"),
        DigestCategoryDTO(id: "original", label: "原创观点"),
        DigestCategoryDTO(id: "curated_digest", label: "海外编译"),
        DigestCategoryDTO(id: "chain_brief", label: "产业链"),
        DigestCategoryDTO(id: "macro_note", label: "宏观"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        IcePillBadge("仅展示公开授权内容", color: IcePalette.sage)
                        Spacer()
                        if let total = listData?.total {
                            Text("共 \(total) 篇")
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                    }

                    categoryStrip

                    if loadState.isLoading && listData == nil {
                        ProgressView("正在同步冰析刊物…")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 36)
                    } else if let err = loadState.errorMessage, listData == nil {
                        errorCard(err)
                    } else if let items = listData?.items, !items.isEmpty {
                        VStack(spacing: 12) {
                            ForEach(items) { item in
                                Button {
                                    activeSlug = item.slug
                                } label: {
                                    digestCard(item)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    } else {
                        emptyPublicWhitelistCard
                    }

                    Text(listData?.disclaimer ?? AppConfig.complianceDisclaimer)
                        .font(.caption2)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .padding(.horizontal, 4)
                        .padding(.bottom, 12)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
            .background(IceFrostBackground())
            .navigationTitle("冰析")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                await load(forceRefresh: true)
            }
            .task(id: selectedCategory) {
                await load(forceRefresh: false)
            }
            .onChange(of: store.activeDigestSlug) { _, slug in
                if let slug {
                    store.activeDigestSlug = nil
                    activeSlug = slug
                }
            }
            .navigationDestination(item: $activeSlug) { slug in
                DigestReaderView(slug: slug, store: store)
            }
        }
    }

    private var categoryStrip: some View {
        let categories = listData?.categories ?? defaultCategories
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(categories) { cat in
                    let isSel = selectedCategory == cat.id
                    Button {
                        selectedCategory = cat.id
                    } label: {
                        Text(cat.label)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isSel ? Color.white : IcePalette.ink)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isSel ? IcePalette.ink : Color.white.opacity(0.82))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func digestCard(_ item: DigestSummaryDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                IcePillBadge(item.categoryLabel, color: IcePalette.sky)
                Text(item.date)
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.inkSecondary)
                Spacer()
                if store.isBookmarked(item.slug) {
                    Image(systemName: "bookmark.fill")
                        .font(.caption)
                        .foregroundStyle(IcePalette.sky)
                }
            }

            Text(item.title)
                .font(.headline)
                .foregroundStyle(IcePalette.ink)
                .multilineTextAlignment(.leading)

            if !item.subtitle.isEmpty {
                Text(item.subtitle)
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineLimit(3)
            }

            HStack(spacing: 6) {
                if !item.hero.isEmpty {
                    IcePillBadge(item.hero, color: IcePalette.toneColor(item.heroTone))
                }
                ForEach(item.tickers.prefix(4), id: \.self) { sym in
                    IcePillBadge(sym, color: IcePalette.aqua)
                }
                Spacer()
                Text("阅读 · 2× 长图")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    private var emptyPublicWhitelistCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("公开白名单刊物待发布", systemImage: "checkmark.shield.fill")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(IcePalette.sage)
            Text("冰块简报严格执行公开内容白名单机制，仅展示显式标记为公开授权的原创观点与合规编译专题，绝不透传任何私有研报原文。")
                .font(.footnote)
                .foregroundStyle(IcePalette.inkSecondary)
            Text("新发布公开冰析后，下拉即可同步并支持纯白刊物阅读与 2× 高清长图导出。")
                .font(.caption)
                .foregroundStyle(IcePalette.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    private func errorCard(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("冰析列表加载失败")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(IcePalette.coral)
            Text(message)
                .font(.caption)
                .foregroundStyle(IcePalette.inkSecondary)
            Button("重试") {
                Task { await load(forceRefresh: true) }
            }
            .buttonStyle(.borderedProminent)
            .tint(IcePalette.sky)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard()
    }

    private func load(forceRefresh: Bool) async {
        if listData == nil { loadState = .loading }
        do {
            let res = try await store.api.fetchDigests(category: selectedCategory, forceRefresh: forceRefresh)
            listData = res.value
            loadState = .loaded(isStale: res.isStale)
        } catch {
            loadState = .failed(error.localizedDescription)
        }
    }
}
