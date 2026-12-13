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

    var body: some View {
        NavigationStack {
            List {
                if let statusBanner {
                    Section {
                        HStack(spacing: 8) {
                            Image(systemName: "info.circle.fill")
                                .foregroundStyle(IcePalette.sky)
                            Text(statusBanner)
                                .font(.footnote)
                            Spacer()
                            Button("知道了") { self.statusBanner = nil }
                                .font(.caption.weight(.semibold))
                        }
                    }
                }

                watchlistSection
                followedSegmentsSection
                bookmarksSection
                subscriptionSection
                accountSection
                pushAndByokSection
                complianceSection
            }
            .navigationTitle("自选")
            .sheet(isPresented: $showBYOKSheet) {
                BYOKConfigSheet()
                    .presentationDetents([.medium])
            }
            .sheet(isPresented: $showPaywall) {
                ProSubscriptionSheet(storeKit: store.storeKit) { url in
                    showPaywall = false
                    activeLegalURL = IdentifiableURL(url)
                }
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
                        statusBanner = ok
                            ? "已彻底删除云端账号与同步数据，当前已切换为游客模式。"
                            : (store.auth.errorMessage ?? "删除账号失败，请稍后重试")
                    }
                }
            } message: {
                Text("将立即清除 Cloudflare D1 中的账号档案、云端自选、收藏与推送绑定记录，操作不可恢复。您的本机自选数据可继续以游客模式使用。")
            }
        }
    }

    // MARK: - 1. Watchlist

    private var watchlistSection: some View {
        Section {
            HStack(spacing: 8) {
                TextField("添加代码（如 NVDA、2330、台积电）", text: $newTickerInput)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(addTicker)
                Button("添加", action: addTicker)
                    .buttonStyle(.borderedProminent)
                    .tint(IcePalette.sky)
                    .disabled(newTickerInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if store.watchlist.isEmpty {
                Text("暂无自选股，添加后将在「今日」首页顶部自选雷达中实时聚合异动与目标价更新。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.watchlist, id: \.self) { sym in
                    Button {
                        store.openStock(sym)
                    } label: {
                        HStack(spacing: 10) {
                            StockLogoView(symbol: sym, size: 30)
                            Text(sym)
                                .font(.body.weight(.bold))
                                .foregroundStyle(IcePalette.ink)
                            Spacer()
                            Text("查看全息")
                                .font(.caption)
                                .foregroundStyle(IcePalette.sky)
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .onDelete { offsets in
                    store.removeWatchlist(at: offsets)
                }
            }
        } header: {
            Text("我的自选（\(store.watchlist.count)）· iCloud 自动同步")
        }
    }

    private func addTicker() {
        guard let added = store.addWatchlistSymbol(newTickerInput) else {
            statusBanner = "无法识别该股票代码，请输入美股代码或常见简称（如 NVDA / 2330）。"
            return
        }
        newTickerInput = ""
        statusBanner = "已加入自选：\(added)"
    }

    // MARK: - 1.5 Followed Industry & AI Chain Segments

    private var followedSegmentsSection: some View {
        Section {
            if store.followedSegments.isEmpty {
                Button {
                    store.activeExploreTab = 0
                    store.selectedTab = .explore
                } label: {
                    HStack {
                        Text("去探索页点亮关注的 AI 产业链环节（如光模块、存储、晶圆代工）")
                            .font(.footnote)
                            .foregroundStyle(IcePalette.sky)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .buttonStyle(.plain)
            } else {
                ForEach(store.followedSegments, id: \.self) { seg in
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
                            Text("行业联动")
                                .font(.caption2)
                                .foregroundStyle(IcePalette.inkSecondary)
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .onDelete { offsets in
                    store.removeFollowedSegments(at: offsets)
                }

                Button("前往探索页增选更多环节 →") {
                    store.activeExploreTab = 0
                    store.selectedTab = .explore
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(IcePalette.sky)
            }
        } header: {
            Text("关注的行业与环节（\(store.followedSegments.count)）· 实时联动今日雷达")
        }
    }

    // MARK: - 2. Bookmarked Digests

    private var bookmarksSection: some View {
        Section("收藏的冰析") {
            if store.bookmarkedSlugs.isEmpty {
                Text("在「冰析」文章阅读页点击收藏后，会同步保存在这里。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.bookmarkedSlugs, id: \.self) { slug in
                    Button {
                        store.activeDigestSlug = slug
                        store.selectedTab = .digest
                    } label: {
                        HStack {
                            Image(systemName: "bookmark.fill")
                                .font(.caption)
                                .foregroundStyle(IcePalette.sky)
                            Text(slug)
                                .font(.subheadline)
                                .foregroundStyle(IcePalette.ink)
                                .lineLimit(1)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 3. StoreKit 2 Subscription

    private var subscriptionSection: some View {
        Section("IceBrief Pro 订阅") {
            Button {
                showPaywall = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: store.storeKit.isProActive ? "checkmark.seal.fill" : "sparkles")
                        .font(.title3)
                        .foregroundStyle(store.storeKit.isProActive ? IcePalette.sage : IcePalette.sky)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.storeKit.isProActive ? "IceBrief Pro 生效中" : "升级 IceBrief Pro · 7 天免费试用")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                        Text(store.storeKit.isProActive
                             ? "已解锁全部个股全息、30 日冰层剖面与完整冰析长图"
                             : "月付 / 年付灵活订阅 · 随时可在 Apple ID 设置中取消")
                            .font(.caption)
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.vertical, 2)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 4. Guest + Optional Apple / Google Sign-In + Delete Account

    private var accountSection: some View {
        Section {
            if let user = store.auth.currentUser {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(user.nickname ?? user.email ?? "已登录用户")
                            .font(.subheadline.weight(.bold))
                        Text("登录方式：\(user.provider == "apple" ? "Sign in with Apple" : "Google Sign-In")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    IcePillBadge("云端已同步", color: IcePalette.sage)
                }

                Button("立即同步自选到云端") {
                    Task {
                        await store.auth.pushState(
                            watchlist: store.watchlist,
                            bookmarks: store.bookmarkedSlugs,
                            followedSegments: store.followedSegments,
                            pushRules: store.pushRules
                        )
                        statusBanner = "已同步至云端。"
                    }
                }

                Button("退出登录") {
                    store.auth.signOut()
                    statusBanner = "已退出账号，切换为本地/iCloud 游客模式。"
                }

                Button("删除账号（清除全部云端数据）", role: .destructive) {
                    showDeleteConfirm = true
                }
                .accessibilityIdentifier("delete_account_button")
            } else {
                Text("游客免登录即可浏览公开首页、探索与精选冰析。可选登录 Apple 或 Google 账号，自动合并本机自选并开启跨设备云同步。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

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
                            statusBanner = "Apple 登录成功，已合并自选。"
                        } else if let err = store.auth.errorMessage {
                            statusBanner = err
                        }
                    }
                }
                .signInWithAppleButtonStyle(.black)
                .frame(height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                Button {
                    Task {
                        if let merged = await store.auth.signInWithGoogle(
                            mergeWatchlist: store.watchlist,
                            mergeBookmarks: store.bookmarkedSlugs,
                            mergeFollowedSegments: store.followedSegments
                        ) {
                            store.applyMergedCloudState(merged)
                            statusBanner = "Google 登录成功，已合并自选。"
                        } else if let err = store.auth.errorMessage {
                            statusBanner = err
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
                    .frame(height: 44)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(IcePalette.hairline, lineWidth: 1.2)
                    )
                }
                .buttonStyle(.plain)
                .disabled(store.auth.isBusy)
            }
        } header: {
            Text("账号与云端同步（可选）")
        }
    }

    // MARK: - 5. Push Rules & BYOK

    private var pushAndByokSection: some View {
        Section("阅读偏好、推送与进阶行情（BYOK）") {
            Picker("重要新闻语言", selection: $store.newsLanguageMode) {
                ForEach(NewsLanguageMode.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }

            Toggle("自选雷达推送提醒", isOn: $store.pushRules.enabled)
                .onChange(of: store.pushRules.enabled) { _, enabled in
                    if enabled {
                        Task {
                            let ok = await store.push.requestAuthorizationAndRegister()
                            if !ok {
                                statusBanner = "系统未授予通知权限，可在 iOS 设置中开启。"
                            }
                        }
                    }
                }
            if store.pushRules.enabled {
                Toggle("盘前焦点异动", isOn: $store.pushRules.premarketDigest)
                Toggle("期权强异动放量", isOn: $store.pushRules.optionSurge)
                Toggle("外资公开目标价调整", isOn: $store.pushRules.ratingChange)
                LabeledContent("免打扰时段", value: "\(store.pushRules.quietHoursStart) – \(store.pushRules.quietHoursEnd)")
            }

            Button {
                showBYOKSheet = true
            } label: {
                HStack {
                    Label("BYOK 个人行情 API Key", systemImage: "key.fill")
                        .foregroundStyle(IcePalette.ink)
                    Spacer()
                    Text("仅存本机 Keychain")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - 6. Compliance & Legal

    private var complianceSection: some View {
        Section("合规与支持") {
            Button("隐私政策（Privacy Policy）") {
                activeLegalURL = IdentifiableURL(AppConfig.privacyPolicyURL)
            }
            Button("服务条款（Terms of Service）") {
                activeLegalURL = IdentifiableURL(AppConfig.termsOfServiceURL)
            }
            Button("技术支持与联系我们") {
                activeLegalURL = IdentifiableURL(AppConfig.supportURL)
            }
            Text(AppConfig.complianceDisclaimer)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - StoreKit 2 Pro Subscription Paywall Sheet

struct ProSubscriptionSheet: View {
    @Bindable var storeKit: StoreKitManager
    let onOpenLegalURL: (URL) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        IcePillBadge("ICEBRIEF PRO · 7 天免费试用", color: IcePalette.sky)
                        Text("更深一层的冷静市场视角")
                            .font(.title2.weight(.heavy))
                            .foregroundStyle(IcePalette.ink)
                        Text("完整解锁个股 30 日期权异动序列、外资公开目标价全历史、30 日冰层剖面走势与全部公开原创冰析 2× 长图导出。")
                            .font(.subheadline)
                            .foregroundStyle(IcePalette.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .iceGlassCard()

                    if storeKit.isLoading && storeKit.products.isEmpty {
                        ProgressView("正在读取 App Store 订阅方案…")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                    } else if storeKit.products.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("订阅方案待 App Store Connect 上架同步")
                                .font(.subheadline.weight(.bold))
                            Text("计划提供月度（\(AppConfig.proMonthlyProductID)）与年度（\(AppConfig.proYearlyProductID)）自动续期订阅，新订阅含 7 天免费试用。")
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .iceGlassCard()
                    } else {
                        VStack(spacing: 10) {
                            ForEach(storeKit.products, id: \.id) { product in
                                Button {
                                    Task { await storeKit.purchase(product) }
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 3) {
                                            HStack(spacing: 6) {
                                                Text(product.displayName)
                                                    .font(.headline)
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
                                            .font(.headline.weight(.heavy))
                                            .monospacedDigit()
                                            .foregroundStyle(IcePalette.sky)
                                    }
                                    .iceGlassCard(cornerRadius: 16, padding: 14)
                                }
                                .buttonStyle(.plain)
                                .disabled(storeKit.isLoading)
                            }
                        }
                    }

                    if let msg = storeKit.statusMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(IcePalette.sky)
                            .padding(.horizontal, 4)
                    }

                    Button {
                        Task { await storeKit.restorePurchases() }
                    } label: {
                        Text("恢复购买")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.bordered)
                    .tint(IcePalette.sky)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("订阅确认后将由您的 Apple ID 账户扣款；若未在当前周期结束前至少 24 小时取消，订阅将自动续期。您可随时在设备「设置 → Apple ID → 订阅」中管理或取消。")
                            .font(.caption2)
                            .foregroundStyle(IcePalette.inkSecondary)
                        HStack(spacing: 14) {
                            Button("隐私政策") { onOpenLegalURL(AppConfig.privacyPolicyURL) }
                            Button("服务条款") { onOpenLegalURL(AppConfig.termsOfServiceURL) }
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(IcePalette.sky)
                    }
                    .padding(.horizontal, 4)
                }
                .padding(16)
            }
            .background(IceFrostBackground())
            .navigationTitle("IceBrief Pro")
            .navigationBarTitleDisplayMode(.inline)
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
