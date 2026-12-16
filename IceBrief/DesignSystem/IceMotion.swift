import Foundation
import SwiftUI

/// IceBrief V5 — 冰晶物理动效、券商级下划线导航与 iOS 26 Liquid Glass 悬浮控件
public enum IceSpring {
    public static let crisp: Animation = .spring(duration: 0.26, bounce: 0.12)
    public static let liquid: Animation = .spring(duration: 0.34, bounce: 0.14)
    public static let unfold: Animation = .spring(duration: 0.46, bounce: 0.10)
}

/// 冰脆微压反馈按钮样式
public struct IceCrystallineButtonStyle: ButtonStyle {
    public var pressedScale: CGFloat

    public init(pressedScale: CGFloat = 0.975) {
        self.pressedScale = pressedScale
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(IceSpring.crisp, value: configuration.isPressed)
    }
}

/// 右上角统一浮动 Liquid Glass 搜索按钮（供各一级页面共享，随时秒搜标的/环节/冰析）
/// - 在隐藏导航栏的自定义页眉（如「今日」）上使用显式 `.glassEffect(.regular.interactive(), in: .circle)`
/// - 在系统 `.toolbar` 内使用原生图标按钮，由 iOS 26 自动提供单层 Liquid Glass，严守「玻璃不套玻璃」铁律
public struct IceFloatingSearchButton: View {
    public let inSystemToolbar: Bool
    public let action: () -> Void

    public init(inSystemToolbar: Bool = false, action: @escaping () -> Void) {
        self.inSystemToolbar = inSystemToolbar
        self.action = action
    }

    public var body: some View {
        if inSystemToolbar {
            Button(action: action) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(IcePalette.ink)
            }
            .accessibilityLabel("搜索标的、行业或冰析")
            .accessibilityIdentifier("global_floating_search_button")
        } else {
            Button(action: action) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(IcePalette.ink)
                    .frame(width: 38, height: 38)
                    .glassEffect(.regular.interactive(), in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("搜索标的、行业或冰析")
            .accessibilityIdentifier("global_floating_search_button")
        }
    }
}

/// 专业券商级纯白细下划线分段条（用于个股 `概览 | 财报 | 资讯 | 简况` 与自选分段，零厚重胶囊负担）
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

    @Namespace private var underlineNS
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(selection: Binding<Selection>, options: [Option], equalWidth: Bool = true) {
        self._selection = selection
        self.options = options
        self.equalWidth = equalWidth
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: equalWidth ? 0 : 22) {
                ForEach(options) { opt in
                    let isSelected = selection == opt.id
                    Button {
                        guard selection != opt.id else { return }
                        if reduceMotion {
                            selection = opt.id
                        } else {
                            withAnimation(IceSpring.crisp) {
                                selection = opt.id
                            }
                        }
                    } label: {
                        VStack(spacing: 9) {
                            Text(opt.title)
                                .font(.subheadline.weight(isSelected ? .bold : .medium))
                                .foregroundStyle(isSelected ? IcePalette.ink : IcePalette.inkSecondary)
                                .lineLimit(1)
                                .padding(.top, 10)

                            ZStack {
                                Rectangle()
                                    .fill(Color.clear)
                                    .frame(height: 2.2)
                                if isSelected {
                                    Capsule(style: .continuous)
                                        .fill(IcePalette.ink)
                                        .frame(width: 24, height: 2.2)
                                        .matchedGeometryEffect(id: "ice_underline_indicator", in: underlineNS)
                                }
                            }
                        }
                        .frame(maxWidth: equalWidth ? .infinity : nil)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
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

/// 精炼中性/液态分段切换器（纯白画布上清爽紧凑，无过度阴影）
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
        HStack(spacing: 3) {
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
                    HStack(spacing: 4) {
                        if let icon = opt.systemImage {
                            Image(systemName: icon)
                                .font(.caption.weight(.semibold))
                        }
                        Text(opt.title)
                            .font(.footnote.weight(isSelected ? .bold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundStyle(isSelected ? IcePalette.ink : IcePalette.inkSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 33)
                    .padding(.horizontal, 8)
                    .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color.white)
                                .shadow(color: Color.black.opacity(0.06), radius: 3, x: 0, y: 1)
                                .matchedGeometryEffect(id: "ice_segment_thumb", in: segNS)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// 轻盈横向筛选条（纯白底上的高对比墨色/冰蓝胶囊，干净克制）
public struct IceLiquidFilterStrip<Item: Identifiable & Hashable>: View where Item.ID: Sendable {
    public let items: [Item]
    @Binding public var selection: Item
    public let title: (Item) -> String
    public var accent: Color = IcePalette.ink

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        items: [Item],
        selection: Binding<Item>,
        accent: Color = IcePalette.ink,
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
                            .padding(.horizontal, 13)
                            .frame(minHeight: 32)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isSelected ? accent : IcePalette.subSurface)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// 静谧实时呼吸指示点
public struct IceLivePulseDot: View {
    public var color: Color = IcePalette.aqua
    public var size: CGFloat = 6.5
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let forceStaticMotion = ProcessInfo.processInfo.arguments.contains("-icebrief-static-motion")

    public init(color: Color = IcePalette.aqua, size: CGFloat = 6.5) {
        self.color = color
        self.size = size
    }

    public var body: some View {
        ZStack {
            if !reduceMotion && !Self.forceStaticMotion {
                Circle()
                    .fill(color.opacity(0.28))
                    .frame(width: size * 2.0, height: size * 2.0)
                    .phaseAnimator([false, true]) { content, expanded in
                        content
                            .scaleEffect(expanded ? 1.15 : 0.65)
                            .opacity(expanded ? 0.0 : 0.60)
                    } animation: { _ in
                        .easeOut(duration: 2.0)
                    }
            }
            Circle()
                .fill(color)
                .frame(width: size, height: size)
        }
        .frame(width: size * 2.0, height: size * 2.0)
    }
}

/// 横向刊物封面微透视滚动过渡
public struct IceHorizontalCardScrollEffect: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.scrollTransition(.interactive, axis: .horizontal) { view, phase in
                view
                    .scaleEffect(phase.isIdentity ? 1.0 : 0.97)
                    .opacity(phase.isIdentity ? 1.0 : 0.90)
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
