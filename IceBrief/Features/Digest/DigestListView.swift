import SwiftUI

struct DigestListView: View {
    @Bindable var store: AppStore
    @State private var selectedCategory = "all"
    @State private var displayedCategory: String?
    @State private var listData: DigestListResponseDTO?
    @State private var loadState: LoadState = .idle

    private let defaultCategories: [DigestCategoryDTO] = [
        DigestCategoryDTO(id: "all", label: "全部"),
        DigestCategoryDTO(id: "original", label: "原创观点"),
        DigestCategoryDTO(id: "curated_digest", label: "海外编译"),
        DigestCategoryDTO(id: "chain_brief", label: "产业链"),
        DigestCategoryDTO(id: "macro_note", label: "宏观"),
    ]

    var body: some View {
        NavigationStack(path: $store.digestPath) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    dailyReportsQuickRail
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, 14)

                    IceHairline()

                    categoryStrip
                        .padding(.vertical, 12)

                    if loadState.isLoading && listData == nil {
                        ProgressView("正在同步冰析刊物…")
                            .font(.footnote)
                            .foregroundStyle(IcePalette.inkSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 56)
                    } else if let err = loadState.errorMessage, listData == nil {
                        errorView(err)
                    } else if let items = listData?.items, !items.isEmpty {
                        if let lead = items.first {
                            Button {
                                store.digestPath.append(DigestRoute(lead.slug))
                            } label: {
                                leadEditorialCover(lead)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("digest_lead")
                        }

                        if items.count > 1 {
                            IceSectionBand()
                            VStack(alignment: .leading, spacing: 0) {
                                IceSectionHeader(
                                    "近期冰析",
                                    accent: .orchid,
                                    trailingTitle: listData.map { "共 \($0.total) 篇" }
                                )
                                .padding(.horizontal, 16)
                                .padding(.top, 16)
                                .padding(.bottom, 6)

                                let rest = Array(items.dropFirst())
                                ForEach(Array(rest.enumerated()), id: \.element.id) { idx, item in
                                    Button {
                                        store.digestPath.append(DigestRoute(item.slug))
                                    } label: {
                                        editorialDigestRow(item)
                                    }
                                    .buttonStyle(.plain)

                                    if idx < rest.count - 1 {
                                        IceHairline(insetLeading: 16)
                                    }
                                }
                            }
                            .padding(.bottom, 8)
                        }
                    } else {
                        ContentUnavailableView(
                            "公开白名单刊物待发布",
                            systemImage: "checkmark.shield",
                            description: Text("冰块简报严格执行公开内容白名单机制，仅展示显式标记为公开授权的原创观点与合规编译专题。")
                        )
                        .padding(.vertical, 48)
                    }

                    Text(listData?.disclaimer ?? AppConfig.complianceDisclaimer)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                        .lineSpacing(3)
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, 24)
                }
            }
            .background(Color.white.ignoresSafeArea())
            .scrollIndicators(.hidden)
            .refreshable {
                await load(forceRefresh: true)
                await store.loadReports(forceRefresh: true)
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
                    store.digestPath.append(DigestRoute(slug))
                }
            }
            .navigationDestination(for: DigestRoute.self) { route in
                DigestReaderView(slug: route.slug, store: store)
            }
            .navigationDestination(for: StockRoute.self) { route in
                StockHubView(symbol: route.symbol, store: store)
            }
            .navigationDestination(for: CrossAssetRoute.self) { route in
                CrossAssetDetailView(route: route, store: store)
            }
        }
    }

    // MARK: - Daily Reports Quick Rail (3 Same-Hue Mist Tiles)

    private var dailyReportsQuickRail: some View {
        VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader("每日完整报告", accent: .sky, trailingTitle: "支持 2× 导出")

            HStack(spacing: 9) {
                ForEach(DailyReportKind.allCases) { kind in
                    let ch = store.dailyReports.first(where: { $0.kind == kind.rawValue })
                        ?? store.today?.dailyReports?.first(where: { $0.kind == kind.rawValue })
                    let hue = IcePalette.hue(forReport: kind)
                    Button {
                        store.openDailyReport(kind: kind, date: ch?.latestDate)
                    } label: {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 7) {
                                ReportGlyph(kind: kind)
                                reportLabel(kind, date: ch?.latestDate, hue: hue)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            VStack(spacing: 6) {
                                ReportGlyph(kind: kind)
                                reportLabel(kind, date: ch?.latestDate, hue: hue)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                        .iceMistCard(hue: hue, cornerRadius: 14, padding: 9)
                        .contentShape(Rectangle())
                    }
                    .iceCrystallinePress()
                }
            }
        }
    }

    private func reportLabel(_ kind: DailyReportKind, date: String?, hue: IceHue) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(kind.shortTitle)
                .font(.caption.bold())
                .foregroundStyle(IcePalette.ink)
            Text(date.map { String($0.suffix(5)) } ?? "最新")
                .font(.caption2.monospacedDigit().weight(.bold))
                .foregroundStyle(hue.ink)
        }
    }

    // MARK: - Same-Hue Ice-Blue Gradient Category Strip

    private var categoryStrip: some View {
        let categories = listData?.categories ?? defaultCategories
        return ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(categories) { cat in
                    let isSel = selectedCategory == cat.id
                    Button {
                        withAnimation(IceSpring.crisp) {
                            selectedCategory = cat.id
                        }
                    } label: {
                        Text(cat.label)
                            .font(.footnote.weight(isSel ? .bold : .medium))
                            .foregroundStyle(isSel ? Color.white : IcePalette.inkSecondary)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 36)
                            .contentShape(Rectangle())
                            .background {
                                if isSel {
                                    Capsule(style: .continuous)
                                        .fill(IcePalette.primaryPillGradient)
                                        .shadow(color: IceHue.sky.mark.opacity(0.22), radius: 6, x: 0, y: 2)
                                } else {
                                    Capsule(style: .continuous)
                                        .fill(IcePalette.subSurface)
                                }
                            }
                            .overlay {
                                if !isSel {
                                    Capsule(style: .continuous)
                                        .strokeBorder(IcePalette.hairline, lineWidth: 0.7)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSel ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: selectedCategory)
    }

    // MARK: - Editorial Lead Cover & Stream Rows

    private func leadEditorialCover(_ item: DigestSummaryDTO) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 9) {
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
                    .lineSpacing(3)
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
                            .padding(.vertical, 3)
                            .iceSubTile(cornerRadius: 7)
                    }
                }
            }

            if let raw = item.thumbUrl, let thumbURL = URL(string: raw) {
                posterThumbnail(url: thumbURL, width: 92, height: 122)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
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
                posterThumbnail(url: thumbURL, width: 74, height: 96)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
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
                .strokeBorder(IcePalette.cardBorder, lineWidth: 0.8)
        )
    }

    private func errorView(_ message: String) -> some View {
        VStack(spacing: 12) {
            ContentUnavailableView(
                "冰析列表加载失败",
                systemImage: "wifi.exclamationmark",
                description: Text(message)
            )
            Button("重试") {
                Task { await load(forceRefresh: true) }
            }
            .buttonStyle(.borderedProminent)
            .tint(IcePalette.sky)
        }
        .padding(.vertical, 44)
    }

    private func load(forceRefresh: Bool) async {
        let category = selectedCategory
        if displayedCategory != category || listData == nil {
            displayedCategory = category
            listData = nil
            loadState = .loading
            if let cached = await store.api.cachedDigests(category: category) {
                guard !Task.isCancelled, category == selectedCategory else { return }
                listData = cached
                loadState = .loaded(isStale: false)
            }
        }
        do {
            let res = try await store.api.fetchDigests(category: category, forceRefresh: forceRefresh)
            guard !Task.isCancelled, category == selectedCategory else { return }
            listData = res.value
            store.registerDigests(res.value.items)
            loadState = .loaded(isStale: res.isStale)
        } catch {
            guard !Task.isCancelled, category == selectedCategory else { return }
            if listData == nil {
                loadState = .failed(error.localizedDescription)
            }
        }
    }
}
