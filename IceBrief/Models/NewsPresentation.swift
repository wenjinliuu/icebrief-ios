import Foundation

/// 统一快讯和个股资讯的语言回退，避免空译文、拒译提示、重复标题挤占正文。
struct NewsPresentation {
    let headline: String
    let originalHeadline: String?
    let summary: String?
    let originalSummary: String?

    init(headline: String, headlineZh: String?, summary: String, summaryZh: String?,
         isEnglish: Bool, mode: NewsLanguageMode, locale: Locale = .current) {
        let title = headline.trimmingCharacters(in: .whitespacesAndNewlines)
        let showTranslation = isEnglish && mode != .original
        func translated(_ raw: String?) -> String? {
            guard showTranslation, let text = Self.clean(raw) else { return nil }
            if locale.language.script?.identifier == "Hant" {
                return text.applyingTransform(StringTransform(rawValue: "Hans-Hant"), reverse: false) ?? text
            }
            return text
        }
        let primary = translated(headlineZh) ?? title
        self.headline = primary
        originalHeadline = mode == .bilingual && primary != title ? title : nil

        guard let body = Self.clean(summary), body.count >= 4,
              body.caseInsensitiveCompare(title) != .orderedSame else {
            self.summary = nil
            originalSummary = nil
            return
        }
        let candidate = translated(summaryZh) ?? body
        let distinct = candidate.caseInsensitiveCompare(primary) != .orderedSame
        self.summary = distinct ? candidate : body
        originalSummary = mode == .bilingual && distinct && candidate != body ? body : nil
    }

    private static func clean(_ raw: String?) -> String? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty,
              !(text.hasPrefix("Filed:") && text.contains("AccNo:")),
              !["无相关财经", "没有提供", "无法翻译", "暂无相关", "输入文本不包含"].contains(where: { text.hasPrefix($0) })
        else { return nil }
        return text
    }

    /// 显示设备当地发布时间，离线缓存的“刚刚”不会随旧数据一直保留。
    static func time(_ timestamp: String, fallback: String) -> String {
        if fallback.count == 10, fallback == String(timestamp.prefix(10)) { return fallback }
        let style = Date.ISO8601FormatStyle(includingFractionalSeconds: timestamp.contains("."))
        guard let date = try? style.parse(timestamp) else { return fallback }
        return date.formatted(.dateTime.month(.twoDigits).day(.twoDigits).hour().minute())
    }
}

extension FlashItemDTO {
    func presentation(mode: NewsLanguageMode) -> NewsPresentation {
        NewsPresentation(headline: headline, headlineZh: headlineZh, summary: summary,
                         summaryZh: summaryZh, isEnglish: isEnglishSource, mode: mode)
    }

    var publicationTime: String { NewsPresentation.time(publishedAt, fallback: timeLabel) }
}

enum FlashFilter: String, CaseIterable, Identifiable, Hashable {
    case all, followed, p0, official, macro

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return String(localized: "All")
        case .followed: return String(localized: "Following")
        case .p0: return String(localized: "Priority P0")
        case .official: return String(localized: "Official")
        case .macro: return String(localized: "Economy & policy")
        }
    }

    func apply(to items: [FlashItemDTO], watch: [String], segments: [String]) -> [FlashItemDTO] {
        switch self {
        case .all: return items
        case .followed:
            let symbols = Set(watch.map { $0.uppercased() })
            let followed = Set(segments)
            return items.filter { item in
                item.inWatchlist || item.inFollowedSegment == true
                    || item.tickers.contains { symbols.contains($0.uppercased()) }
                    || !followed.isDisjoint(with: item.resolvedSegments)
            }
        case .p0: return items.filter { $0.tier == "P0" }
        case .official: return items.filter(\.isOfficialPrimary)
        case .macro: return items.filter { $0.sourceKind == "macro" }
        }
    }
}
