import SwiftUI

/// Curated 24x24 rounded two-tone editorial & domain icons from Keyline Icons (MIT License).
/// System navigation chrome (chevrons, back/share/search, 4+1 Liquid Glass TabBar) stays on native SF Symbols.
public enum IceIcon: String, CaseIterable, Hashable, Sendable {
    // Channel & Editorial Badges
    case sunrise = "kl-sunrise"
    case activitySparkles = "kl-activity-sparkles"
    case bookSparkles = "kl-book-sparkles"
    case sparkles = "kl-sparkles"

    // Domain & Explore Dimensions
    case cpu = "kl-cpu"
    case globe = "kl-globe"
    case chartPie = "kl-chart-pie"
    case candlestick = "kl-candlestick"
    case chartColumn = "kl-chart-column"
    case target = "kl-target"
    case layers = "kl-layers"

    // Settings, BYOK & Security
    case key = "kl-key"
    case shieldLock = "kl-shield-lock"
    case shieldCheck = "kl-shield-check"
    case cloudSparkles = "kl-cloud-sparkles"
    case cloudOff = "kl-cloud-off"
    case bellRing = "kl-bell-ring"

    // Empty & Status States
    case star = "kl-star"
    case bookmark = "kl-bookmark"
    case wifiAlert = "kl-wifi-alert"
    case searchEmpty = "kl-search-empty"
    case building = "kl-building"
    case fileText = "kl-file-text"

    public var assetName: String { rawValue }
}

/// Three-tier emphasis container grammar inspired by Keyline Icons:
/// - `bare`: slips cleanly inline with text or compact banners without extra chrome.
/// - `square`: soft same-hue mist tile that anchors a settings section, Explore tab, or perk row.
/// - `filledSquare`: vivid same-hue gradient tile with a frosty-white two-tone glyph for focal report channels.
/// - `circle`: calm luminous halo for empty states, offline views, and confirmations.
public enum IceGlyphContainer: Equatable, Sendable {
    case bare(CGFloat = 17)
    case square(CGFloat = 30)
    case filledSquare(CGFloat = 36)
    case circle(CGFloat = 56)
}

/// Renders a curated two-tone vector `IceIcon` tinted to any `IceHue` (or custom color),
/// preserving the SVG's translucent fill-plate depth through CoreSVG template alpha channels.
public struct IceGlyph: View {
    public let icon: IceIcon
    public let hue: IceHue
    public let container: IceGlyphContainer
    public var customColor: Color?

    public init(
        _ icon: IceIcon,
        hue: IceHue = .sky,
        container: IceGlyphContainer = .bare(),
        color: Color? = nil
    ) {
        self.icon = icon
        self.hue = hue
        self.container = container
        self.customColor = color
    }

    private var tintColor: Color {
        customColor ?? hue.mark
    }

    public var body: some View {
        Group {
            switch container {
            case .bare(let size):
                vectorImage(size: size)
                    .foregroundStyle(tintColor)

            case .square(let size):
                vectorImage(size: size * 0.56)
                    .foregroundStyle(tintColor)
                    .frame(width: size, height: size)
                    .background(
                        hue.pillFill,
                        in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                            .strokeBorder(hue.pillBorder, lineWidth: 0.7)
                    )

            case .filledSquare(let size):
                vectorImage(size: size * 0.54)
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background(
                        hue.iconGradient,
                        in: RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                    )
                    .shadow(color: hue.mark.opacity(0.22), radius: 5, x: 0, y: 2)

            case .circle(let size):
                vectorImage(size: size * 0.48)
                    .foregroundStyle(tintColor)
                    .frame(width: size, height: size)
                    .background(hue.mistGradient, in: Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(hue.cardBorder, lineWidth: 0.85)
                    )
            }
        }
        .accessibilityHidden(true)
    }

    private func vectorImage(size: CGFloat) -> some View {
        Image(icon.assetName)
            .renderingMode(.template)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size, height: size)
    }
}

/// Pure-white frameless editorial empty/error state backed by a circular two-tone Keyline glyph.
public struct IceEmptyStateView: View {
    public let icon: IceIcon
    public let title: String
    public var description: String?
    public var hue: IceHue
    public var actionTitle: String?
    public var action: (() -> Void)?

    public init(
        icon: IceIcon,
        title: String,
        description: String? = nil,
        hue: IceHue = .sky,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.description = description
        self.hue = hue
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        VStack(spacing: 12) {
            IceGlyph(icon, hue: hue, container: .circle(58))
                .padding(.bottom, 2)

            Text(title)
                .font(.headline.weight(.bold))
                .foregroundStyle(IcePalette.ink)
                .multilineTextAlignment(.center)

            if let description, !description.isEmpty {
                Text(description)
                    .font(.footnote)
                    .foregroundStyle(IcePalette.inkSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .frame(maxWidth: 296)
            }

            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .frame(minHeight: 40)
                        .background(IcePalette.primaryPillGradient, in: Capsule(style: .continuous))
                        .shadow(color: IceHue.sky.mark.opacity(0.20), radius: 6, x: 0, y: 2)
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
    }
}
