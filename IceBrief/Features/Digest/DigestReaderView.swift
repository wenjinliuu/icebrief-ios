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
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.white)
            } else if let err = loadState.errorMessage, detail == nil {
                VStack(spacing: 12) {
                    Text("无法读取冰析文章")
                        .font(.headline)
                        .foregroundStyle(IcePalette.coral)
                    Text(err)
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkSecondary)
                    Button("重试") {
                        Task { await load(forceRefresh: true) }
                    }
                    .buttonStyle(.borderedProminent)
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
                                .padding(10)
                                .background(Color.white.opacity(0.92), in: Circle())
                                .overlay(Circle().strokeBorder(IcePalette.hairline, lineWidth: 0.9))
                                .padding(.top, 16)
                        }
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            editorialSummaryContent(detail)
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 14)
                        .padding(.bottom, 32)
                    }
                    .background(Color.white.ignoresSafeArea())
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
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
                floatingActionIsland(detail)
            }
        }
        .overlay(alignment: .top) {
            if let toastMessage {
                Text(toastMessage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(IcePalette.ink.opacity(0.92), in: Capsule(style: .continuous))
                    .padding(.top, 8)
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

    // MARK: - Structured Summary & Tickers View

    @ViewBuilder
    private func editorialSummaryContent(_ detail: DigestDetailResponseDTO) -> some View {
        HStack(spacing: 8) {
            Text("\(detail.categoryLabel) · \(detail.date)")
                .font(.caption.weight(.bold))
                .foregroundStyle(IcePalette.sky)
            Spacer()
            IcePillBadge("公开授权刊物", color: IcePalette.sage)
        }

        VStack(alignment: .leading, spacing: 10) {
            Text(detail.title)
                .font(.title2.weight(.heavy))
                .foregroundStyle(IcePalette.ink)
                .fixedSize(horizontal: false, vertical: true)

            if !detail.summary.isEmpty {
                Text(detail.summary)
                    .font(.subheadline)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .lineSpacing(4)
            }
        }

        if !detail.hero.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(detail.hero)
                    .font(.title2.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.toneColor(detail.heroTone))
                if !detail.heroLabel.isEmpty {
                    Text(detail.heroLabel)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(IcePalette.inkSecondary)
                }
                Spacer()
            }
            .padding(14)
            .iceSubTile(cornerRadius: 14)
        }

        if let diagram = detail.diagram, !diagram.nodes.isEmpty {
            DigestVectorDiagramView(diagram: diagram, compact: true) { sym in
                store.openStock(sym)
            }
        }

        if !detail.points.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(detail.points.enumerated()), id: \.offset) { idx, point in
                    HStack(alignment: .top, spacing: 10) {
                        Text("\(idx + 1)")
                            .font(.caption2.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(IcePalette.sky, in: Circle())
                        Text(point)
                            .font(.subheadline)
                            .foregroundStyle(IcePalette.ink)
                            .lineSpacing(4)
                    }
                }
            }
        }

        if !detail.sections.isEmpty {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(detail.sections) { sec in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(sec.title)
                            .font(.headline)
                            .foregroundStyle(IcePalette.ink)
                        Text(sec.body)
                            .font(.body)
                            .foregroundStyle(IcePalette.ink.opacity(0.9))
                            .lineSpacing(5)
                    }
                }
            }
        }

        if !detail.tickers.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("关联标的")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(IcePalette.inkSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(detail.tickers, id: \.self) { sym in
                            Button {
                                store.openStock(sym)
                            } label: {
                                HStack(spacing: 6) {
                                    StockLogoView(symbol: sym, size: 20)
                                    Text(sym)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(IcePalette.ink)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .iceSubTile(cornerRadius: 10)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("合规口径与参考来源")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(IcePalette.ink)
                Spacer()
                IcePillBadge("2× 高清长图", color: IcePalette.sky)
            }

            if !detail.sources.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(detail.sources) { src in
                        if let raw = src.url, let u = URL(string: raw) {
                            Button {
                                activeSafariURL = IdentifiableURL(u)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "link")
                                        .font(.caption2)
                                    Text(src.label)
                                        .font(.caption.weight(.semibold))
                                    Image(systemName: "arrow.up.right")
                                        .font(.system(size: 9, weight: .bold))
                                }
                                .foregroundStyle(IcePalette.sky)
                            }
                            .buttonStyle(.plain)
                        } else {
                            Text("· \(src.label)")
                                .font(.caption)
                                .foregroundStyle(IcePalette.inkSecondary)
                        }
                    }
                }
            }

            Text(detail.disclaimer)
                .font(.caption2)
                .foregroundStyle(IcePalette.inkSecondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .iceSubTile(cornerRadius: 14)
    }

    // MARK: - Bottom Action Island (Crisp Pure-White Ice Bar)

    private func floatingActionIsland(_ detail: DigestDetailResponseDTO) -> some View {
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
                    Text(isExporting ? "正在渲染高清长图…" : "保存高清海报长图")
                        .font(.subheadline.weight(.bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    LinearGradient(
                        colors: [IcePalette.sky, IcePalette.aqua],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    in: Capsule(style: .continuous)
                )
            }
            .buttonStyle(.plain)
            .disabled(isExporting)

            Button {
                prepareShare(detail)
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(IcePalette.ink)
                    .frame(width: 44, height: 44)
                    .background(IcePalette.subSurface, in: Circle())
                    .overlay(Circle().strokeBorder(IcePalette.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("分享高清海报")

            Button {
                store.toggleBookmark(detail.slug)
                showToast(store.isBookmarked(detail.slug) ? "已收藏到自选" : "已取消收藏")
            } label: {
                Image(systemName: store.isBookmarked(detail.slug) ? "bookmark.fill" : "bookmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(store.isBookmarked(detail.slug) ? IcePalette.sky : IcePalette.ink)
                    .frame(width: 44, height: 44)
                    .background(IcePalette.subSurface, in: Circle())
                    .overlay(Circle().strokeBorder(IcePalette.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("收藏文章")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.96))
        .overlay(alignment: .top) {
            Rectangle().fill(IcePalette.hairline).frame(height: 0.8)
        }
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
        withAnimation {
            toastMessage = text
        }
        Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            await MainActor.run {
                if toastMessage == text {
                    withAnimation { toastMessage = nil }
                }
            }
        }
    }
}

// MARK: - Full-Fidelity Native Poster WebView (隐藏网页工具栏，原汁原味渲染图库完整刊物)

@MainActor
final class DigestPosterWebController {
    weak var webView: WKWebView?

    func exportFullResolutionImage(targetPixelWidth: CGFloat = 2160) async -> UIImage? {
        guard let webView else { return nil }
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

private struct DigestPosterWebView: UIViewRepresentable {
    let url: URL
    let controller: DigestPosterWebController
    let onLoadingChange: (Bool) -> Void
    let onExternalLink: (URL) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onLoadingChange: onLoadingChange, onExternalLink: onExternalLink)
    }

    func makeUIView(context: Context) -> WKWebView {
        let userContent = WKUserContentController()
        // 仅隐藏图库网页版悬浮工具条 #g-bar 并统一纯白底，手机自适应缩放完全复用图库内置 ResizeObserver 脚本
        let injectJS = """
        (function(){
          var st = document.createElement('style');
          st.textContent = '#g-bar, .g-bar { display: none !important; } html, body { background: #ffffff !important; -webkit-text-size-adjust: 100%; }';
          (document.head || document.documentElement).appendChild(st);
        })();
        """
        userContent.addUserScript(WKUserScript(source: injectJS, injectionTime: .atDocumentEnd, forMainFrameOnly: true))

        let config = WKWebViewConfiguration()
        config.userContentController = userContent
        config.allowsInlineMediaPlayback = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = true
        webView.backgroundColor = .white
        webView.scrollView.backgroundColor = .white
        webView.scrollView.showsHorizontalScrollIndicator = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        controller.webView = webView
        context.coordinator.loadedURL = url
        webView.load(URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 20))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        controller.webView = webView
        if context.coordinator.loadedURL != url {
            context.coordinator.loadedURL = url
            onLoadingChange(true)
            webView.load(URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 20))
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var loadedURL: URL?
        let onLoadingChange: (Bool) -> Void
        let onExternalLink: (URL) -> Void

        init(onLoadingChange: @escaping (Bool) -> Void, onExternalLink: @escaping (URL) -> Void) {
            self.onLoadingChange = onLoadingChange
            self.onExternalLink = onExternalLink
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            onLoadingChange(false)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            onLoadingChange(false)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            onLoadingChange(false)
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

private struct ShareablePosterFile: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

private struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
