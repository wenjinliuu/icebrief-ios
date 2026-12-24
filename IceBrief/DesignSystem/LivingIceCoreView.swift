import AVFoundation
import SwiftUI
import UIKit

extension IceThermalBand {
    // File names are independent of the localized band names and their display order.
    var iceAssetName: String {
        switch self {
        case .deepFreeze: "ice-deep-freeze"
        case .hardFrost: "ice-hard-frost"
        case .lightChill: "ice-light-chill"
        case .icePoint: "ice-neutral"
        case .earlyThaw: "ice-early-thaw"
        case .warming: "ice-warming"
        case .boiling: "ice-boiling"
        }
    }

    var posterName: String { iceAssetName + "-still.jpg" }
    var loopURL: URL? { Bundle.main.url(forResource: iceAssetName, withExtension: "mp4") }
}

/// Real-time 3D Interactive Optical Crystal Cube (SceneKit PBR + Metal Prismatic Fresnel + CoreMotion Gyroscope).
/// - When `animated == true`: runs real-time 60fps 3D crystal with 360° inertial finger rotation & live gyroscope reflections.
/// - When `animated == false` or `-icebrief-static-motion`: renders an ultra-bright offscreen PBR snapshot of the exact same 3D crystal
///   so Hero, IceLab, 7-band Glossary, Settings, and 2× IceCard exports stay 100% cohesive & crystal-clear with transparent alpha!
struct LivingIceCoreView: View {
    let band: IceThermalBand
    let size: CGFloat
    var animated = true
    var interactive = false
    var temperature: Double? = nil
    var onInteract: (() -> Void)? = nil

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    private var effectiveTemperature: Double {
        temperature ?? band.representativeTemperature
    }

    private var shouldRunLive3D: Bool {
        animated && scenePhase == .active && !reduceMotion && !lowPower && !staticIceMotion
    }

    var body: some View {
        Group {
            if shouldRunLive3D {
                CrystalIceSceneView(
                    temperature: effectiveTemperature,
                    animated: true,
                    interactive: interactive,
                    onInteract: onInteract
                )
            } else {
                let px = max(192, min(512, Int((size * 2.5).rounded())))
                Image(uiImage: CrystalIceSnapshotCache.snapshot(temperature: effectiveTemperature, pixelSize: px))
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            }
        }
        .frame(width: size, height: size)
        .onAppear {
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .accessibilityHidden(!interactive)
    }
}

private let staticIceMotion = ProcessInfo.processInfo.arguments.contains("-icebrief-static-motion")

/// Shared visibility, power and accessibility policy for animated indicator clips.
struct IceMotionContainer<Content: View>: View {
    let animated: Bool
    @ViewBuilder let content: (Bool) -> Content

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var inViewport = false
    @State private var appeared = false
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        content(animated && appeared && inViewport && scenePhase == .active &&
                !reduceMotion && !lowPower && !staticIceMotion)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
            .onScrollVisibilityChange(threshold: 0.15) { inViewport = $0 }
            .onAppear {
                lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
                appeared = true
            }
            .onDisappear { appeared = false }
            .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
                lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
    }
}

/// Reliable loader for loose bundled `.jpg`/`.png` artwork outside Asset Catalogs.
public enum IceBundleImageLoader {
    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 128
        return c
    }()

    public static func image(named name: String) -> UIImage? {
        if let hit = cache.object(forKey: name as NSString) {
            return hit
        }
        if let direct = UIImage(named: name) {
            cache.setObject(direct, forKey: name as NSString)
            return direct
        }
        let ns = name as NSString
        let ext = ns.pathExtension
        let stem = ns.deletingPathExtension
        if !ext.isEmpty,
           let url = Bundle.main.url(forResource: stem, withExtension: ext),
           let loaded = UIImage(contentsOfFile: url.path) {
            cache.setObject(loaded, forKey: name as NSString)
            return loaded
        }
        return nil
    }
}

struct IceBundleImage: View {
    let name: String

    var body: some View {
        if let uiImage = IceBundleImageLoader.image(named: name) {
            Image(uiImage: uiImage)
                .resizable()
                .renderingMode(.original)
                .interpolation(.high)
        } else {
            Image(decorative: name, bundle: .main)
                .resizable()
                .renderingMode(.original)
        }
    }
}

struct IceLoopImage: View {
    let poster: String
    let url: URL?

    var body: some View {
        IceBundleImage(name: poster)
            .overlay {
                if let url {
                    IceLoopSurface(url: url).id(url)
                }
            }
    }
}

/// Used by `IceIndicatorView` for 3D depth/crack/rate loops.
private struct IceLoopSurface: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> LoopView { LoopView(url: url) }
    func updateUIView(_ uiView: LoopView, context: Context) {}
    static func dismantleUIView(_ uiView: LoopView, coordinator: ()) { uiView.stop() }

    final class LoopView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }

        private let queue = AVQueuePlayer()
        private var looper: AVPlayerLooper?
        private var preparation: Task<Void, Never>?

        init(url: URL) {
            super.init(frame: .zero)
            isOpaque = false
            isUserInteractionEnabled = false
            queue.isMuted = true
            queue.preventsDisplaySleepDuringVideoPlayback = false
            queue.allowsExternalPlayback = false
            (layer as? AVPlayerLayer)?.player = queue

            preparation = Task { [weak self] in
                let asset = AVURLAsset(url: url)
                guard let duration = try? await asset.load(.duration),
                      duration.isNumeric, duration.seconds > 0,
                      !Task.isCancelled, let self else { return }
                looper = AVPlayerLooper(player: queue, templateItem: AVPlayerItem(asset: asset))
                queue.play()
            }
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError() }

        func stop() {
            preparation?.cancel()
            queue.pause()
            (layer as? AVPlayerLayer)?.player = nil
            looper?.disableLooping()
            looper = nil
            queue.removeAllItems()
        }
    }
}
