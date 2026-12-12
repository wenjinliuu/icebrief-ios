import Foundation

public enum AppConfig {
    public static let bundleIdentifier = "com.wenjinliu.icebrief"
    public static let iCloudContainerIdentifier = "iCloud.com.wenjinliu.icebrief"
    public static let googleIOSClientID = "867663914232-h6alv12e14tj1uvo23q83g6d7u3h3kq8.apps.googleusercontent.com"
    public static let googleReversedURLScheme = "com.googleusercontent.apps.867663914232-h6alv12e14tj1uvo23q83g6d7u3h3kq8"
    public static let apiBaseURL = URL(string: "https://ima-research-options.wenjinuu.workers.dev/app/v1")!

    public static let proMonthlyProductID = "com.wenjinliu.icebrief.pro.monthly"
    public static let proYearlyProductID = "com.wenjinliu.icebrief.pro.yearly"
    public static let allSubscriptionProductIDs = [proMonthlyProductID, proYearlyProductID]

    public static let privacyPolicyURL = URL(string: "https://wenjinliuu.github.io/icebrief-ios/privacy.html")!
    public static let termsOfServiceURL = URL(string: "https://wenjinliuu.github.io/icebrief-ios/terms.html")!
    public static let supportURL = URL(string: "https://wenjinliuu.github.io/icebrief-ios/support.html")!

    public static let complianceDisclaimer = "仅提供公开市场统计、产业链结构与研报公开摘要，不构成任何个性化投资建议。"

    public static func appleStocksURL(for symbol: String) -> URL? {
        let cleaned = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !cleaned.isEmpty else { return nil }
        return URL(string: "https://stocks.apple.com/symbol/\(cleaned)")
    }

    public static func stockLogoURL(for symbol: String) -> URL? {
        let cleaned = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !cleaned.isEmpty,
              let encoded = cleaned.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            return nil
        }
        return apiBaseURL.appendingPathComponent("logo").appendingPathComponent(encoded)
    }

    public static func dailyReportHTMLURL(kind: String, date: String? = nil) -> URL? {
        let cleanKind = kind.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard ["premarket", "option", "research"].contains(cleanKind) else { return nil }
        let targetDate = (date ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let segment = targetDate.isEmpty ? "latest" : targetDate
        return apiBaseURL
            .appendingPathComponent("reports")
            .appendingPathComponent(cleanKind)
            .appendingPathComponent(segment)
    }
}
