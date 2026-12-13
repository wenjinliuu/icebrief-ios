import SwiftUI

struct DigestListView: View {
    @Bindable var store: AppStore
    @State private var selectedCategory = "all"
    @State private var listData: DigestListResponseDTO?
    @State private var loadState: LoadState = .idle
    @State private var activeSlug: String?
    @Namespace private var categoryNS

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
                    LazyVStack(alignment: .leading, spacing: 20) {
                        dailyReportsQuickRail

                        liquidCategoryStrip

                        if loadState.isLoading && listData == nil {
                            ProgressView("正在同步冰析刊物…")
                                .font(.footnote)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 44)
                        } else if let err = loadState.errorMessage, listData == nil {
                            errorCard(err)
                        } else if let items = listData?.items, !items.isEmpty {
                            // 杂志头版主推（第一篇）
                            if let lead = items.first {
                                Button {
                                    activeSlug = lead.slug
                                } label: {
                                    leadCoverCard(lead)
                                }
                                .iceCrystallinePress()
                            }

                            // 其余刊物开放式精排流（告别厚重堆叠卡片）
                            if items.count > 1 {
                                VStack(alignment: .leading, spacing: 11) {
                                    IceSectionHeader(
                                        "近期冰析",
                                        trailingTitle: listData.map { "共 \($0.total) 篇" }
                                    )

                                    VStack(spacing: 0) {
                                        let rest = Array(items.dropFirst())
                                        ForEach(Array(rest.enumerated()), id: \.element.id) { idx, item in
                                            Button {
                                                activeSlug = item.slug
                                            } label: {
                                                editorialDigestRow(item)
                                            }
                                            .buttonStyle(.plain)

                                            if idx < rest.count - 1 {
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
                        } else {
                            emptyPublicWhitelistCard
                        }

                        Text(listData?.disclaimer ?? AppConfig.complianceDisclaimer)
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkTertiary)
                            .lineSpacing(3)
                            .padding(.horizontal, 2)
                            .padding(.bottom, 18)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                }
                .scrollIndicators(.hidden)
                .scrollEdgeEffectStyle(.soft, for: .all)
                .refreshable {
                    await load(forceRefresh: true)
                    await store.loadReports(forceRefresh: true)
                }
            }
            .navigationTitle("冰析")
            .toolbarTitleDisplayMode(.large)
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

    // MARK: - Daily Reports Strip

    private var dailyReportsQuickRail: some View {
        VStack(alignment: .leading, spacing: 10) {
            IceSectionHeader("每日完整报告", trailingTitle: "支持 2× 导出")

            HStack(spacing: 9) {
                ForEach(DailyReportKind.allCases) { kind in
                    let ch = store.dailyReports.first(where: { $0.kind == kind.rawValue })
                        ?? store.today?.dailyReports?.first(where: { $0.kind == kind.rawValue })
                    let accent = IcePalette.accentColor(kind.rawValue)
                    Button {
                        store.openDailyReport(kind: kind, date: ch?.latestDate)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: kind.systemImage)
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(accent)
                                .frame(width: 28, height: 28)
                                .background(accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            VStack(alignment: .leading, spacing: 1.5) {
                                Text(kind.shortTitle)
                                    .font(.footnote.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                    .lineLimit(1)
                                Text(ch?.latestDate.map { String($0.suffix(5)) } ?? "最新")
                                    .font(.system(size: 11, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(accent)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 10)
                        .background {
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .fill(Color.white)
                                .shadow(color: Color(red: 13 / 255, green: 48 / 255, blue: 88 / 255).opacity(0.035), radius: 6, x: 0, y: 2)
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .strokeBorder(accent.opacity(0.22), lineWidth: 0.75)
                        )
                    }
                    .iceCrystallinePress()
                }
            }
        }
    }

    // MARK: - iOS 26 Liquid Glass Category Rail

    private var liquidCategoryStrip: some View {
        let categories = listData?.categories ?? defaultCategories
        return ScrollView(.horizontal) {
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(categories) { cat in
                        let isSel = selectedCategory == cat.id
                        Button {
                            withAnimation(IceSpring.liquid) {
                                selectedCategory = cat.id
                            }
                        } label: {
                            Text(cat.label)
                                .font(.footnote.weight(isSel ? .bold : .medium))
                                .foregroundStyle(isSel ? Color.white : IcePalette.inkSecondary)
                                .padding(.horizontal, 15)
                                .frame(minHeight: 35)
                                .glassEffect(
                                    isSel
                                        ? .regular.tint(IcePalette.sky).interactive()
                                        : .regular.interactive(),
                                    in: .capsule
                                )
                                .glassEffectID(cat.id, in: categoryNS)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: selectedCategory)
    }

    // MARK: - Editorial Lead Cover & Stream Rows

    private func leadCoverCard(_ item: DigestSummaryDTO) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    IcePillBadge(item.categoryLabel, color: IcePalette.sky)
                    Text(item.date)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.inkTertiary)
                    Spacer(minLength: 2)
                    if store.isBookmarked(item.slug) {
                        Image(systemName: "bookmark.fill")
                            .font(.footnote)
                            .foregroundStyle(IcePalette.sky)
                    }
                }

                Text(item.title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)

                if !item.subtitle.isEmpty {
                    Text(item.subtitle)
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(3)
                        .lineLimit(2)
                }

                HStack(spacing: 6) {
                    if !item.hero.isEmpty {
                        IcePillBadge(item.hero, color: IcePalette.toneColor(item.heroTone))
                    }
                    ForEach(item.tickers.prefix(3), id: \.self) { sym in
                        Text(sym)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(IcePalette.inkSecondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3.5)
                            .iceSubTile(cornerRadius: 7)
                    }
                }
            }

            if let raw = item.thumbUrl, let thumbURL = URL(string: raw) {
                posterThumbnail(url: thumbURL, width: 88, height: 118)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceHeroCard(cornerRadius: 24, padding: 18)
    }

    private func editorialDigestRow(_ item: DigestSummaryDTO) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Text(item.categoryLabel)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(IcePalette.sky)
                    Text("·")
                        .foregroundStyle(IcePalette.inkTertiary)
                    Text(item.date)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.inkTertiary)
                    Spacer(minLength: 4)
                    if store.isBookmarked(item.slug) {
                        Image(systemName: "bookmark.fill")
                            .font(.caption)
                            .foregroundStyle(IcePalette.sky)
                    }
                }

                Text(item.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)

                if !item.subtitle.isEmpty {
                    Text(item.subtitle)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(2.5)
                        .lineLimit(2)
                }

                if !item.hero.isEmpty || !item.tickers.isEmpty {
                    HStack(spacing: 6) {
                        if !item.hero.isEmpty {
                            IcePillBadge(item.hero, color: IcePalette.toneColor(item.heroTone))
                        }
                        ForEach(item.tickers.prefix(3), id: \.self) { sym in
                            Text(sym)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                    }
                }
            }

            if let raw = item.thumbUrl, let thumbURL = URL(string: raw) {
                posterThumbnail(url: thumbURL, width: 72, height: 94)
            }
        }
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func posterThumbnail(url: URL, width: CGFloat, height: CGFloat) -> some View {
        AsyncImage(url: url) { phase in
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
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(IcePalette.hairline, lineWidth: 0.75)
        )
    }

    private var emptyPublicWhitelistCard: some View {
        ContentUnavailableView(
            "公开白名单刊物待发布",
            systemImage: "checkmark.shield",
            description: Text("冰块简报严格执行公开内容白名单机制，仅展示显式标记为公开授权的原创观点与合规编译专题。")
        )
        .padding(.vertical, 28)
    }

    private func errorCard(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("冰析列表加载失败")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(IcePalette.coral)
            Text(message)
                .font(.footnote)
                .foregroundStyle(IcePalette.inkSecondary)
            Button("重试") {
                Task { await load(forceRefresh: true) }
            }
            .buttonStyle(.glassProminent)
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
