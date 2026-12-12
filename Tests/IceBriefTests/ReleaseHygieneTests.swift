import XCTest
@testable import IceBrief

/// 首版常驻守卫：确保配置一致性与合规边界，杜绝违规推荐措辞或错误 Bundle 配置
final class ReleaseHygieneTests: XCTestCase {
    func testBundleAndGoogleOAuthConsistency() {
        XCTAssertEqual(AppConfig.bundleIdentifier, "com.wenjinliu.icebrief")
        XCTAssertEqual(AppConfig.iCloudContainerIdentifier, "iCloud.com.wenjinliu.icebrief")
        XCTAssertTrue(AppConfig.googleIOSClientID.hasSuffix(".apps.googleusercontent.com"))

        let clientPrefix = AppConfig.googleIOSClientID.replacingOccurrences(of: ".apps.googleusercontent.com", with: "")
        XCTAssertEqual(AppConfig.googleReversedURLScheme, "com.googleusercontent.apps.\(clientPrefix)")
    }

    func testAppleStocksDeepLinkSanitization() {
        let url = AppConfig.appleStocksURL(for: " nvda ")
        XCTAssertEqual(url?.absoluteString, "https://stocks.apple.com/symbol/NVDA")
        XCTAssertNil(AppConfig.appleStocksURL(for: "   "))
    }

    func testComplianceDisclaimerContainsRequiredBoundary() {
        XCTAssertTrue(AppConfig.complianceDisclaimer.contains("不构成"))
        XCTAssertFalse(AppConfig.complianceDisclaimer.contains("买入建议"))
        XCTAssertFalse(AppConfig.complianceDisclaimer.contains("稳赚"))
    }
}
