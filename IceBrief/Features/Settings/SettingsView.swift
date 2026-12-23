import AuthenticationServices
import StoreKit
import SwiftUI

/// 首页「设置」：集中承载 IceBrief Pro 订阅、Multi-BYOK 双核数据源、账号云同步、双语/推送偏好与合规支持
struct SettingsView: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var showBYOKSheet = false
    @State private var showPaywall = false
    @State private var showDeleteConfirm = false
    @State private var activeLegalURL: IdentifiableURL?
    @State private var statusBanner: String?
    @State private var byokConfig = BYOKMultiConfig()

    private let languageOptions: [IceLiquidSegmentedBar<NewsLanguageMode>.Option] =
        NewsLanguageMode.allCases.map { .init(id: $0, title: $0.label) }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    // 1. IceBrief Pro 同色冰蓝雾光焦点横幅（全页唯一聚焦色块）
                    subscriptionBanner
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, 16)

                    IceSectionBand()

                    // 2. Multi-BYOK 双核数据源（纯白直铺）
                    byokDataSourceSection

                    IceSectionBand()

                    // 3. 账号与云端同步（纯白直铺）
                    accountSection

                    IceSectionBand()

                    // 4. 阅读语言与雷达推送（纯白直铺）
                    preferencesSection

                    IceSectionBand()

                    // 5. 合规与支持（纯白直铺）
                    complianceSection

                    Text(AppConfig.complianceDisclaimer)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                        .lineSpacing(3)
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, 24)
                }
            }
            .background(Color.white.ignoresSafeArea())
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .top, spacing: 0) {
                if let statusBanner {
                    HStack(spacing: 10) {
                        Image(systemName: "info.circle.fill")
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(IcePalette.sky)
                        Text(statusBanner)
                            .font(.footnote)
                            .foregroundStyle(IcePalette.ink)
                        Spacer()
                        Button("知道了") {
                            withAnimation(IceSpring.crisp) { self.statusBanner = nil }
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(IcePalette.sky)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(IceHue.sky.mistGradient)
                }
            }
            .navigationTitle("设置")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("settings_done")
                }
            }
            .task {
                byokConfig = await BYOKMarketClient.shared.multiConfig()
            }
            .sheet(isPresented: $showBYOKSheet) {
                BYOKConfigSheet {
                    Task {
                        byokConfig = await BYOKMarketClient.shared.multiConfig()
                    }
                }
                .presentationDetents([.large])
                .presentationCornerRadius(24)
            }
            .sheet(isPresented: $showPaywall) {
                ProSubscriptionSheet(storeKit: store.storeKit) { url in
                    showPaywall = false
                    activeLegalURL = IdentifiableURL(url)
                }
                .presentationCornerRadius(24)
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

    // MARK: - 1. Pro Banner

    private var subscriptionBanner: some View {
        Button {
            showPaywall = true
        } label: {
            HStack(spacing: 14) {
                LivingIceCoreView(
                    band: store.storeKit.isProActive ? .hardFrost : .icePoint,
                    size: 58,
                    animated: false
                )
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.9), lineWidth: 1)
                )

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(store.storeKit.isProActive ? "IceBrief Pro 生效中" : "升级 IceBrief Pro")
                            .font(.headline.bold())
                            .foregroundStyle(IcePalette.sky)
                        if store.storeKit.isProActive {
                            IcePillBadge("已解锁", color: IcePalette.sage)
                        }
                    }
                    Text(
                        store.storeKit.isProActive
                            ? "已解锁全部个股全息、30 日冰层剖面与完整冰析长图"
                            : "月付 / 年付灵活订阅 · 随时可在 Apple ID 取消"
                    )
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.86)
                    .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(IcePalette.sky)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .iceBentoTile(hue: .sky, cornerRadius: 20, padding: 14)
            .contentShape(Rectangle())
        }
        .iceCrystallinePress()
        .accessibilityIdentifier("settings_pro_banner")
    }

    // MARK: - 2. Multi-BYOK Dual-Core Data Sources

    private var byokDataSourceSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            IceSectionHeader(
                String(localized: "settings.data"),
                accent: .indigo,
                icon: .key,
                trailingTitle: String(localized: "settings.local")
            )

            Button {
                showBYOKSheet = true
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Text("settings.keys")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(IcePalette.ink)
                        Spacer()
                        IcePillBadge(
                            byokConfig.hasAnyKey ? byokConfig.statusSummary : "未配置",
                            color: byokConfig.hasAnyKey ? IcePalette.sage : IcePalette.inkSecondary
                        )
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(IcePalette.inkTertiary)
                    }

                    HStack(spacing: 8) {
                        providerStatusChip("Finnhub 实时/估值/新闻", active: byokConfig.hasFinnhub)
                        providerStatusChip("Twelve Data 多周期 K 线", active: byokConfig.hasTwelveData)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings_byok_button")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
    }

    private func providerStatusChip(_ title: String, active: Bool) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(active ? IceHue.jade.mark : IcePalette.inkTertiary.opacity(0.45))
                .frame(width: 6, height: 6)
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(active ? IcePalette.ink : IcePalette.inkTertiary)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .iceSubTile(cornerRadius: 9)
    }

    // MARK: - 3. Account & Cloud Sync

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            IceSectionHeader("账号与云端同步", accent: .sky, icon: .cloudSparkles, trailingTitle: "可选")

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
                    IcePillBadge(String(localized: "account.signedIn"), color: IcePalette.sage)
                }

                HStack(spacing: 10) {
                    Button("立即同步") {
                        Task {
                            let saved = await store.auth.pushState(
                                watchlist: store.watchlist,
                                bookmarks: store.bookmarkedSlugs,
                                followedSegments: store.followedSegments,
                                pushRules: store.pushRules
                            )
                            withAnimation(IceSpring.crisp) {
                                statusBanner = saved ? String(localized: "account.synced") : String(localized: "account.failed")
                            }
                        }
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(IcePalette.sky)
                    .frame(maxWidth: .infinity, minHeight: 40)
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
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .iceSubTile(cornerRadius: 11)
                    .buttonStyle(.plain)
                }

                Button(role: .destructive) {
                    showDeleteConfirm = true
                } label: {
                    Text("删除账号（清除全部云端数据）")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(IcePalette.coral)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(IceHue.crimson.pillFill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(IceHue.crimson.pillBorder, lineWidth: 0.75)
                        )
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
                .frame(height: 48)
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
                    .frame(height: 48)
                    .iceSubTile(cornerRadius: 13)
                }
                .iceCrystallinePress()
                .disabled(store.auth.isBusy)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
    }

    // MARK: - 4. Reading Language & Push Notifications

    private var preferencesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            IceSectionHeader("阅读偏好与雷达提醒", accent: .aqua, icon: .bellRing)

            VStack(alignment: .leading, spacing: 8) {
                Text("重要新闻显示语言")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(IcePalette.inkSecondary)
                IceLiquidSegmentedBar(
                    selection: $store.newsLanguageMode,
                    options: languageOptions
                )
            }

            IceHairline()

            VStack(spacing: 12) {
                RadarNotificationToggle(store: store)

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
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
    }

    // MARK: - 5. Compliance & Support

    private var complianceSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            IceSectionHeader("合规与支持", accent: .slate, icon: .shieldCheck)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 6)

            legalRow("隐私政策（Privacy Policy）", url: AppConfig.privacyPolicyURL)
            IceHairline(insetLeading: 16)
            legalRow("服务条款（Terms of Service）", url: AppConfig.termsOfServiceURL)
            IceHairline(insetLeading: 16)
            legalRow("技术支持与联系我们", url: AppConfig.supportURL)
        }
        .padding(.bottom, 6)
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
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Commit the preference only after iOS grants permission, from either settings entry.
struct RadarNotificationToggle: View {
    @Bindable var store: AppStore
    @State private var requesting = false
    @State private var denied = false

    var body: some View {
        Toggle("alerts.enable", isOn: Binding(
            get: { store.pushRules.enabled },
            set: { enabled in
                denied = false
                guard enabled else {
                    store.pushRules.enabled = false
                    return
                }
                requesting = true
                Task {
                    let granted = await store.push.requestAuthorizationAndRegister()
                    store.pushRules.enabled = granted
                    denied = !granted
                    requesting = false
                }
            }
        ))
        .disabled(requesting)
        .tint(IcePalette.sky)

        if denied {
            Text("alerts.denied")
                .font(.footnote)
                .foregroundStyle(IcePalette.coral)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
