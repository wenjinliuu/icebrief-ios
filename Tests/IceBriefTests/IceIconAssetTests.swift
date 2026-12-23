import UIKit
import XCTest
@testable import IceBrief

/// Verifies every curated Keyline Icons two-tone asset exists in both the source Asset Catalog
/// (CoreSVG-safe with zero `currentColor` leaks) and the compiled app bundle at runtime.
final class IceIconAssetTests: XCTestCase {
    private var keylineCatalogURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // IceBriefTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("IceBrief/Resources/Assets.xcassets/KeylineIcons", isDirectory: true)
    }

    func testAllIceIconsLoadFromCompiledAssetCatalogAsTemplates() {
        XCTAssertGreaterThanOrEqual(IceIcon.allCases.count, 20)
        for icon in IceIcon.allCases {
            let image = UIImage(named: icon.assetName)
            XCTAssertNotNil(image, "缺失图标资产: \(icon.assetName)")
            if let image {
                XCTAssertGreaterThan(image.size.width, 0, "\(icon.assetName) 宽度应 > 0")
                XCTAssertGreaterThan(image.size.height, 0, "\(icon.assetName) 高度应 > 0")
                XCTAssertEqual(
                    image.renderingMode,
                    .alwaysTemplate,
                    "\(icon.assetName) 必须启用 template 渲染以动态继承 IceHue 配色"
                )
            }
        }
    }

    func testAllKeylineSourceSVGsAreNormalizedForCoreSVG() throws {
        let fm = FileManager.default
        for icon in IceIcon.allCases {
            let imageset = keylineCatalogURL.appendingPathComponent("\(icon.assetName).imageset", isDirectory: true)
            let svgURL = imageset.appendingPathComponent("\(icon.assetName).svg")
            let contentsURL = imageset.appendingPathComponent("Contents.json")

            XCTAssertTrue(fm.fileExists(atPath: svgURL.path), "缺少 SVG 文件: \(svgURL.path)")
            XCTAssertTrue(fm.fileExists(atPath: contentsURL.path), "缺少 Contents.json: \(contentsURL.path)")

            let svg = try String(contentsOf: svgURL, encoding: .utf8)
            XCTAssertFalse(svg.contains("currentColor"), "\(icon.assetName).svg 不得包含 currentColor（CoreSVG 兼容守卫）")
            XCTAssertTrue(
                svg.contains("fill-opacity") || svg.contains("stroke-opacity"),
                "\(icon.assetName).svg 应包含双色半透明层次"
            )

            let contents = try String(contentsOf: contentsURL, encoding: .utf8)
            XCTAssertTrue(contents.contains("preserves-vector-representation"), "\(icon.assetName) 需开启矢量保真")
            XCTAssertTrue(contents.contains("\"template\""), "\(icon.assetName) 需开启 template 渲染意图")
        }
    }

    func testDailyReportKindsMapToDistinctIceIcons() {
        let icons = DailyReportKind.allCases.map(\.iceIcon)
        XCTAssertEqual(Set(icons).count, DailyReportKind.allCases.count, "三大日报应各自映射独立的 Keyline 双色图标")
    }
}
