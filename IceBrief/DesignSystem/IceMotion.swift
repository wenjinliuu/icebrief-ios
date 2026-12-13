import SwiftUI

/// IceBrief V4 — 冰晶物理动效与真 iOS 26 Liquid Glass 交互原语
public enum IceSpring {
    /// 晶脆短回弹：按钮点按、星标点亮、卡片聚焦
    public static let crisp: Animation = .spring(duration: 0.28, bounce: 0.14)
    /// 液态融冰：Liquid Glass 胶囊滑移、筛选与视角切换
    public static let liquid: Animation = .spring(duration: 0.36, bounce: 0.16)
    /// 舒展展开：冰核进入冰度全景、雷达多边形展开
    public static let unfold: Animation = .spring(duration: 0.48, bounce: 0.10)
}

/// 冰脆微压反馈按钮样式（轻压微缩 0.975 + 光学清晰回弹，不干扰 ScrollView 手势）
public struct IceCrystallineButtonStyle: ButtonStyle {
    public var pressedScale: CGFloat

    public init(pressedScale: CGFloat = 0.975) {
        self.pressedScale = pressedScale
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(IceSpring.crisp, value: configuration.isPressed)
    }
}

/// iOS 26 真 Liquid Glass 液态分段切换器：
/// - 基于 `GlassEffectContainer` + `.glassEffect(.regular.interactive(), in: .capsule)` + `glassEffectID`
/// - 每个选项都是原生 `Button`，兼容 VoiceOver 与 UI 自动化测试，并自带 `.selection` 触感反馈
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
    @Namespace private var glassNS
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(selection: Binding<Selection>, options: [Option]) {
        self._selection = selection
        self.options = options
    }

    public var body: some View {
        GlassEffectContainer(spacing: 4) {
            HStack(spacing: 4) {
                ForEach(options) { opt in
                    let isSelected = selection == opt.id
                    Button {
                        guard selection != opt.id else { return }
                        if reduceMotion {
                            selection = opt.id
                        } else {
                            withAnimation(IceSpring.liquid) {
                                selection = opt.id
                            }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            if let icon = opt.systemImage {
                                Image(systemName: icon)
                                    .font(.caption.weight(.semibold))
                            }
                            Text(opt.title)
                                .font(.footnote.weight(isSelected ? .bold : .semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .foregroundStyle(isSelected ? IcePalette.ink : IcePalette.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 36)
                        .padding(.horizontal, 10)
                        .contentShape(Capsule())
                        .background {
                            if isSelected {
                                Capsule(style: .continuous)
                                    .fill(Color.white)
                                    .shadow(color: IcePalette.sky.opacity(0.14), radius: 6, x: 0, y: 2)
                                    .matchedGeometryEffect(id: "ice_segment_thumb", in: glassNS)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .glassEffect(.regular.interactive(), in: .capsule)
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// iOS 26 真 Liquid Glass 液态筛选胶囊轨（支持横向滚动 + 选中项晶蓝折射融合 + 触感反馈）
public struct IceLiquidFilterStrip<Item: Identifiable & Hashable>: View where Item.ID: Sendable {
    public let items: [Item]
    @Binding public var selection: Item
    public let title: (Item) -> String
    public var accent: Color = IcePalette.sky

    @Namespace private var filterNS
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
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(items) { item in
                        let isSelected = selection == item
                        Button {
                            guard selection != item else { return }
                            if reduceMotion {
                                selection = item
                            } else {
                                withAnimation(IceSpring.liquid) {
                                    selection = item
                                }
                            }
                        } label: {
                            Text(title(item))
                                .font(.footnote.weight(isSelected ? .bold : .medium))
                                .foregroundStyle(isSelected ? Color.white : IcePalette.inkSecondary)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 34)
                                .glassEffect(
                                    isSelected
                                        ? .regular.tint(accent).interactive()
                                        : .regular.interactive(),
                                    in: .capsule
                                )
                                .glassEffectID(item.id, in: filterNS)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// 静谧实时呼吸指示点（遵守 Reduce Motion，绝不喧宾夺主）
public struct IceLivePulseDot: View {
    public var color: Color = IcePalette.aqua
    public var size: CGFloat = 7
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(color: Color = IcePalette.aqua, size: CGFloat = 7) {
        self.color = color
        self.size = size
    }

    public var body: some View {
        ZStack {
            if !reduceMotion {
                Circle()
                    .fill(color.opacity(0.32))
                    .frame(width: size * 2.1, height: size * 2.1)
                    .phaseAnimator([false, true]) { content, expanded in
                        content
                            .scaleEffect(expanded ? 1.15 : 0.65)
                            .opacity(expanded ? 0.0 : 0.65)
                    } animation: { _ in
                        .easeOut(duration: 2.0)
                    }
            }
            Circle()
                .fill(color)
                .frame(width: size, height: size)
        }
        .frame(width: size * 2.1, height: size * 2.1)
    }
}

/// 横向刊物封面微透视滚动过渡（尊重 Reduce Motion）
public struct IceHorizontalCardScrollEffect: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.scrollTransition(.interactive, axis: .horizontal) { view, phase in
                view
                    .scaleEffect(phase.isIdentity ? 1.0 : 0.965)
                    .opacity(phase.isIdentity ? 1.0 : 0.88)
            }
        }
    }
}

public extension View {
    func iceCrystallinePress(scale: CGFloat = 0.975) -> some View {
        buttonStyle(IceCrystallineButtonStyle(pressedScale: scale))
    }

    func iceHorizontalCardScrollTransition() -> some View {
        modifier(IceHorizontalCardScrollEffect())
    }
}
