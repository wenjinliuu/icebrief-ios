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

/// A fixed-camera Cycles render. Market depth and divergence stay in the adjacent readings.
struct LivingIceCoreView: View {
    let band: IceThermalBand
    let size: CGFloat
    var animated = true

    var body: some View {
        IceMotionContainer(animated: animated) { playing in
            IceLoopImage(poster: band.posterName, url: playing ? band.loopURL : nil)
        }
        .frame(width: size, height: size)
    }
}

private let staticIceMotion = ProcessInfo.processInfo.arguments.contains("-icebrief-static-motion")

/// The same visibility, power and accessibility policy applies to all ice art.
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

struct IceLoopImage: View {
    let poster: String
    let url: URL?

    var body: some View {
        Image(decorative: poster, bundle: .main)
            .resizable()
            .renderingMode(.original)
            .overlay {
                if let url {
                    IceLoopSurface(url: url).id(url)
                }
            }
    }
}

/// No controls or gesture recognizers: the enclosing market button owns taps.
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
