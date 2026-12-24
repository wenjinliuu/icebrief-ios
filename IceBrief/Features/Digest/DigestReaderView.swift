import Photos
import SwiftUI
import UIKit
import WebKit

private enum DigestDisplayMode: Int {
    case fullPoster = 0
    case briefSummary = 1
}

struct DigestReaderView: View {
    let slug: String
    @Bindable var store: AppStore

    @State private var detail: DigestDetailResponseDTO?
    @State private var loadState: LoadState = .idle
    @State private var displayMode: DigestDisplayMode = .fullPoster
    @State private var activeSafariURL: IdentifiableURL?
    @State private var isExporting = false
    @State private var webLoading = true
    @State private var toastMessage: String?
    @State private var shareItem: ShareablePosterFile?
    @State private var posterController = DigestPosterWebController()

    var body: some View {
        Group {
            if loadState.isLoading && detail == nil {
                ProgressView("正在加载冰析完整刊物…")
                    .font(.footnote)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.white)
            } else if let err = loadState.errorMessage, detail == nil {
                VStack(spacing: 12) {
                    Text("无法读取冰析文章")
                        .font(.headline)
                        .foregroundStyle(IcePalette.coral)
                    Text(err)
                        .font(.footnote)
                        .foregroundStyle(IcePalette.inkSecondary)
                    Button("重试") {
                        Task { await load(forceRefresh: true) }
                    }
                    .buttonStyle(.glassProminent)
                    .tint(IcePalette.sky)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.white)
            } else if let detail {
                if displayMode == .fullPoster, let posterURL = URL(string: detail.posterUrl) {
                    ZStack(alignment: .top) {
                        DigestPosterWebView(
                            url: posterURL,
                            controller: posterController,
                            onLoadingChange: { loading in webLoading = loading },
                            onExternalLink: { url in activeSafariURL = IdentifiableURL(url) }
                        )
                        .background(Color.white)

                        if webLoading {
                            ProgressView()
                                .padding(12)
                                .glassEffect(.regular, in: .circle)
                                .padding(.top, 16)
                        }
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            editorialSummaryContent(detail)
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                        .padding(.bottom, 96)
                    }
                    .scrollEdgeEffectStyle(.soft, for: .bottom)
                    .background(Color.white.ignoresSafeArea())
                }
            }
        }
        .toolbarTitleDisplayMode(.inline)
        .toolbarVisibility(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("阅读模式", selection: $displayMode) {
                    Text("完整原版").tag(DigestDisplayMode.fullPoster)
                    Text("速读摘要").tag(DigestDisplayMode.briefSummary)
                }
                .pickerStyle(.segmented)
                .frame(width: 176)
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let detail {
                floatingLiquidActionIsland(detail)
            }
        }
        .overlay(alignment: .top) {
            if let toastMessage {
                Text(toastMessage)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(IcePalette.ink.opacity(0.92), in: Capsule(style: .continuous))
                    .padding(.top, 10)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .task(id: slug) {
            await load(forceRefresh: false)
        }
        .sheet(item: $activeSafariURL) { item in
            SafariSheetView(url: item.url)
                .ignoresSafeArea()
        }
        .sheet(item: $shareItem) { file in
            ActivityShareSheet(items: [file.url])
        }
        .accessibilityIdentifier("digest_reader_view")
    }

    private func load(forceRefresh: Bool) async {
        if detail == nil { loadState = .loading }
        do {
            let res = try await store.api.fetchDigestDetail(slug: slug, forceRefresh: forceRefresh)
            detail = res.value
            loadState = .loaded(isStale: res.isStale)
        } catch {
            loadState = .failed(error.localizedDescription)
        }
    }

    // MARK: - Swiss Pure-White Editorial Summary

    @ViewBuilder
    private func editorialSummaryContent(_ detail: DigestDetailResponseDTO) -> some View {
        HStack(spacing: 8) {
            Text("\(detail.categoryLabel) · \(detail.date)")
                .font(.footnote.weight(.bold))
                .foregroundStyle(IcePalette.sky)
            Spacer()
            IcePillBadge("公开刊物", color: IcePalette.sage)
        }

        VStack(alignment: .leading, spacing: 10) {
            Text(detail.title)
                .font(.title2.weight(.bold))
                .foregroundStyle(IcePalette.ink)
                .fixedSize(horizontal: false, vertical: true)

            if !detail.summary.isEmpty {
                Text(detail.summary)
                    .font(.subheadline)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineSpacing(5)
            }
        }

        if !detail.hero.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(detail.hero)
                    .font(.title2.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.toneColor(detail.heroTone))
                if !detail.heroLabel.isEmpty {
                    Text(detail.heroLabel)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(IcePalette.inkSecondary)
                }
                Spacer()
            }
            .padding(16)
            .iceSubTile(cornerRadius: 16)
        }

        if let diagram = detail.diagram, !diagram.nodes.isEmpty {
            DigestVectorDiagramView(diagram: diagram, compact: true) { sym in
                store.openStock(sym)
            }
        }

        if !detail.points.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(detail.points.enumerated()), id: \.offset) { idx, point in
                    HStack(alignment: .top, spacing: 11) {
                        Text("\(idx + 1)")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .frame(width: 24, height: 24)
                            .background(IceHue.sky.iconGradient, in: Circle())
                        Text(point)
                            .font(.subheadline)
                            .foregroundStyle(IcePalette.ink)
                            .lineSpacing(5)
                    }
                }
            }
        }

        if !detail.sections.isEmpty {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(detail.sections) { sec in
                    VStack(alignment: .leading, spacing: 7) {
                        Text(sec.title)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(IcePalette.ink)
                        Text(sec.body)
                            .font(.body)
                            .foregroundStyle(IcePalette.ink.opacity(0.92))
                            .lineSpacing(6)
                    }
                }
            }
        }

        if !detail.tickers.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("关联标的")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(IcePalette.inkSecondary)
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(detail.tickers, id: \.self) { sym in
                            Button {
                                store.openStock(sym)
                            } label: {
                                HStack(spacing: 6) {
                                    StockLogoView(symbol: sym, size: 22)
                                    Text(sym)
                                        .font(.footnote.weight(.bold))
                                        .foregroundStyle(IcePalette.ink)
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .iceSubTile(cornerRadius: 12)
                            }
                            .iceCrystallinePress()
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("合规口径与参考来源")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                IcePillBadge("2× 高清长图", color: IcePalette.sky)
            }

            if !detail.sources.isEmpty {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(detail.sources) { src in
                        if let raw = src.url, let u = URL(string: raw) {
                            Button {
                                activeSafariURL = IdentifiableURL(u)
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "link")
                                        .font(.caption)
                                    Text(src.label)
                                        .font(.footnote.weight(.semibold))
                                    Image(systemName: "arrow.up.right")
                                        .font(.system(size: 10, weight: .bold))
                                }
                                .foregroundStyle(IcePalette.sky)
                            }
                            .buttonStyle(.plain)
                        } else {
                            Text("· \(src.label)")
                                .font(.footnote)
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                    }
                }
            }

            Text(detail.disclaimer)
                .font(.caption)
                .foregroundStyle(IcePalette.inkTertiary)
                .lineSpacing(3)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceSubTile(cornerRadius: 16)
    }

    // MARK: - iOS 26 True Liquid Glass Floating Action Island

    private func floatingLiquidActionIsland(_ detail: DigestDetailResponseDTO) -> some View {
        let isBookmarked = store.isBookmarked(detail.slug)
        return GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    savePoster(detail)
                } label: {
                    HStack(spacing: 8) {
                        if isExporting {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: "arrow.down.to.line")
                                .font(.subheadline.weight(.bold))
                        }
                        Text(isExporting ? "渲染 2× 长图…" : "保存高清海报长图")
                            .font(.subheadline.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 48)
                    .glassEffect(.regular.tint(IcePalette.skyMark).interactive(), in: .capsule)
                }
                .buttonStyle(.plain)
                .disabled(isExporting)

                Button {
                    prepareShare(detail)
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(IcePalette.ink)
                        .frame(width: 48, height: 48)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .disabled(isExporting)
                .accessibilityLabel("分享高清海报")

                Button {
                    store.toggleBookmark(detail.slug)
                    showToast(store.isBookmarked(detail.slug) ? "已收藏到自选" : "已取消收藏")
                } label: {
                    Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isBookmarked ? IcePalette.sky : IcePalette.ink)
                        .symbolEffect(.bounce, value: isBookmarked)
                        .frame(width: 48, height: 48)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: isBookmarked)
                .accessibilityLabel("收藏文章")
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
    }

    private func captureCurrentPosterImage(for detail: DigestDetailResponseDTO) async -> UIImage? {
        if displayMode == .fullPoster, let webImage = await posterController.exportFullResolutionImage(targetPixelWidth: 2160) {
            return webImage
        }
        return DigestPosterRenderer.renderImage(for: detail, scale: 2.0)
    }

    private func savePoster(_ detail: DigestDetailResponseDTO) {
        isExporting = true
        Task {
            defer { isExporting = false }
            guard let image = await captureCurrentPosterImage(for: detail) else {
                showToast("海报渲染失败")
                return
            }
            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard status == .authorized || status == .limited else {
                showToast(DigestExportError.photoPermissionDenied.localizedDescription)
                return
            }
            do {
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                    PHPhotoLibrary.shared().performChanges({
                        PHAssetChangeRequest.creationRequestForAsset(from: image)
                    }) { success, error in
                        if success {
                            continuation.resume()
                        } else {
                            continuation.resume(throwing: DigestExportError.saveFailed(error?.localizedDescription ?? "未知错误"))
                        }
                    }
                }
                let w = Int(image.size.width * image.scale)
                let h = Int(image.size.height * image.scale)
                showToast("已保存 \(w)×\(h) 高清长图到相册")
            } catch {
                showToast(error.localizedDescription)
            }
        }
    }

    private func prepareShare(_ detail: DigestDetailResponseDTO) {
        isExporting = true
        Task {
            defer { isExporting = false }
            guard let image = await captureCurrentPosterImage(for: detail),
                  let png = image.pngData() else {
                showToast("海报生成失败")
                return
            }
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("IceBrief-\(detail.slug)-2x.png")
            do {
                try png.write(to: tempURL, options: .atomic)
                shareItem = ShareablePosterFile(url: tempURL)
            } catch {
                showToast("分享文件写入失败")
            }
        }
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

// MARK: - Full-Fidelity Native Poster WebView

@MainActor
final class DigestPosterWebController {
    weak var webView: WKWebView?

    func exportFullResolutionImage(targetPixelWidth: CGFloat = 2160) async -> UIImage? {
        guard let webView else { return nil }
        let savedZoom = webView.pageZoom
        webView.pageZoom = 1.0
        defer { webView.pageZoom = savedZoom }
        let config = WKPDFConfiguration()
        config.rect = .null
        guard let pdfData = try? await webView.pdf(configuration: config),
              let provider = CGDataProvider(data: pdfData as CFData),
              let pdfDoc = CGPDFDocument(provider),
              let page = pdfDoc.page(at: 1) else {
            return nil
        }

        let box = page.getBoxRect(.mediaBox)
        guard box.width > 10, box.height > 10 else { return nil }
        let clampedWidth = min(targetPixelWidth, 2400)
        let scale = clampedWidth / box.width
        let outSize = CGSize(width: round(box.width * scale), height: min(round(box.height * scale), 12000))

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: outSize, format: format)
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: outSize))
            ctx.cgContext.translateBy(x: 0, y: outSize.height)
            ctx.cgContext.scaleBy(x: scale, y: -scale)
            ctx.cgContext.drawPDFPage(page)
        }
    }
}

/// Subclass that scales fixed 1080px editorial posters using native `WKWebView.pageZoom` instead of CSS `transform: scale()`.
/// Avoids promoting tall 6000px+ posters into single GPU backing layers (>16384px Metal limit at @3x), guaranteeing crisp tile rendering!
private final class PosterAutoFitWebView: WKWebView {
    private var lastFitWidth: CGFloat = 0

    func applyPageZoomForCurrentWidth() {
        let w = bounds.width
        guard w > 40 else { return }
        let targetZoom = max(0.25, min(1.0, w / 1080.0))
        if abs(w - lastFitWidth) > 0.5 || abs(pageZoom - targetZoom) > 0.005 {
            lastFitWidth = w
            pageZoom = targetZoom
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        applyPageZoomForCurrentWidth()
    }
}

struct DigestPosterWebView: UIViewRepresentable {
    let url: URL
    let controller: DigestPosterWebController
    var reloadToken: Int = 0
    let onLoadingChange: (Bool) -> Void
    var onErrorChange: ((String?) -> Void)? = nil
    let onExternalLink: (URL) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onLoadingChange: onLoadingChange, onErrorChange: onErrorChange, onExternalLink: onExternalLink)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true

        let webView = PosterAutoFitWebView(frame: CGRect(x: 0, y: 0, width: 393, height: 844), configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = true
        webView.backgroundColor = .white
        webView.scrollView.backgroundColor = .white
        webView.scrollView.showsHorizontalScrollIndicator = false
        webView.scrollView.contentInset = UIEdgeInsets(top: 0, left: 0, bottom: 96, right: 0)
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.applyPageZoomForCurrentWidth()
        controller.webView = webView
        context.coordinator.load(url: url, reloadToken: reloadToken, into: webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        controller.webView = webView
        context.coordinator.onLoadingChange = onLoadingChange
        context.coordinator.onErrorChange = onErrorChange
        context.coordinator.onExternalLink = onExternalLink
        (webView as? PosterAutoFitWebView)?.applyPageZoomForCurrentWidth()
        if context.coordinator.loadedURL != url || context.coordinator.loadedToken != reloadToken {
            context.coordinator.load(url: url, reloadToken: reloadToken, into: webView)
        }
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.cancel()
        uiView.navigationDelegate = nil
    }

    /// Patches remote 1080px editorial HTML for crisp native iOS tile-composited display:
    /// - Strips blocking external `html2canvas` & Google Fonts links (uses instant native PingFang SC / SF Pro + native PDF export)
    /// - Disables CSS `transform: scale()` on `.poster` so tall reports never hit Metal's 16384px layer texture limit (`WKWebView.pageZoom` scales cleanly via 512px scroll tiles!)
    /// - Strips web nav chrome & `.frame` border-box so reports flow edge-to-edge on pure white
    nonisolated static func patchHTMLForNativeReader(_ rawHTML: String) -> String {
        var html = rawHTML
        let stripPatterns = [
            "<script[^>]*html2canvas[^>]*>\\s*</script>",
            "<link[^>]*fonts\\.googleapis\\.com[^>]*>",
            "<link[^>]*fonts\\.gstatic\\.com[^>]*>",
        ]
        for pat in stripPatterns {
            if let regex = try? NSRegularExpression(pattern: pat, options: [.caseInsensitive]) {
                let range = NSRange(html.startIndex..., in: html)
                html = regex.stringByReplacingMatches(in: html, options: [], range: range, withTemplate: "")
            }
        }

        let appStyle = """
        <style id="icebrief-native-reader-v10">
        #g-bar, .g-bar, .pf-top, .pf-sec, .pf-tab, .bar, .nav, .dock, .float-bar, .vsw, [data-pf-chrome] { display: none !important; }
        html, body { background: #ffffff !important; margin: 0 !important; padding: 0 !important; width: 1080px !important; -webkit-text-size-adjust: 100%; overflow-x: hidden !important; font-family: -apple-system, "PingFang SC", "SF Pro Text", sans-serif !important; }
        .wrap { padding: 0 !important; margin: 0 !important; max-width: 1080px !important; width: 1080px !important; }
        .frame { border: 0 !important; border-radius: 0 !important; margin: 0 !important; max-width: 1080px !important; width: 1080px !important; height: auto !important; overflow: visible !important; box-shadow: none !important; background: #ffffff !important; }
        .frame[hidden] { display: none !important; }
        .poster, .frame > .poster { width: 1080px !important; transform: none !important; overflow: visible !important; padding-top: 28px !important; padding-bottom: 56px !important; }
        .icebrief-report-footer { max-width: 1016px !important; margin: 18px auto 120px !important; border-radius: 16px !important; border: 1.5px solid #eceef5 !important; }
        </style>
        """

        let fitScript = """
        <script id="icebrief-native-fit-v10">
        (function(){
          function cleanTransform(){
            var frames = document.querySelectorAll('.frame');
            for (var i = 0; i < frames.length; i++) {
              var f = frames[i];
              f.style.height = 'auto';
              var p = f.querySelector(':scope > .poster') || f.firstElementChild;
              if (p) { p.style.transform = 'none'; }
            }
          }
          window.__icebriefFit = cleanTransform;
          cleanTransform();
          document.addEventListener('DOMContentLoaded', cleanTransform);
          window.addEventListener('load', cleanTransform);
          window.addEventListener('resize', cleanTransform);
          setTimeout(cleanTransform, 100);
        })();
        </script>
        """

        if let headRange = html.range(of: "</head>", options: .caseInsensitive) {
            html.insert(contentsOf: appStyle, at: headRange.lowerBound)
        } else {
            html = appStyle + html
        }

        if let bodyRange = html.range(of: "</body>", options: .caseInsensitive) {
            html.insert(contentsOf: fitScript, at: bodyRange.lowerBound)
        } else {
            html += fitScript
        }
        return html
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        var loadedURL: URL?
        var loadedToken: Int = -1
        var onLoadingChange: (Bool) -> Void
        var onErrorChange: ((String?) -> Void)?
        var onExternalLink: (URL) -> Void
        private var fetchTask: Task<Void, Never>?

        init(
            onLoadingChange: @escaping (Bool) -> Void,
            onErrorChange: ((String?) -> Void)?,
            onExternalLink: @escaping (URL) -> Void
        ) {
            self.onLoadingChange = onLoadingChange
            self.onErrorChange = onErrorChange
            self.onExternalLink = onExternalLink
        }

        func cancel() {
            fetchTask?.cancel()
            fetchTask = nil
        }

        func load(url: URL, reloadToken: Int, into webView: WKWebView) {
            loadedURL = url
            loadedToken = reloadToken
            fetchTask?.cancel()
            onErrorChange?(nil)
            onLoadingChange(true)

            fetchTask = Task { [weak self, weak webView] in
                do {
                    var req = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 18)
                    req.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
                    let (data, response) = try await URLSession.shared.data(for: req)
                    guard !Task.isCancelled else { return }
                    if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                        throw URLError(.badServerResponse)
                    }
                    guard let html = String(data: data, encoding: .utf8), !html.isEmpty else {
                        throw URLError(.cannotDecodeContentData)
                    }
                    let patched = DigestPosterWebView.patchHTMLForNativeReader(html)
                    guard let webView, !Task.isCancelled else { return }
                    (webView as? PosterAutoFitWebView)?.applyPageZoomForCurrentWidth()
                    webView.loadHTMLString(patched, baseURL: url)
                } catch {
                    guard !Task.isCancelled, let self else { return }
                    if (error as? URLError)?.code == .cancelled { return }
                    self.onLoadingChange(false)
                    self.onErrorChange?("报告加载失败，请检查网络后重试")
                }
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            (webView as? PosterAutoFitWebView)?.applyPageZoomForCurrentWidth()
            webView.evaluateJavaScript("window.__icebriefFit && window.__icebriefFit();", completionHandler: nil)
            onErrorChange?(nil)
            onLoadingChange(false)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code == NSURLErrorCancelled { return }
            onLoadingChange(false)
            onErrorChange?("页面渲染中断，轻点重试")
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code == NSURLErrorCancelled { return }
            onLoadingChange(false)
            onErrorChange?("无法连接报告服务器，请稍后重试")
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            if navigationAction.navigationType == .linkActivated,
               let target = navigationAction.request.url,
               target.scheme == "https" {
                let host = (target.host ?? "").lowercased()
                if !host.hasSuffix(".workers.dev") && !host.hasSuffix(".qq.com") {
                    onExternalLink(target)
                }
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }
}

struct ShareablePosterFile: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
