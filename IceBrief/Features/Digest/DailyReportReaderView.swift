import Photos
import SwiftUI
import UIKit

/// V10 盘前 / 期权 / 研报三合一无缝全宽日报阅读器：
/// - 单层苹果原生顶部导航栏（居中分段切换 `盘前 | 期权 | 研报` + 左上期次菜单 + 右上完成），彻底消除双层割裂感
/// - 全宽去边框 `DigestPosterWebView` 支持原生双指放大与 2× 2160px 高清长图直出
struct DailyReportReaderView: View {
    let initialRoute: DailyReportRoute
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var selectedKind: DailyReportKind
    @State private var selectedDate: String?
    @State private var webLoading = true
    @State private var isExporting = false
    @State private var toastMessage: String?
    @State private var activeSafariURL: IdentifiableURL?
    @State private var shareItem: ShareablePosterFile?
    @State private var webController = DigestPosterWebController()

    init(route: DailyReportRoute, store: AppStore) {
        self.initialRoute = route
        self.store = store
        self._selectedKind = State(initialValue: route.kind)
        self._selectedDate = State(initialValue: route.date)
    }

    private var currentChannel: DailyReportChannelDTO? {
        store.dailyReports.first(where: { $0.kind == selectedKind.rawValue })
            ?? store.today?.dailyReports?.first(where: { $0.kind == selectedKind.rawValue })
    }

    private var availableDates: [String] {
        currentChannel?.dates ?? (currentChannel?.latestDate.map { [$0] } ?? [])
    }

    private var effectiveDate: String? {
        if let selectedDate, !selectedDate.isEmpty {
            return selectedDate
        }
        return currentChannel?.latestDate
    }

    private var reportURL: URL? {
        AppConfig.dailyReportHTMLURL(kind: selectedKind.rawValue, date: effectiveDate)
    }

    private func compactTabTitle(_ kind: DailyReportKind) -> String {
        switch kind {
        case .premarket: return "盘前"
        case .option: return "期权"
        case .research: return "研报"
        }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                if let url = reportURL {
                    DigestPosterWebView(
                        url: url,
                        controller: webController,
                        onLoadingChange: { loading in webLoading = loading },
                        onExternalLink: { ext in activeSafariURL = IdentifiableURL(ext) }
                    )
                    .background(Color.white)
                    .ignoresSafeArea(edges: .bottom)
                } else {
                    IceEmptyStateView(
                        icon: .fileText,
                        title: "暂无该期日报",
                        description: "请切换其他日期或频道查看最新原版精排报告。",
                        hue: IcePalette.hue(forReport: selectedKind)
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.white)
                }

                // Sleek 2.5pt top linear progress bar instead of clunky spinner blocking report masthead
                if webLoading {
                    ProgressView()
                        .progressViewStyle(.linear)
                        .tint(IcePalette.hue(forReport: selectedKind).mark)
                        .scaleEffect(x: 1, y: 0.7, anchor: .top)
                }
            }
            .background(Color.white)
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !availableDates.isEmpty {
                        Menu {
                            ForEach(availableDates, id: \.self) { day in
                                Button {
                                    selectedDate = day
                                } label: {
                                    HStack {
                                        Text(day)
                                        if day == effectiveDate {
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 3.5) {
                                Image(systemName: "calendar")
                                    .font(.caption.weight(.semibold))
                                Text(effectiveDate.map { String($0.suffix(5)) } ?? "最新")
                                    .font(.caption.weight(.bold))
                                    .monospacedDigit()
                            }
                            .foregroundStyle(IcePalette.sky)
                        }
                        .accessibilityIdentifier("daily_report_date_menu")
                    }
                }

                ToolbarItem(placement: .principal) {
                    Picker("日报频道", selection: $selectedKind) {
                        ForEach(DailyReportKind.allCases) { kind in
                            Text(compactTabTitle(kind)).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 196)
                    .accessibilityIdentifier("daily_report_kind_picker")
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("daily_report_done_button")
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomLiquidActionDock
            }
            .overlay(alignment: .top) {
                if let toastMessage {
                    Text(toastMessage)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(IcePalette.ink.opacity(0.92), in: Capsule(style: .continuous))
                        .padding(.top, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .onChange(of: selectedKind) { _, _ in
                selectedDate = nil
                webLoading = true
            }
            .task {
                await store.loadReports()
            }
            .sheet(item: $activeSafariURL) { item in
                SafariSheetView(url: item.url)
                    .ignoresSafeArea()
            }
            .sheet(item: $shareItem) { file in
                ActivityShareSheet(items: [file.url])
            }
            .accessibilityIdentifier("daily_report_reader_view")
        }
    }

    private var bottomLiquidActionDock: some View {
        let hue = IcePalette.hue(forReport: selectedKind)
        return GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    Task { await exportAndSavePoster() }
                } label: {
                    HStack(spacing: 7) {
                        if isExporting {
                            ProgressView()
                                .tint(.white)
                                .scaleEffect(0.85)
                        } else {
                            Image(systemName: "arrow.down.to.line")
                                .font(.subheadline.weight(.bold))
                        }
                        Text(isExporting ? "生成 2× 长图…" : "保存 2× 高清长图")
                            .font(.subheadline.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 46)
                    .glassEffect(.regular.tint(hue.mark).interactive(), in: .capsule)
                }
                .buttonStyle(.plain)
                .disabled(isExporting || webLoading)

                Button {
                    Task { await exportAndSharePoster() }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(IcePalette.ink)
                        .frame(width: 46, height: 46)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .disabled(isExporting || webLoading)
                .accessibilityLabel("分享日报长图")
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
    }

    private func exportAndSavePoster() async {
        isExporting = true
        defer { isExporting = false }
        guard let image = await webController.exportFullResolutionImage(targetPixelWidth: 2160) else {
            showToast("请等待日报渲染完成后再导出")
            return
        }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            showToast("请在系统设置中允许写入相册")
            return
        }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }
            showToast("已保存完整 2× 高清日报长图到相册")
        } catch {
            showToast("保存失败：\(error.localizedDescription)")
        }
    }

    private func exportAndSharePoster() async {
        isExporting = true
        defer { isExporting = false }
        guard let image = await webController.exportFullResolutionImage(targetPixelWidth: 2160),
              let png = image.pngData() else {
            showToast("长图生成失败，请稍后重试")
            return
        }
        let dayTag = effectiveDate ?? "latest"
        let outURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("icebrief-\(selectedKind.rawValue)-\(dayTag).png")
        try? png.write(to: outURL, options: .atomic)
        shareItem = ShareablePosterFile(url: outURL)
    }

    private func showToast(_ text: String) {
        withAnimation(IceSpring.crisp) {
            toastMessage = text
        }
        Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            await MainActor.run {
                if toastMessage == text {
                    withAnimation(IceSpring.crisp) { toastMessage = nil }
                }
            }
        }
    }
}
