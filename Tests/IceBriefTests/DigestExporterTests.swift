import XCTest
@testable import IceBrief

final class DigestExporterTests: XCTestCase {
    @MainActor
    func testPosterRendererProducesValid2xHighResPNG() throws {
        let detail = DigestDetailResponseDTO(
            slug: "nvidia-rack-leasing-public",
            title: "英伟达以租代售：危机，还是解药？",
            subtitle: "从卖断芯片到持权租机柜的结构变化",
            date: "2026-12-12",
            time: "16:21",
            contentKind: "original",
            categoryLabel: "原创观点",
            tags: ["AI", "算力"],
            hero: "−15.0%",
            heroLabel: "OEM 两日参考回撤",
            heroTone: "down",
            market: "us",
            author: "IceBrief",
            tickers: ["NVDA", "DELL", "CRWV", "TSM"],
            sources: [
                DigestSourceDTO(label: "SEC 10-K 公开财报", url: "https://www.sec.gov/edgar")
            ],
            thumbUrl: nil,
            posterUrl: "https://ima-research-options.wenjinuu.workers.dev/posters/nvidia-rack-leasing-public/",
            posterDownloadUrl: "https://ima-research-options.wenjinuu.workers.dev/posters/nvidia-rack-leasing-public/?download=1",
            summary: "NVDA 以长期承诺托底新云过桥，核心在于重构 ODM 直采与 OEM 渠道的利润分配。",
            points: [
                "并非卖不动，而是以融资托底换取软件生态与机柜标准统一。",
                "对核心芯片年度营收影响有限，但传统服务器渠道毛利面临重估。"
            ],
            sections: [
                DigestSectionDTO(title: "供应链角色重排", body: "ODM 直采比重抬升，新云租约拉长资本回收周期。")
            ],
            diagram: DigestDiagramDTO(
                title: "算力机柜资金与交付重构示意图",
                subtitle: "冰块原创重绘",
                nodes: [
                    DigestDiagramNodeDTO(id: "nvda", title: "芯片 + 自持机柜", subtitle: "标准主导", ticker: "NVDA", tone: "sky", role: "core"),
                    DigestDiagramNodeDTO(id: "odm", title: "ODM 直采", subtitle: "代工交付", ticker: nil, tone: "aqua", role: "core"),
                    DigestDiagramNodeDTO(id: "crwv", title: "新云租赁", subtitle: "长约锁定", ticker: "CRWV", tone: "indigo", role: "core"),
                    DigestDiagramNodeDTO(id: "dell", title: "传统 OEM 渠道承压", subtitle: "转向企业级交付", ticker: "DELL", tone: "down", role: "peripheral"),
                ],
                edges: [
                    DigestDiagramEdgeDTO(from: "nvda", to: "odm", label: "参考设计直发", tone: "sky"),
                    DigestDiagramEdgeDTO(from: "odm", to: "crwv", label: "整机柜交付", tone: "aqua"),
                ],
                footnote: "基于公开供应链口径整理，不构成投资建议。"
            ),
            disclaimer: AppConfig.complianceDisclaimer
        )

        let image = try XCTUnwrap(DigestPosterRenderer.renderImage(for: detail, scale: 2.0))
        let pixelWidth = image.size.width * image.scale
        let pixelHeight = image.size.height * image.scale
        XCTAssertEqual(pixelWidth, 2160, accuracy: 2.0)
        XCTAssertGreaterThan(pixelHeight, 800)

        let png = try XCTUnwrap(image.pngData())
        // PNG 魔数 89 50 4E 47
        XCTAssertGreaterThan(png.count, 10_000)
        XCTAssertEqual([UInt8](png.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
    }
}
