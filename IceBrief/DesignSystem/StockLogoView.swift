import CryptoKit
import SwiftDraw
import SwiftUI
import UIKit

/// 120fps 全球股票真实图标缓存与纯 CoreGraphics 矢量光栅化引擎：
/// - 数据真源：`https://ima-research-options.wenjinuu.workers.dev/app/v1/logo/<symbol>`
///   （后端代理 `wenjinliuu/global-stock-logos` + `logo-overrides` + TradingView/FMP 并由 R2 缓存）
/// - L1 内存缓存（`NSCache`）零闪烁同步命中 + L2 磁盘 3× PNG 持久缓存（冷启动瞬时呈现）
/// - 针对仓库中的矢量 `.svg`，使用纯 Swift CoreGraphics 引擎（SwiftDraw）在后台线程毫秒级光栅化为 3× Retina PNG，
///   零 WebKit 进程、零主线程阻塞、列表 120fps 顺滑滚动。
@MainActor
public final class StockLogoStore {
    public static let shared = StockLogoStore()

    private let memoryCache = NSCache<NSString, UIImage>()
    private var missedKeys = Set<String>()
    private var inflight: [String: Task<UIImage?, Never>] = [:]
    private let cacheDirectory: URL
    private let session: URLSession

    private init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        self.cacheDirectory = base.appendingPathComponent("IceBriefStockLogosV2", isDirectory: true)
        let cfg = URLSessionConfiguration.default
        cfg.requestCachePolicy = .returnCacheDataElseLoad
        cfg.timeoutIntervalForRequest = 10
        self.session = URLSession(configuration: cfg)
        memoryCache.countLimit = 400
    }

    public func cachedImage(for symbol: String) -> UIImage? {
        let key = normalizeKey(symbol)
        guard !key.isEmpty else { return nil }
        return memoryCache.object(forKey: key as NSString)
    }

    /// 纯后台线程 CoreGraphics SVG 光栅化（显式传入 scale 避免触碰主线程 `UIScreen.main`）
    public nonisolated static func renderSVGImage(
        data: Data,
        pointSize: CGFloat = 64,
        scale: CGFloat = 3.0
    ) -> UIImage? {
        guard let svg = SVG(data: data) else { return nil }
        return svg.rasterize(size: CGSize(width: pointSize, height: pointSize), scale: scale)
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
            let diskFile = self.diskFileURL(forKey: key)

            // L2 磁盘 3× PNG 缓存（后台线程读盘，不阻塞主线程）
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

                // 后台线程统一解码光栅图（PNG/JPEG/WebP）或纯 CoreGraphics 光栅化 SVG
                let decoded: UIImage? = await Task.detached(priority: .userInitiated) {
                    if let raster = UIImage(data: data) {
                        return raster
                    }
                    return StockLogoStore.renderSVGImage(data: data, pointSize: 64, scale: 3.0)
                }.value

                if let decoded {
                    self.memoryCache.setObject(decoded, forKey: key as NSString)
                    self.saveDiskPNG(decoded, to: diskFile)
                    return decoded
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
}

/// 极简冰块风股票公司图标视图（接入 `global-stock-logos` 56×56 全出血品牌真源，无图标时优雅回落冰晶首字标）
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
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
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
            shape.strokeBorder(IcePalette.hairline.opacity(0.9), lineWidth: 0.75)
        )
        .task(id: symbol) {
            if image == nil {
                image = await StockLogoStore.shared.loadLogo(for: symbol)
            }
        }
    }
}
