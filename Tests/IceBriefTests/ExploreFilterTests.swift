import XCTest
@testable import IceBrief

final class ExploreFilterTests: XCTestCase {
    private var sampleLayers: [ExploreLayerDTO] {
        [
            ExploreLayerDTO(
                layer: "芯片",
                temperature: 19.0,
                band: "升温",
                segmentCount: 1,
                tickerCount: 3,
                segments: [
                    ExploreSegmentDTO(
                        id: "芯片::定制ASIC",
                        layer: "芯片",
                        segment: "定制ASIC",
                        temperature: 19.0,
                        band: "升温",
                        optionHeatX: 1.4,
                        optionCp: 1.35,
                        optionCpDev: 0.12,
                        optionLeanLabel: "Call 偏向",
                        premarketMedPct: 1.1,
                        researchStance: "偏多",
                        researchView: "ASIC 订单强劲",
                        coreCount: 1,
                        edgeCount: 1,
                        crossCount: 1,
                        members: [
                            SegmentTickerDTO(symbol: "AVGO", globalCode: nil, name: "博通", tier: "core", price: 325.0, changePct: 1.2, optionVolX: 2.1, optionLeanLabel: "Call 偏向", optionActivity: "强异动"),
                            SegmentTickerDTO(symbol: "MRVL", globalCode: nil, name: "迈威尔", tier: "edge", price: 145.0, changePct: 0.5, optionVolX: 1.1, optionLeanLabel: "中性均衡", optionActivity: "常态"),
                            SegmentTickerDTO(symbol: "GOOGL", globalCode: nil, name: "谷歌", tier: "cross", price: 266.0, changePct: -0.4, optionVolX: 0.9, optionLeanLabel: "中性均衡", optionActivity: "常态"),
                        ]
                    )
                ]
            ),
            ExploreLayerDTO(
                layer: "能源",
                temperature: 15.0,
                band: "微融",
                segmentCount: 1,
                tickerCount: 1,
                segments: [
                    ExploreSegmentDTO(
                        id: "能源::发电",
                        layer: "能源",
                        segment: "发电",
                        temperature: 15.0,
                        band: "微融",
                        optionHeatX: nil,
                        optionCp: nil,
                        optionCpDev: nil,
                        optionLeanLabel: nil,
                        premarketMedPct: 2.4,
                        researchStance: nil,
                        researchView: nil,
                        coreCount: 1,
                        edgeCount: 0,
                        crossCount: 0,
                        members: [
                            SegmentTickerDTO(symbol: "VST", globalCode: nil, name: "Vistra", tier: "core", price: 134.9, changePct: 2.5, optionVolX: nil, optionLeanLabel: nil, optionActivity: nil)
                        ]
                    )
                ]
            ),
        ]
    }

    func testTierFilteringIsolatesCoreEdgeAndCross() {
        let members = sampleLayers[0].segments[0].members
        XCTAssertEqual(ExploreFilterEngine.filterMembers(members, tier: .all).count, 3)
        XCTAssertEqual(ExploreFilterEngine.filterMembers(members, tier: .core).map(\.symbol), ["AVGO"])
        XCTAssertEqual(ExploreFilterEngine.filterMembers(members, tier: .edge).map(\.symbol), ["MRVL"])
        XCTAssertEqual(ExploreFilterEngine.filterMembers(members, tier: .cross).map(\.symbol), ["GOOGL"])
    }

    func testVisibleSegmentsAndSegmentLookup() {
        let all = ExploreFilterEngine.visibleSegments(in: sampleLayers, selectedLayer: nil)
        XCTAssertEqual(all.count, 2)
        let chipOnly = ExploreFilterEngine.visibleSegments(in: sampleLayers, selectedLayer: "芯片")
        XCTAssertEqual(chipOnly.map(\.segment), ["定制ASIC"])

        let found = ExploreFilterEngine.findSegment(named: "发电", in: sampleLayers)
        XCTAssertEqual(found?.layer, "能源")
        XCTAssertNil(ExploreFilterEngine.findSegment(named: "不存在", in: sampleLayers))
    }
}
