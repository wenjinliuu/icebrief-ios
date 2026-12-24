import Foundation
import SwiftUI

/// IceBrief V8 — Tactile Spring Physics, Elevated Pill Controls & iOS 26 Liquid Glass Motion
public enum IceSpring {
    public static let crisp: Animation = .spring(duration: 0.20, bounce: 0.06)
    public static let liquid: Animation = .spring(duration: 0.28, bounce: 0.10)
    public static let unfold: Animation = .spring(duration: 0.38, bounce: 0.06)
    public static let forceStaticMotion = ProcessInfo.processInfo.arguments.contains("-icebrief-static-motion")
}

/// Tactile press button style inspired by Bencho / Transitions.dev micro-interactions.
public struct IceCrystallineButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public var pressedScale: CGFloat

    public init(pressedScale: CGFloat = 0.972) {
        self.pressedScale = pressedScale
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(reduceMotion ? nil : IceSpring.crisp, value: configuration.isPressed)
    }
}

/// ButtonStyle without iOS `.plain` press-dimming fade, keeping tab titles & underlines razor-sharp on tap.
private struct IceNoDimButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}

/// Clean underline tab bar with a luminous same-hue Ice-Blue gradient capsule indicator.
public struct IceUnderlineTabBar<Selection: Hashable>: View {
    public struct Option: Identifiable {
        public let id: Selection
        public let title: String

        public init(id: Selection, title: String) {
            self.id = id
            self.title = title
        }
    }

    @Binding public var selection: Selection
    public let options: [Option]
    public var equalWidth: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(selection: Binding<Selection>, options: [Option], equalWidth: Bool = true) {
        self._selection = selection
        self.options = options
        self.equalWidth = equalWidth
    }

    public var body: some View {
        let disableAnim = reduceMotion || IceSpring.forceStaticMotion
        VStack(spacing: 0) {
            HStack(spacing: equalWidth ? 0 : 22) {
                ForEach(options) { opt in
                    let isSelected = selection == opt.id
                    Button {
                        guard selection != opt.id else { return }
                        if disableAnim {
                            selection = opt.id
                        } else {
                            withAnimation(IceSpring.crisp) {
                                selection = opt.id
                            }
                        }
                    } label: {
                        VStack(spacing: 9) {
                            Text(LocalizedStringKey(opt.title))
                                .font(.subheadline.weight(isSelected ? .bold : .medium))
                                .foregroundStyle(isSelected ? IcePalette.ink : IcePalette.inkSecondary)
                                .lineLimit(1)
                                .padding(.top, 10)

                            if isSelected {
                                Capsule(style: .continuous)
                                    .fill(IcePalette.brandGradient)
                                    .frame(width: 34, height: 3.5)
                            } else {
                                Color.clear
                                    .frame(width: 34, height: 3.5)
                            }
                        }
                        .frame(maxWidth: equalWidth ? .infinity : nil, minHeight: 44, alignment: .bottom)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(IceNoDimButtonStyle())
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
                if !equalWidth {
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, equalWidth ? 8 : 16)
            .background(Color.white)

            IceHairline()
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// Refined elevated floating-pill segmented control (cool mist track + crisp elevated white thumb + Ice-Blue selected ink).
/// Replaces heavy solid blue bricks with clean iOS 26 tactile craft.
public struct IceLiquidSegmentedBar<Selection: Hashable>: View {
    public struct Option: Identifiable {
        public let id: Selection
        public let title: String
        public let systemImage: String?

        public init(id: Selection, title: String, systemImage: String? = nil) {
            self.id = id
            self.title = title
            self.systemImage = systemImage
        }
    }

    @Binding public var selection: Selection
    public let options: [Option]
    @Namespace private var segNS
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(selection: Binding<Selection>, options: [Option]) {
        self._selection = selection
        self.options = options
    }

    public var body: some View {
        let disableAnim = reduceMotion || IceSpring.forceStaticMotion
        HStack(spacing: 3) {
            ForEach(options) { opt in
                let isSelected = selection == opt.id
                Button {
                    guard selection != opt.id else { return }
                    if disableAnim {
                        selection = opt.id
                    } else {
                        withAnimation(IceSpring.crisp) { selection = opt.id }
                    }
                } label: {
                    HStack(spacing: 4.5) {
                        if let icon = opt.systemImage {
                            Image(systemName: icon)
                                .font(.caption.weight(.semibold))
                        }
                        Text(LocalizedStringKey(opt.title))
                            .font(.footnote.weight(isSelected ? .bold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundStyle(isSelected ? IcePalette.sky : IcePalette.inkSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 34)
                    .padding(.horizontal, 10)
                    .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .background {
                        if disableAnim {
                            // Always-present non-inserting thumb prevents SwiftUI implicit opacity transition lag on tab switch
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(isSelected ? Color.white : Color.clear)
                                .shadow(
                                    color: isSelected
                                        ? Color(.sRGB, red: 16 / 255, green: 42 / 255, blue: 88 / 255, opacity: 0.08)
                                        : .clear,
                                    radius: 4,
                                    x: 0,
                                    y: 1.5
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(
                                            isSelected ? IceHue.sky.pillBorder.opacity(0.82) : Color.clear,
                                            lineWidth: 0.75
                                        )
                                )
                        } else if isSelected {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.white)
                                .shadow(
                                    color: Color(.sRGB, red: 16 / 255, green: 42 / 255, blue: 88 / 255, opacity: 0.08),
                                    radius: 4,
                                    x: 0,
                                    y: 1.5
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(IceHue.sky.pillBorder.opacity(0.82), lineWidth: 0.75)
                                )
                                .matchedGeometryEffect(id: "ice_segment_thumb", in: segNS)
                        }
                    }
                    .transaction { tx in
                        if disableAnim { tx.animation = nil }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(LocalizedStringKey(opt.title)))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .animation(disableAnim ? nil : IceSpring.crisp, value: selection)
        .padding(3.5)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(IcePalette.subSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(IcePalette.hairline, lineWidth: 0.65)
        )
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// Horizontal category filter capsules with luminous same-hue Ice-Blue gradient selection.
public struct IceLiquidFilterStrip<Item: Identifiable & Hashable>: View where Item.ID: Sendable {
    public let items: [Item]
    @Binding public var selection: Item
    public let title: (Item) -> String
    public var accent: Color = IcePalette.sky

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        items: [Item],
        selection: Binding<Item>,
        accent: Color = IcePalette.sky,
        title: @escaping (Item) -> String
    ) {
        self.items = items
        self._selection = selection
        self.accent = accent
        self.title = title
    }

    public var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(items) { item in
                    let isSelected = selection == item
                    Button {
                        guard selection != item else { return }
                        if reduceMotion {
                            selection = item
                        } else {
                            withAnimation(IceSpring.crisp) {
                                selection = item
                            }
                        }
                    } label: {
                        Text(title(item))
                            .font(.footnote.weight(isSelected ? .bold : .medium))
                            .foregroundStyle(isSelected ? Color.white : IcePalette.inkSecondary)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 34)
                            .background {
                                if isSelected {
                                    Capsule(style: .continuous)
                                        .fill(
                                            accent == IcePalette.ink
                                                ? LinearGradient(colors: [HeatScale.color(0x2d3550), IcePalette.ink], startPoint: .topLeading, endPoint: .bottomTrailing)
                                                : IcePalette.primaryPillGradient
                                        )
                                        .shadow(color: (accent == IcePalette.ink ? IcePalette.ink : IceHue.sky.mark).opacity(0.18), radius: 5, x: 0, y: 2)
                                } else {
                                    Capsule(style: .continuous)
                                        .fill(IcePalette.subSurface)
                                }
                            }
                            .overlay {
                                if !isSelected {
                                    Capsule(style: .continuous)
                                        .strokeBorder(IcePalette.hairline, lineWidth: 0.7)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// Calm live status breathing dot (honors Reduce Motion and `-icebrief-static-motion`).
public struct IceLivePulseDot: View {
    public var color: Color = IcePalette.mintLight
    public var size: CGFloat = 6.5
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let forceStaticMotion = ProcessInfo.processInfo.arguments.contains("-icebrief-static-motion")

    public init(color: Color = IcePalette.mintLight, size: CGFloat = 6.5) {
        self.color = color
        self.size = size
    }

    public var body: some View {
        ZStack {
            if !reduceMotion && !Self.forceStaticMotion {
                Circle()
                    .fill(color.opacity(0.28))
                    .frame(width: size * 2.1, height: size * 2.1)
                    .phaseAnimator([false, true]) { content, expanded in
                        content
                            .scaleEffect(expanded ? 1.25 : 0.65)
                            .opacity(expanded ? 0.0 : 0.62)
                    } animation: { _ in
                        .easeOut(duration: 2.0)
                    }
            }
            Circle()
                .fill(
                    LinearGradient(
                        colors: [color.opacity(0.75), color],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)
        }
        .frame(width: size * 2.1, height: size * 2.1)
    }
}

/// Subtle horizontal scroll perspective transition for report carousels & V9 Bento decks.
public struct IceHorizontalCardScrollEffect: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public var enableTilt: Bool = false

    public init(enableTilt: Bool = false) {
        self.enableTilt = enableTilt
    }

    public func body(content: Content) -> some View {
        if reduceMotion || IceSpring.forceStaticMotion {
            content
        } else {
            content.scrollTransition(.interactive, axis: .horizontal) { view, phase in
                view
                    .scaleEffect(phase.isIdentity ? 1.0 : 0.955)
                    .opacity(phase.isIdentity ? 1.0 : 0.88)
                    .rotation3DEffect(
                        .degrees(enableTilt ? phase.value * -5.5 : 0),
                        axis: (x: 0, y: 1, z: 0),
                        perspective: 0.55
                    )
                    .offset(y: phase.isIdentity ? 0 : 4)
            }
        }
    }
}

public extension View {
    func iceCrystallinePress(scale: CGFloat = 0.972) -> some View {
        buttonStyle(IceCrystallineButtonStyle(pressedScale: scale))
    }

    func iceHorizontalCardScrollTransition(tilt: Bool = false) -> some View {
        modifier(IceHorizontalCardScrollEffect(enableTilt: tilt))
    }
}
