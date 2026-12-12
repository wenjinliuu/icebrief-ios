import XCTest
@testable import IceBrief

/// 常驻发布守卫（M3 扩充版）：
/// 1. 核对 Bundle / iCloud / Google OAuth / StoreKit 2 商品 ID 与外链白名单
/// 2. 扫描 Release Target（IceBrief/ 全部 Swift 源码）零 Mock/Demo 开关残留、零私有内链、零违规荐股措辞
final class ReleaseHygieneTests: XCTestCase {
    private var appSourceRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // IceBriefTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("IceBrief", isDirectory: true)
    }

    private func allAppSwiftFiles() throws -> [URL] {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: appSourceRoot,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            XCTFail("无法枚举 IceBrief 源码目录: \(appSourceRoot.path)")
            return []
        }
        var files: [URL] = []
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            files.append(url)
        }
        XCTAssertGreaterThan(files.count, 5, "IceBrief 源码文件数量异常偏少")
        return files
    }

    func testBundleAndGoogleOAuthConsistency() {
        XCTAssertEqual(AppConfig.bundleIdentifier, "com.wenjinliu.icebrief")
        XCTAssertEqual(AppConfig.iCloudContainerIdentifier, "iCloud.com.wenjinliu.icebrief")
        XCTAssertTrue(AppConfig.googleIOSClientID.hasSuffix(".apps.googleusercontent.com"))

        let clientPrefix = AppConfig.googleIOSClientID.replacingOccurrences(of: ".apps.googleusercontent.com", with: "")
        XCTAssertEqual(AppConfig.googleReversedURLScheme, "com.googleusercontent.apps.\(clientPrefix)")
        XCTAssertEqual(AppConfig.allSubscriptionProductIDs, [
            "com.wenjinliu.icebrief.pro.monthly",
            "com.wenjinliu.icebrief.pro.yearly",
        ])
    }

    func testAppleStocksDeepLinkSanitization() {
        let url = AppConfig.appleStocksURL(for: " nvda ")
        XCTAssertEqual(url?.absoluteString, "https://stocks.apple.com/symbol/NVDA")
        XCTAssertNil(AppConfig.appleStocksURL(for: "   "))
    }

    func testExternalURLWhitelistEnforcesHTTPSAndBlocksPrivateHosts() {
        let configuredURLs = [
            AppConfig.apiBaseURL,
            AppConfig.privacyPolicyURL,
            AppConfig.termsOfServiceURL,
            AppConfig.supportURL,
        ]
        for url in configuredURLs {
            XCTAssertEqual(url.scheme, "https", "外链必须使用 HTTPS: \(url.absoluteString)")
            XCTAssertFalse(url.absoluteString.contains("ima.qq.com"), "禁止包含私有 IMA 域名")
            XCTAssertFalse(url.absoluteString.contains("/research/original"), "禁止包含原件下载路径")
            XCTAssertFalse(url.absoluteString.contains("ticket="), "禁止包含临时票据参数")
        }
    }

    func testComplianceDisclaimerContainsRequiredBoundary() {
        XCTAssertTrue(AppConfig.complianceDisclaimer.contains("不构成"))
        XCTAssertFalse(AppConfig.complianceDisclaimer.contains("买入建议"))
        XCTAssertFalse(AppConfig.complianceDisclaimer.contains("稳赚"))
    }

    func testReleaseTargetHasZeroDemoMockPrivateLinkOrBannedAdviceLeakage() throws {
        let forbiddenTokens = [
            "DemoMode",
            "isDemoMode",
            "useMockData",
            "MockAPIClient",
            "StubURLProtocol",
            "ima.qq.com",
            "/research/original",
            "/download?ticket=",
            "knowledge_base_id=",
            "买入建议",
            "卖出建议",
            "强烈推荐买入",
            "稳赚",
            "必涨",
            "保证收益",
            "抄底必赚",
        ]

        for fileURL in try allAppSwiftFiles() {
            let content = try String(contentsOf: fileURL, encoding: .utf8)
            for token in forbiddenTokens {
                XCTAssertFalse(
                    content.contains(token),
                    "Release Target 源码 \(fileURL.lastPathComponent) 命中禁词/调试残留：\(token)"
                )
            }
        }
    }
}
