import SwiftUI

struct IceIndicatorView: View {
    let indicator: IceIndicator
    var animated = true

    var body: some View {
        IceMotionContainer(animated: animated) { playing in
            switch indicator {
            case .rate(let change):
                let rate = IceIndicator.Rate(change: change)
                IceLoopImage(poster: rate.poster, url: playing ? rate.loop : nil)
            case .depth(let score):
                let height = Double(score)
                IcePose(sequence: .strata, position: height)
                    .animation(playing ? .easeInOut(duration: 0.7) : nil, value: height)
            case .crack(let spread):
                let position = IceIndicator.crackPosition(spread)
                IcePose(sequence: .rift, position: position)
                    .animation(playing ? .easeInOut(duration: 0.85) : nil, value: position)
            }
        }
        .aspectRatio(432.0 / 268.0, contentMode: .fit)
    }
}

/// Animate only changes in the reading. Uses `IceBundleImage` backed by `UIImage(named:)` so
/// every pre-rendered strata/rift still frame displays reliably on device and simulator.
private struct IcePose: View, Animatable {
    let sequence: IceIndicator.Sequence
    var position: Double

    nonisolated var animatableData: Double {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        IceBundleImage(name: sequence.frameName(at: position))
            .overlay {
                if sequence == .strata {
                    // Project the left front edge using the fixed orthographic camera.
                    GeometryReader { proxy in
                        let left = proxy.size.width * 0.075
                        let right = proxy.size.width * 0.111
                        let base = proxy.size.height * 0.774
                        let top = base - proxy.size.height * 0.00496 * min(98, max(10, position))
                        Path { path in
                            path.move(to: CGPoint(x: right, y: top))
                            path.addLine(to: CGPoint(x: left, y: top))
                            path.addLine(to: CGPoint(x: left, y: base))
                            path.addLine(to: CGPoint(x: right, y: base))
                        }
                        .stroke(IcePalette.deepFrost.opacity(0.7), lineWidth: 1)
                    }
                }
            }
    }
}
