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
            ZStack {
                IceFrostBackground()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        dailyReportsQuickBar

                        HStack {
                            IcePillBadge("公开冰析刊物 · 完整原版", color: IcePalette.sky)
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
                            ForEach(items) { item in
                                Button {
                                    activeSlug = item.slug
                                } label: {
                                    digestCard(item)
                                }
                                .buttonStyle(.plain)
                            }
                        } else {
                            emptyPublicWhitelistCard
                        }

                        Text(listData?.disclaimer ?? AppConfig.complianceDisclaimer)
                            .font(.caption2)
                            .foregroundStyle(IcePalette.inkSecondary.opacity(0.85))
                            .padding(.horizontal, 4)
                            .padding(.bottom, 12)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
                .scrollIndicators(.hidden)
                .refreshable {
                    await load(forceRefresh: true)
                    await store.loadReports(forceRefresh: true)
                }
            }
            .navigationTitle("冰析")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                await load(forceRefresh: true)
            }
            .task(id: selectedCategory) {
                await load(forceRefresh: false)
                if store.dailyReports.isEmpty {
                    await store.loadReports()
                }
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

    private var dailyReportsQuickBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("每日完整报告")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                Text("支持历史期次与 2× 导出")
                    .font(.caption2)
                    .foregroundStyle(IcePalette.inkSecondary)
            }
            HStack(spacing: 8) {
                ForEach(DailyReportKind.allCases) { kind in
                    let ch = store.dailyReports.first(where: { $0.kind == kind.rawValue })
                        ?? store.today?.dailyReports?.first(where: { $0.kind == kind.rawValue })
                    let accent = IcePalette.accentColor(kind.rawValue)
                    Button {
                        store.openDailyReport(kind: kind, date: ch?.latestDate)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: kind.systemImage)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(accent)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(kind.shortTitle)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                    .lineLimit(1)
                                Text(ch?.latestDate.map { String($0.suffix(5)) } ?? "最新")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(accent)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .background {
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(Color.white)
                                .shadow(color: accent.opacity(0.06), radius: 6, x: 0, y: 2)
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(accent.opacity(0.24), lineWidth: 0.9)
                        )
                    }
                    .buttonStyle(.plain)
                }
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
                                    .fill(isSel ? IcePalette.ink : IcePalette.subSurface)
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(isSel ? Color.clear : IcePalette.hairline, lineWidth: 0.9)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func digestCard(_ item: DigestSummaryDTO) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    IcePillBadge(item.categoryLabel, color: IcePalette.sky)
                    Text(item.date)
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.inkSecondary)
                    Spacer(minLength: 4)
                    if store.isBookmarked(item.slug) {
                        Image(systemName: "bookmark.fill")
                            .font(.caption)
                            .foregroundStyle(IcePalette.sky)
                    }
                }

                Text(item.title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)

                if !item.subtitle.isEmpty {
                    Text(item.subtitle)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(2)
                        .lineLimit(2)
                }

                HStack(spacing: 6) {
                    if !item.hero.isEmpty {
                        IcePillBadge(item.hero, color: IcePalette.toneColor(item.heroTone))
                    }
                    ForEach(item.tickers.prefix(3), id: \.self) { sym in
                        Text(sym)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(IcePalette.inkSecondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .iceSubTile(cornerRadius: 6)
                    }
                    Spacer(minLength: 0)
                }
            }

            // 真实图库原版海报缩略图（若有）
            if let raw = item.thumbUrl, let thumbURL = URL(string: raw) {
                AsyncImage(url: thumbURL) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        ZStack {
                            IcePalette.subSurface
                            Image(systemName: "doc.richtext")
                                .font(.subheadline)
                                .foregroundStyle(IcePalette.sky.opacity(0.6))
                        }
                    }
                }
                .frame(width: 74, height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(IcePalette.hairline, lineWidth: 0.9)
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceGlassCard(cornerRadius: 18, padding: 14)
    }

    private var emptyPublicWhitelistCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("公开白名单刊物待发布", systemImage: "checkmark.shield.fill")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(IcePalette.sage)
            Text("冰块简报严格执行公开内容白名单机制，仅展示显式标记为公开授权的原创观点与合规编译专题，绝不透传任何私有研报原文。")
                .font(.footnote)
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
        if listData == nil {
            if let cached = await store.api.cachedDigests(category: selectedCategory) {
                listData = cached
                loadState = .loaded(isStale: false)
            } else {
                loadState = .loading
            }
        }
        do {
            let res = try await store.api.fetchDigests(category: selectedCategory, forceRefresh: forceRefresh)
            listData = res.value
            loadState = .loaded(isStale: res.isStale)
        } catch {
            if listData == nil {
                loadState = .failed(error.localizedDescription)
            }
        }
    }
}
