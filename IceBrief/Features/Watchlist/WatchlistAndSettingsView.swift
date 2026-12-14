import AuthenticationServices
import StoreKit
import SwiftUI

struct WatchlistAndSettingsView: View {
    @Bindable var store: AppStore

    @State private var newTickerInput = ""
    @State private var showBYOKSheet = false
    @State private var showPaywall = false
    @State private var showDeleteConfirm = false
    @State private var activeLegalURL: IdentifiableURL?
    @State private var statusBanner: String?
    @State private var addTickerPulse = 0
    @State private var byokSummary: String = "未配置"

    private let languageOptions: [IceLiquidSegmentedBar<NewsLanguageMode>.Option] =
        NewsLanguageMode.allCases.map { .init(id: $0, title: $0.label) }

    var body: some View {
        NavigationStack {
            ZStack {
                IceFrostBackground()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 22) {
                        if let statusBanner {
                            HStack(spacing: 10) {
                                Image(systemName: "info.circle.fill")
                                    .foregroundStyle(IcePalette.sky)
                                Text(statusBanner)
                                    .font(.footnote)
                                    .foregroundStyle(IcePalette.ink)
                                Spacer()
                                Button("知道了") {
                                    withAnimation(IceSpring.crisp) {
                                        self.statusBanner = nil
                                    }
                                }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(IcePalette.sky)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .background(IcePalette.sky.opacity(0.08), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }

                        watchlistSection
                        followedSegmentsSection
                        bookmarksSection
                        subscriptionStage
                        accountSection
                        preferencesSection
                        complianceSection

                        Text(AppConfig.complianceDisclaimer)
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
            }
            .navigationTitle("自选")
            .toolbarTitleDisplayMode(.large)
            .sheet(isPresented: $showBYOKSheet) {
                BYOKConfigSheet {
                    Task {
                        byokSummary = await BYOKMarketClient.shared.multiConfig().statusSummary
                    }
                }
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(28)
            }
            .task {
                byokSummary = await BYOKMarketClient.shared.multiConfig().statusSummary
            }
            .sheet(isPresented: $showPaywall) {
                ProSubscriptionSheet(storeKit: store.storeKit) { url in
                    showPaywall = false
                    activeLegalURL = IdentifiableURL(url)
                }
                .presentationCornerRadius(28)
            }
            .sheet(item: $activeLegalURL) { item in
                SafariSheetView(url: item.url)
                    .ignoresSafeArea()
            }
            .alert("确认彻底删除云端账号？", isPresented: $showDeleteConfirm) {
                Button("取消", role: .cancel) {}
                Button("永久删除账号", role: .destructive) {
                    Task {
                        let ok = await store.auth.deleteAccount()
                        withAnimation(IceSpring.crisp) {
                            statusBanner = ok
                                ? "已彻底删除云端账号与同步数据，当前已切换为游客模式。"
                                : (store.auth.errorMessage ?? "删除账号失败，请稍后重试")
                        }
                    }
                }
            } message: {
                Text("将立即清除 Cloudflare D1 中的账号档案、云端自选、收藏与推送绑定记录，操作不可恢复。您的本机自选数据可继续以游客模式使用。")
            }
        }
    }

    // MARK: - 1. Watchlist

    private var watchlistSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("我的自选 · \(store.watchlist.count)", trailingTitle: "iCloud 自动同步")

            VStack(spacing: 0) {
                // 添加输入框
                HStack(spacing: 10) {
                    TextField("添加代码（如 NVDA、2330、台积电）", text: $newTickerInput)
                        .font(.subheadline)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .onSubmit(addTicker)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 38)
                        .iceSubTile(cornerRadius: 12)

                    Button(action: addTicker) {
                        Text("添加")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 38)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(newTickerInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? IcePalette.inkTertiary.opacity(0.45) : IcePalette.sky)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(newTickerInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.vertical, 12)
                .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: addTickerPulse)

                IceHairline()

                if store.watchlist.isEmpty {
                    Text("暂无自选股，添加后将在「今日」首页顶部自选雷达中实时聚合异动与目标价更新。")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(3)
                        .padding(.vertical, 14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ForEach(Array(store.watchlist.enumerated()), id: \.element) { idx, sym in
                        HStack(spacing: 11) {
                            Button {
                                store.openStock(sym)
                            } label: {
                                HStack(spacing: 11) {
                                    StockLogoView(symbol: sym, size: 34)
                                    Text(sym)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(IcePalette.ink)
                                    Spacer()
                                    Text("全息")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(IcePalette.sky)
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(IcePalette.inkTertiary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                withAnimation(IceSpring.crisp) {
                                    store.removeWatchlist(at: IndexSet(integer: idx))
                                }
                            } label: {
                                Image(systemName: "minus.circle")
                                    .font(.subheadline)
                                    .foregroundStyle(IcePalette.inkTertiary)
                                    .frame(width: 34, height: 34)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("移除 \(sym)")
                        }
                        .padding(.vertical, 9)

                        if idx < store.watchlist.count - 1 {
                            IceHairline(insetLeading: 45)
                        }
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

    private func addTicker() {
        guard let added = store.addWatchlistSymbol(newTickerInput) else {
            withAnimation(IceSpring.crisp) {
                statusBanner = "无法识别该股票代码，请输入美股代码或常见简称（如 NVDA / 2330）。"
            }
            return
        }
        newTickerInput = ""
        addTickerPulse += 1
        withAnimation(IceSpring.crisp) {
            statusBanner = "已加入自选：\(added)"
        }
    }

    // MARK: - 2. Followed AI Chain Segments

    private var followedSegmentsSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader(
                "关注的产业链环节 · \(store.followedSegments.count)",
                trailingTitle: "去探索增选"
            ) {
                store.activeExploreTab = 0
                store.selectedTab = .explore
            }

            VStack(spacing: 0) {
                if store.followedSegments.isEmpty {
                    Button {
                        store.activeExploreTab = 0
                        store.selectedTab = .explore
                    } label: {
                        HStack {
                            Text("去探索页点亮关注的 AI 产业链环节（如光模块、存储、晶圆代工）")
                                .font(.footnote)
                                .foregroundStyle(IcePalette.sky)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(IcePalette.inkTertiary)
                        }
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(.plain)
                } else {
                    ForEach(Array(store.followedSegments.enumerated()), id: \.element) { idx, seg in
                        HStack(spacing: 10) {
                            Button {
                                store.openSegment(seg)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "star.fill")
                                        .font(.caption)
                                        .foregroundStyle(IcePalette.amber)
                                    Text(seg)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(IcePalette.ink)
                                    Spacer()
                                    Text("联动今日")
                                        .font(.caption)
                                        .foregroundStyle(IcePalette.inkTertiary)
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(IcePalette.inkTertiary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                withAnimation(IceSpring.crisp) {
                                    store.removeFollowedSegments(at: IndexSet(integer: idx))
                                }
                            } label: {
                                Image(systemName: "minus.circle")
                                    .font(.subheadline)
                                    .foregroundStyle(IcePalette.inkTertiary)
                                    .frame(width: 34, height: 34)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("取消关注 \(seg)")
                        }
                        .padding(.vertical, 9)

                        if idx < store.followedSegments.count - 1 {
                            IceHairline()
                        }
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

    // MARK: - 3. Bookmarked Digests

    private var bookmarksSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("收藏的冰析")

            VStack(spacing: 0) {
                if store.bookmarkedSlugs.isEmpty {
                    Text("在「冰析」文章阅读页点击收藏后，会同步保存在这里。")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .padding(.vertical, 14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ForEach(Array(store.bookmarkedSlugs.enumerated()), id: \.element) { idx, slug in
                        Button {
                            store.activeDigestSlug = slug
                            store.selectedTab = .digest
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "bookmark.fill")
                                    .font(.caption)
                                    .foregroundStyle(IcePalette.sky)
                                Text(slug)
                                    .font(.subheadline)
                                    .foregroundStyle(IcePalette.ink)
                                    .lineLimit(1)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(IcePalette.inkTertiary)
                            }
                            .padding(.vertical, 12)
                        }
                        .buttonStyle(.plain)

                        if idx < store.bookmarkedSlugs.count - 1 {
                            IceHairline()
                        }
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

    // MARK: - 4. IceBrief Pro Optical Hero Card

    private var subscriptionStage: some View {
        Button {
            showPaywall = true
        } label: {
            HStack(spacing: 14) {
                LivingIceCoreView(
                    temperature: store.storeKit.isProActive ? 7.5 : 11.5,
                    iceDepth: 88,
                    crackCount: 0,
                    size: 56,
                    animated: false
                )

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(store.storeKit.isProActive ? "IceBrief Pro 生效中" : "升级 IceBrief Pro")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                        IcePillBadge(
                            store.storeKit.isProActive ? "已解锁" : "7 天试用",
                            color: store.storeKit.isProActive ? IcePalette.sage : IcePalette.sky
                        )
                    }
                    Text(
                        store.storeKit.isProActive
                            ? "已解锁全部个股全息、30 日冰层剖面与完整冰析长图"
                            : "月付 / 年付灵活订阅 · 随时可在 Apple ID 设置取消"
                    )
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(IcePalette.sky)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceHeroCard(cornerRadius: 22, padding: 16)
        }
        .iceCrystallinePress()
    }

    // MARK: - 5. Guest + Optional Apple / Google Sign-In + Delete Account

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("账号与云端同步", trailingTitle: "可选")

            VStack(alignment: .leading, spacing: 12) {
                if let user = store.auth.currentUser {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(user.nickname ?? user.email ?? "已登录用户")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(IcePalette.ink)
                            Text("登录方式：\(user.provider == "apple" ? "Sign in with Apple" : "Google Sign-In")")
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                        Spacer()
                        IcePillBadge("云端已同步", color: IcePalette.sage)
                    }

                    IceHairline()

                    HStack(spacing: 10) {
                        Button("立即同步") {
                            Task {
                                await store.auth.pushState(
                                    watchlist: store.watchlist,
                                    bookmarks: store.bookmarkedSlugs,
                                    followedSegments: store.followedSegments,
                                    pushRules: store.pushRules
                                )
                                withAnimation(IceSpring.crisp) {
                                    statusBanner = "已同步至云端。"
                                }
                            }
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(IcePalette.sky)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .iceSubTile(cornerRadius: 11)
                        .buttonStyle(.plain)

                        Button("退出登录") {
                            store.auth.signOut()
                            withAnimation(IceSpring.crisp) {
                                statusBanner = "已退出账号，切换为本地/iCloud 游客模式。"
                            }
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(IcePalette.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .iceSubTile(cornerRadius: 11)
                        .buttonStyle(.plain)
                    }

                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Text("删除账号（清除全部云端数据）")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(IcePalette.coral)
                            .frame(maxWidth: .infinity, minHeight: 38)
                            .background(IcePalette.coral.opacity(0.08), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("delete_account_button")
                } else {
                    Text("游客免登录即可浏览公开首页、探索与精选冰析。可选登录 Apple 或 Google 账号，自动合并本机自选并开启跨设备云同步。")
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                        .lineSpacing(3)

                    SignInWithAppleButton(.signIn) { request in
                        request.requestedScopes = [.fullName, .email]
                    } onCompletion: { result in
                        Task {
                            if let merged = await store.auth.handleAppleAuthorization(
                                result,
                                mergeWatchlist: store.watchlist,
                                mergeBookmarks: store.bookmarkedSlugs,
                                mergeFollowedSegments: store.followedSegments
                            ) {
                                store.applyMergedCloudState(merged)
                                withAnimation(IceSpring.crisp) {
                                    statusBanner = "Apple 登录成功，已合并自选。"
                                }
                            } else if let err = store.auth.errorMessage {
                                withAnimation(IceSpring.crisp) {
                                    statusBanner = err
                                }
                            }
                        }
                    }
                    .signInWithAppleButtonStyle(.black)
                    .frame(height: 46)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))

                    Button {
                        Task {
                            if let merged = await store.auth.signInWithGoogle(
                                mergeWatchlist: store.watchlist,
                                mergeBookmarks: store.bookmarkedSlugs,
                                mergeFollowedSegments: store.followedSegments
                            ) {
                                store.applyMergedCloudState(merged)
                                withAnimation(IceSpring.crisp) {
                                    statusBanner = "Google 登录成功，已合并自选。"
                                }
                            } else if let err = store.auth.errorMessage {
                                withAnimation(IceSpring.crisp) {
                                    statusBanner = err
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "g.circle.fill")
                                .font(.body.weight(.bold))
                            Text("使用 Google 登录")
                                .font(.subheadline.weight(.semibold))
                        }
                        .foregroundStyle(IcePalette.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(IcePalette.hairline, lineWidth: 0.9)
                        )
                    }
                    .iceCrystallinePress()
                    .disabled(store.auth.isBusy)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 20, padding: 16)
        }
    }

    // MARK: - 6. Reading Language, Push & BYOK

    private var preferencesSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("偏好、推送与 BYOK 行情")

            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("重要新闻显示语言")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(IcePalette.inkSecondary)
                    IceLiquidSegmentedBar(
                        selection: $store.newsLanguageMode,
                        options: languageOptions
                    )
                }

                IceHairline()

                VStack(spacing: 12) {
                    Toggle("自选雷达推送提醒", isOn: $store.pushRules.enabled)
                        .font(.subheadline.weight(.medium))
                        .tint(IcePalette.sky)
                        .onChange(of: store.pushRules.enabled) { _, enabled in
                            if enabled {
                                Task {
                                    let ok = await store.push.requestAuthorizationAndRegister()
                                    if !ok {
                                        withAnimation(IceSpring.crisp) {
                                            statusBanner = "系统未授予通知权限，可在 iOS 设置中开启。"
                                        }
                                    }
                                }
                            }
                        }

                    if store.pushRules.enabled {
                        Toggle("盘前焦点异动", isOn: $store.pushRules.premarketDigest)
                            .font(.subheadline)
                            .tint(IcePalette.sky)
                        Toggle("期权强异动放量", isOn: $store.pushRules.optionSurge)
                            .font(.subheadline)
                            .tint(IcePalette.sky)
                        Toggle("外资公开目标价调整", isOn: $store.pushRules.ratingChange)
                            .font(.subheadline)
                            .tint(IcePalette.sky)
                        HStack {
                            Text("免打扰时段")
                                .font(.subheadline)
                                .foregroundStyle(IcePalette.ink)
                            Spacer()
                            Text("\(store.pushRules.quietHoursStart) – \(store.pushRules.quietHoursEnd)")
                                .font(.footnote.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                    }
                }

                IceHairline()

                Button {
                    showBYOKSheet = true
                } label: {
                    HStack {
                        Label("Multi-BYOK 个人行情 Key", systemImage: "key.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(IcePalette.ink)
                        Spacer()
                        Text(byokSummary)
                            .font(.caption.weight(byokSummary == "未配置" ? .regular : .semibold))
                            .foregroundStyle(byokSummary == "未配置" ? IcePalette.inkTertiary : IcePalette.aqua)
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(IcePalette.inkTertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceGlassCard(cornerRadius: 20, padding: 16)
        }
    }

    // MARK: - 7. Compliance & Support

    private var complianceSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            IceSectionHeader("合规与支持")

            VStack(spacing: 0) {
                legalRow("隐私政策（Privacy Policy）", url: AppConfig.privacyPolicyURL)
                IceHairline()
                legalRow("服务条款（Terms of Service）", url: AppConfig.termsOfServiceURL)
                IceHairline()
                legalRow("技术支持与联系我们", url: AppConfig.supportURL)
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

    private func legalRow(_ title: String, url: URL) -> some View {
        Button {
            activeLegalURL = IdentifiableURL(url)
        } label: {
            HStack {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(IcePalette.inkTertiary)
            }
            .padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - StoreKit 2 Pro Subscription Paywall Sheet (Optical Ice Edition)

struct ProSubscriptionSheet: View {
    @Bindable var storeKit: StoreKitManager
    let onOpenLegalURL: (URL) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                IceFrostBackground(temperature: 8.0)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                IcePillBadge("ICEBRIEF PRO · 7 天免费试用", color: IcePalette.sky)
                                Spacer()
                                LivingIceCoreView(temperature: 8.0, iceDepth: 92, crackCount: 0, size: 64, animated: true)
                            }
                            Text("更深一层的冷静市场视角")
                                .font(.title2.weight(.bold))
                                .foregroundStyle(IcePalette.ink)
                            Text("完整解锁个股 30 日期权异动序列、外资公开目标价全历史、30 日冰层剖面走势与全部公开原创冰析 2× 长图导出。")
                                .font(.subheadline)
                                .foregroundStyle(IcePalette.inkSecondary)
                                .lineSpacing(4)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .iceHeroCard(cornerRadius: 24, padding: 20)

                        if storeKit.isLoading && storeKit.products.isEmpty {
                            ProgressView("正在读取 App Store 订阅方案…")
                                .font(.footnote)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 28)
                        } else if storeKit.products.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("订阅方案待 App Store Connect 上架同步")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                Text("计划提供月度（\(AppConfig.proMonthlyProductID)）与年度（\(AppConfig.proYearlyProductID)）自动续期订阅，新订阅含 7 天免费试用。")
                                    .font(.footnote)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .lineSpacing(3)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .iceGlassCard()
                        } else {
                            VStack(spacing: 11) {
                                ForEach(storeKit.products, id: \.id) { product in
                                    Button {
                                        Task { await storeKit.purchase(product) }
                                    } label: {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 4) {
                                                HStack(spacing: 6) {
                                                    Text(product.displayName)
                                                        .font(.headline.weight(.bold))
                                                        .foregroundStyle(IcePalette.ink)
                                                    if let trial = storeKit.trialDescription(for: product) {
                                                        IcePillBadge(trial, color: IcePalette.sage)
                                                    }
                                                }
                                                Text(product.description)
                                                    .font(.caption)
                                                    .foregroundStyle(IcePalette.inkSecondary)
                                            }
                                            Spacer()
                                            Text(product.displayPrice)
                                                .font(.headline.weight(.bold))
                                                .monospacedDigit()
                                                .foregroundStyle(IcePalette.sky)
                                        }
                                        .iceGlassCard(cornerRadius: 18, padding: 16)
                                    }
                                    .iceCrystallinePress()
                                    .disabled(storeKit.isLoading)
                                }
                            }
                        }

                        if let msg = storeKit.statusMessage {
                            Text(msg)
                                .font(.footnote)
                                .foregroundStyle(IcePalette.sky)
                                .padding(.horizontal, 4)
                        }

                        Button {
                            Task { await storeKit.restorePurchases() }
                        } label: {
                            Text("恢复购买")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(.glass)
                        .tint(IcePalette.sky)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("订阅确认后将由您的 Apple ID 账户扣款；若未在当前周期结束前至少 24 小时取消，订阅将自动续期。您可随时在设备「设置 → Apple ID → 订阅」中管理或取消。")
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkTertiary)
                                .lineSpacing(3)
                            HStack(spacing: 16) {
                                Button("隐私政策") { onOpenLegalURL(AppConfig.privacyPolicyURL) }
                                Button("服务条款") { onOpenLegalURL(AppConfig.termsOfServiceURL) }
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.sky)
                        }
                        .padding(.horizontal, 4)
                    }
                    .padding(18)
                }
                .scrollIndicators(.hidden)
                .scrollEdgeEffectStyle(.soft, for: .all)
            }
            .navigationTitle("IceBrief Pro")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .task {
                if storeKit.products.isEmpty {
                    await storeKit.refreshProducts()
                }
            }
        }
    }
}
