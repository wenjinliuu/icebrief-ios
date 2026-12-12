import XCTest

final class IceBriefUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testLaunchTabsAndIceLabFlow() throws {
        let app = XCUIApplication()
        app.launch()

        // 验证跨资产条、6 维冰度卡与我的自选雷达存在
        let iceCard = app.buttons["ice_index_card"]
        XCTAssertTrue(iceCard.waitForExistence(timeout: 8), "首页今日冰度卡片未出现")

        let crossStrip = app.otherElements["cross_asset_strip"]
        XCTAssertTrue(crossStrip.waitForExistence(timeout: 5), "跨资产参考条未出现")

        // 打开冰度全景页并验证六面雷达画布与完成按钮
        iceCard.tap()
        let doneButton = app.buttons["完成"]
        XCTAssertTrue(doneButton.waitForExistence(timeout: 5), "冰度全景页未弹出")
        let radarCanvas = app.otherElements["ice_radar_canvas"]
        XCTAssertTrue(radarCanvas.waitForExistence(timeout: 5), "六面冰块雷达图未出现")
        doneButton.tap()

        // 依次切换底部 Tab
        let exploreTab = app.tabBars.buttons["探索"]
        if exploreTab.waitForExistence(timeout: 3) {
            exploreTab.tap()
            XCTAssertTrue(app.navigationBars["探索"].waitForExistence(timeout: 5))
        }

        let digestTab = app.tabBars.buttons["冰析"]
        if digestTab.waitForExistence(timeout: 3) {
            digestTab.tap()
            XCTAssertTrue(app.navigationBars["冰析"].waitForExistence(timeout: 5))
        }

        let watchlistTab = app.tabBars.buttons["自选"]
        if watchlistTab.waitForExistence(timeout: 3) {
            watchlistTab.tap()
            XCTAssertTrue(app.navigationBars["自选"].waitForExistence(timeout: 5))
        }
    }
}
