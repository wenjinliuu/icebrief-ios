import SwiftUI

/// 统一的「事件速览」展示模型：同时适配首页/全屏快讯（FlashItemDTO）与个股页资讯（StockNewsItemDTO）
public struct NewsBriefItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let tier: String?
    public let badgeTitle: String
    public let badgeKind: String
    public let source: String
    public let sourceCount: Int
    public let timeLabel: String
    public let isUpdated: Bool
    public let isEnglishSource: Bool
    public let headline: String
    public let headlineZh: String?
    public let summary: String
    public let summaryZh: String?
    public let keyPoints: [String]
    public let tickers: [String]
    public let segments: [String]
    public let tags: [String]
    public let sourceLinks: [FlashSourceLinkDTO]

    public init(flash: FlashItemDTO) {
        self.id = flash.id
        self.tier = flash.tier
        self.badgeTitle = flash.tier == "P0" ? "P0 · \(flash.sourceKindLabel)" : flash.sourceKindLabel
        self.badgeKind = flash.tier == "P0" ? "p0" : flash.sourceKind
        self.source = flash.source
        self.sourceCount = flash.resolvedSourceCount
        self.timeLabel = flash.timeLabel
        self.isUpdated = flash.isUpdatedEvent
        self.isEnglishSource = flash.isEnglishSource
        self.headline = flash.headline
        self.headlineZh = flash.headlineZh
        self.summary = flash.summary
        self.summaryZh = flash.summaryZh
        self.keyPoints = flash.resolvedKeyPoints
        self.tickers = flash.tickers
        self.segments = flash.resolvedSegments
        self.tags = flash.tags
        self.sourceLinks = flash.resolvedSourceLinks
    }

    public init(
        stockNews item: StockNewsItemDTO,
        translatedHeadline: String? = nil,
        translatedSummary: String? = nil
    ) {
        self.id = item.id
        self.tier = item.tier
        if item.tier == "P0" {
            self.badgeTitle = "P0 · \(item.tag)"
            self.badgeKind = "p0"
        } else {
            self.badgeTitle = item.tag
            switch item.tag {
            case "SEC 公告": self.badgeKind = "sec"
            case "宏观官方": self.badgeKind = "macro"
            case "期权催化": self.badgeKind = "pulse"
            case "BYOK 媒体", "主流财经": self.badgeKind = "media"
            default: self.badgeKind = "wire"
            }
        }
        self.source = item.source
        self.sourceCount = item.resolvedSourceCount
        self.timeLabel = item.timeLabel
        self.isUpdated = (item.updatedAt?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
        self.isEnglishSource = item.isEnglishSource
        self.headline = item.headline
        self.headlineZh = item.headlineZh ?? translatedHeadline
        self.summary = item.summary
        self.summaryZh = item.summaryZh ?? translatedSummary
        self.keyPoints = item.resolvedKeyPoints
        self.tickers = item.tickers ?? []
        self.segments = item.segments ?? []
        self.tags = item.tags ?? []
        self.sourceLinks = item.resolvedSourceLinks
    }

    public func displayHeadline(mode: NewsLanguageMode) -> String {
        if !isEnglishSource || mode == .original { return headline }
        return headlineZh ?? headline
    }

    public func originalHeadlineForReference(mode: NewsLanguageMode) -> String? {
        guard isEnglishSource, mode != .original,
              let zh = headlineZh, !zh.isEmpty, zh != headline else { return nil }
        return headline
    }

    public func displaySummary(mode: NewsLanguageMode) -> String? {
        let raw: String
        if !isEnglishSource || mode == .original {
            raw = summary.isEmpty ? (summaryZh ?? "") : summary
        } else {
            raw = summaryZh ?? summary
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 4 else { return nil }
        if trimmed.hasPrefix("Filed:") && trimmed.contains("AccNo:") { return nil }
        if trimmed.hasPrefix("无相关财经") || trimmed.hasPrefix("没有提供") || trimmed.hasPrefix("无法翻译") { return nil }
        let head = displayHeadline(mode: mode).trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.caseInsensitiveCompare(head) == .orderedSame { return nil }
        return trimmed
    }
}

/// 纯净白专业券商终端风格「事件速览 Sheet」：
/// 先看核心中文结论、增量事实摘要、2~3 条结构化要点与关联标的，再按需任选原站信源外链阅读原文。
struct FlashBriefSheet: View {
    let brief: NewsBriefItem
    @Binding var languageMode: NewsLanguageMode
    let quoteProvider: (String) -> (price: Double?, changePct: Double?, isLive: Bool)
    let onSelectTicker: (String) -> Void
    let onSelectSegment: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var activeURL: IdentifiableURL?

    private var badgeColor: Color {
        switch brief.badgeKind {
        case "p0": return IcePalette.coral
        case "sec": return IcePalette.indigo
        case "macro": return IcePalette.amber
        case "pulse": return IcePalette.wisteria
        case "media": return IcePalette.aqua
        default: return IcePalette.sky
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    headerAndHeadlineBlock

                    if let summary = brief.displaySummary(mode: languageMode) {
                        IceHairline(insetLeading: 16)
                        summaryBlock(summary)
                    }

                    if !brief.keyPoints.isEmpty {
                        IceHairline(insetLeading: 16)
                        keyPointsBlock
                    }

                    if !brief.tickers.isEmpty || !brief.segments.isEmpty {
                        IceSectionBand()
                        entitiesBlock
                    }

                    if !brief.sourceLinks.isEmpty {
                        IceSectionBand()
                        sourceLinksBlock
                    }

                    Text("仅基于公开披露与多源公开摘要提炼客观事实要点，点击原始信源可前往原站阅读全文；不构成任何个性化投资建议。")
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                        .lineSpacing(3)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 18)
                }
            }
            .background(Color.white.ignoresSafeArea())
            .scrollIndicators(.hidden)
            .navigationTitle("事件速览")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                if brief.isEnglishSource {
                    ToolbarItem(placement: .topBarLeading) {
                        Menu {
                            ForEach(NewsLanguageMode.allCases) { m in
                                Button {
                                    languageMode = m
                                } label: {
                                    if languageMode == m {
                                        Label(m.label, systemImage: "checkmark")
                                    } else {
                                        Text(m.label)
                                    }
                                }
                            }
                        } label: {
                            Label(languageMode.label, systemImage: "character.book.closed")
                                .font(.footnote.weight(.semibold))
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .sheet(item: $activeURL) { item in
                SafariSheetView(url: item.url)
                    .ignoresSafeArea()
            }
        }
        .accessibilityIdentifier("flash_brief_sheet")
    }

    // MARK: - Sections

    private var headerAndHeadlineBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                IcePillBadge(brief.badgeTitle, color: badgeColor)
                if brief.sourceCount >= 2 {
                    IcePillBadge("\(brief.sourceCount) 源共振", color: IcePalette.amber)
                }
                if brief.isUpdated {
                    IcePillBadge("持续更新", color: IcePalette.aqua)
                }
                Spacer(minLength: 4)
                if !brief.timeLabel.isEmpty {
                    Text(brief.timeLabel)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(IcePalette.inkTertiary)
                }
            }

            Text(brief.displayHeadline(mode: languageMode))
                .font(.title3.weight(.bold))
                .foregroundStyle(IcePalette.ink)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            if let orig = brief.originalHeadlineForReference(mode: languageMode) {
                Text(orig)
                    .font(.caption)
                    .foregroundStyle(IcePalette.inkTertiary)
                    .lineSpacing(2.5)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 6) {
                Text(brief.source)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(IcePalette.inkSecondary)
                ForEach(brief.tags.prefix(2), id: \.self) { tag in
                    Text("· \(tag)")
                        .font(.caption)
                        .foregroundStyle(IcePalette.inkTertiary)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
    }

    private func summaryBlock(_ summary: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("核心概述")
                .font(.caption.weight(.bold))
                .foregroundStyle(IcePalette.inkTertiary)
            Text(summary)
                .font(.subheadline)
                .foregroundStyle(IcePalette.ink)
                .lineSpacing(4.5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var keyPointsBlock: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 6) {
                Text("核心事实要点")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(IcePalette.sky)
                Spacer()
                Text("\(brief.keyPoints.count) 条")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.inkTertiary)
            }

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(brief.keyPoints.enumerated()), id: \.offset) { idx, point in
                    HStack(alignment: .top, spacing: 9) {
                        Text("\(idx + 1)")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .frame(width: 19, height: 19)
                            .background(IceHue.sky.iconGradient, in: Circle())
                            .padding(.top, 1.5)
                        Text(point)
                            .font(.subheadline)
                            .foregroundStyle(IcePalette.ink)
                            .lineSpacing(3.5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .iceMistCard(hue: .sky, cornerRadius: 16, padding: 14)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .accessibilityIdentifier("flash_brief_keypoints")
    }

    private var entitiesBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("关联标的与产业链")
                .font(.caption.weight(.bold))
                .foregroundStyle(IcePalette.inkTertiary)

            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(brief.tickers.prefix(5), id: \.self) { sym in
                        let q = quoteProvider(sym)
                        Button {
                            dismiss()
                            onSelectTicker(sym)
                        } label: {
                            HStack(spacing: 6) {
                                StockLogoView(symbol: sym, size: 20)
                                Text("$\(sym)")
                                    .font(.footnote.weight(.bold))
                                    .foregroundStyle(IcePalette.ink)
                                if let chg = q.changePct, chg.isFinite {
                                    Text(IceFormat.signedPercent(chg))
                                        .font(.caption.weight(.semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(IcePalette.changeColor(chg))
                                }
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(IcePalette.inkTertiary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(IcePalette.subSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("查看 \(sym) 详情")
                    }

                    ForEach(brief.segments.prefix(3), id: \.self) { seg in
                        Button {
                            dismiss()
                            onSelectSegment(seg)
                        } label: {
                            HStack(spacing: 4) {
                                Text("#\(seg)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(IcePalette.indigo)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(IcePalette.indigo.opacity(0.7))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(IcePalette.indigo.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("查看 \(seg) 环节")
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var sourceLinksBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("原始信源")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(IcePalette.inkTertiary)
                Spacer()
                Text("共 \(brief.sourceLinks.count) 家 · 点击跳原站")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(IcePalette.inkTertiary)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 8)

            ForEach(Array(brief.sourceLinks.enumerated()), id: \.element.id) { idx, link in
                Button {
                    if let url = URL(string: link.url) {
                        activeURL = IdentifiableURL(url)
                    }
                } label: {
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(link.source)
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(IcePalette.sky)
                            if let title = link.title, !title.isEmpty {
                                Text(title)
                                    .font(.caption)
                                    .foregroundStyle(IcePalette.inkSecondary)
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(2)
                            }
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(IcePalette.sky)
                            .padding(.top, 2)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("打开 \(link.source) 原文")

                if idx < brief.sourceLinks.count - 1 {
                    IceHairline(insetLeading: 16)
                }
            }
        }
        .padding(.bottom, 4)
        .accessibilityIdentifier("flash_brief_sources")
    }
}
