import CryptoKit
import SwiftUI
import UIKit
import WebKit

/// 120fps 全球股票真实图标缓存与光栅化引擎：
/// - 数据真源：`https://ima-research-options.wenjinuu.workers.dev/app/v1/logo/<symbol>`
///   （后端代理 `wenjinliuu/global-stock-logos` + `logo-overrides` + TradingView/FMP 并由 R2 缓存）
/// - L1 内存缓存（`NSCache`）零闪烁同步命中 + L2 磁盘 3× PNG 持久缓存（冷启动瞬时呈现）
/// - 针对仓库中的矢量 `.svg`，使用单个共享离屏 `WKWebView` 串行光栅化为 3× Retina PNG 并落盘，
///   列表滚动时只渲染原生 `Image(uiImage:)`，绝不在滚动 Cell 里创建 WebView。
@MainActor
public final class StockLogoStore: NSObject {
    public static let shared = StockLogoStore()

    private let memoryCache = NSCache<NSString, UIImage>()
    private var missedKeys = Set<String>()
    private var inflight: [String: Task<UIImage?, Never>] = [:]
    private let cacheDirectory: URL
    private let session: URLSession

    // 单例离屏 SVG 光栅化器（仅在首次未命中 PNG 缓存时按需初始化并串行复用）
    private var rasterWebView: WKWebView?
    private var rasterBusy = false
    private var rasterWaiters: [CheckedContinuation<Void, Never>] = []
    private var activeLoadContinuation: CheckedContinuation<Bool, Never>?

    private override init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        self.cacheDirectory = base.appendingPathComponent("IceBriefStockLogosV1", isDirectory: true)
        let cfg = URLSessionConfiguration.default
        cfg.requestCachePolicy = .returnCacheDataElseLoad
        cfg.timeoutIntervalForRequest = 10
        self.session = URLSession(configuration: cfg)
        super.init()
        memoryCache.countLimit = 400
    }

    public func cachedImage(for symbol: String) -> UIImage? {
        let key = normalizeKey(symbol)
        guard !key.isEmpty else { return nil }
        return memoryCache.object(forKey: key as NSString)
    }

    public func loadLogo(for symbol: String) async -> UIImage? {
        let key = normalizeKey(symbol)
        guard !key.isEmpty else { return nil }
        if let hit = memoryCache.object(forKey: key as NSString) {
            return hit
        }
        if missedKeys.contains(key) {
            return nil
        }
        if let existing = inflight[key] {
            return await existing.value
        }

        let task = Task<UIImage?, Never> { [weak self] in
            guard let self else { return nil }
            // L2 磁盘 PNG 缓存检查（在后台线程读盘，不阻塞主线程）
            let diskFile = self.diskFileURL(forKey: key)
            let diskImage: UIImage? = await Task.detached(priority: .utility) {
                guard let data = try? Data(contentsOf: diskFile) else { return nil }
                return UIImage(data: data, scale: 3.0)
            }.value
            if let diskImage {
                self.memoryCache.setObject(diskImage, forKey: key as NSString)
                return diskImage
            }

            guard let url = AppConfig.stockLogoURL(for: key) else { return nil }
            do {
                let (data, response) = try await self.session.data(from: url)
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode), !data.isEmpty else {
                    self.missedKeys.insert(key)
                    return nil
                }

                // 优先直接解码 PNG / JPEG / WebP
                if let raster = UIImage(data: data) {
                    self.memoryCache.setObject(raster, forKey: key as NSString)
                    self.saveDiskPNG(raster, to: diskFile)
                    return raster
                }

                // SVG 矢量图标：通过单例离屏 WKWebView 光栅化为 3× Retina PNG 并持久落盘
                if let svgText = String(data: data, encoding: .utf8), svgText.contains("<svg") {
                    if let rendered = await self.rasterizeSVG(svgText) {
                        self.memoryCache.setObject(rendered, forKey: key as NSString)
                        self.saveDiskPNG(rendered, to: diskFile)
                        return rendered
                    }
                }
            } catch {
                // 网络瞬断不记入 missedKeys，下次滑过可重试
                return nil
            }
            return nil
        }

        inflight[key] = task
        let img = await task.value
        inflight[key] = nil
        return img
    }

    private func normalizeKey(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    private func diskFileURL(forKey key: String) -> URL {
        let digest = SHA256.hash(data: Data(key.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return cacheDirectory.appendingPathComponent("\(hex).png")
    }

    private nonisolated func saveDiskPNG(_ image: UIImage, to url: URL) {
        let dir = url.deletingLastPathComponent()
        Task.detached(priority: .background) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            if let png = image.pngData() {
                try? png.write(to: url, options: .atomic)
            }
        }
    }

    // MARK: - Single Shared Offscreen SVG Rasterizer

    private func acquireRasterLock() async {
        if !rasterBusy {
            rasterBusy = true
            return
        }
        await withCheckedContinuation { continuation in
            rasterWaiters.append(continuation)
        }
    }

    private func releaseRasterLock() {
        if let next = rasterWaiters.first {
            rasterWaiters.removeFirst()
            next.resume()
        } else {
            rasterBusy = false
        }
    }

    private func ensureWebView() -> WKWebView {
        if let existing = rasterWebView {
            attachToWindowIfNeeded(existing)
            return existing
        }
        let cfg = WKWebViewConfiguration()
        cfg.defaultWebpagePreferences.allowsContentJavaScript = false
        let web = WKWebView(frame: CGRect(x: -120, y: -120, width: 64, height: 64), configuration: cfg)
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.isUserInteractionEnabled = false
        web.alpha = 0.01
        web.navigationDelegate = self
        attachToWindowIfNeeded(web)
        rasterWebView = web
        return web
    }

    private func attachToWindowIfNeeded(_ web: WKWebView) {
        guard web.superview == nil else { return }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first
        window?.addSubview(web)
    }

    private func rasterizeSVG(_ svgMarkup: String) async -> UIImage? {
        await acquireRasterLock()
        defer { releaseRasterLock() }

        let sanitized = svgMarkup.replacingOccurrences(of: "<script", with: "<!--", options: .caseInsensitive)
        let html = """
        <!doctype html><html><head><meta charset="utf-8"><style>
        html,body{margin:0;padding:0;width:64px;height:64px;background:transparent;display:flex;align-items:center;justify-content:center;overflow:hidden}
        svg{width:54px;height:54px;max-width:54px;max-height:54px;display:block}
        </style></head><body>\(sanitized)</body></html>
        """

        let web = ensureWebView()
        let loaded = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            self.activeLoadContinuation = continuation
            web.loadHTMLString(html, baseURL: nil)
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                if let pending = self?.activeLoadContinuation {
                    self?.activeLoadContinuation = nil
                    pending.resume(returning: false)
                }
            }
        }
        guard loaded else { return nil }

        let snapConfig = WKSnapshotConfiguration()
        snapConfig.rect = CGRect(x: 0, y: 0, width: 64, height: 64)
        snapConfig.snapshotWidth = 64
        snapConfig.afterScreenUpdates = true

        return await withCheckedContinuation { continuation in
            web.takeSnapshot(with: snapConfig) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }
}

extension StockLogoStore: WKNavigationDelegate {
    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        activeLoadContinuation?.resume(returning: true)
        activeLoadContinuation = nil
    }

    public func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        activeLoadContinuation?.resume(returning: false)
        activeLoadContinuation = nil
    }

    public func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        activeLoadContinuation?.resume(returning: false)
        activeLoadContinuation = nil
    }
}

/// 极简冰块风股票公司图标视图（接入 `global-stock-logos` 真源，无图标时优雅回落冰晶首字标）
public struct StockLogoView: View {
    public let symbol: String
    public var size: CGFloat = 34
    public var accentTone: String = "flat"

    @State private var image: UIImage?

    public init(symbol: String, size: CGFloat = 34, accentTone: String = "flat") {
        self.symbol = symbol
        self.size = size
        self.accentTone = accentTone
        self._image = State(initialValue: StockLogoStore.shared.cachedImage(for: symbol))
    }

    public var body: some View {
        let radius = max(8, size * 0.28)
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)

        ZStack {
            if let image {
                shape
                    .fill(Color.white)
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(size * 0.14)
            } else {
                let color = IcePalette.toneColor(accentTone)
                let tint = color == IcePalette.inkSecondary ? IcePalette.sky : color
                shape
                    .fill(tint.opacity(0.09))
                Text(String(symbol.prefix(4)))
                    .font(.system(size: max(9, size * 0.28), weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(IcePalette.hairline, lineWidth: 0.9)
        )
        .task(id: symbol) {
            if image == nil {
                image = await StockLogoStore.shared.loadLogo(for: symbol)
            }
        }
    }
}
