import XCTest

final class IceBriefUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testLaunchTabsAndIceLabFlow() throws {
        let app = XCUIApplication()
        app.launch()

        // 1. 验证首页聚合雷达（跨资产条 + 今日冰度卡）
        let iceCard = app.buttons["ice_index_card"]
        XCTAssertTrue(iceCard.waitForExistence(timeout: 8), "首页今日冰度卡片未出现")

        let crossStrip = app.otherElements["cross_asset_strip"]
        XCTAssertTrue(crossStrip.waitForExistence(timeout: 5), "跨资产参考条未出现")

        // 2. 打开冰度全景页（Ice Lab）并验证六面雷达与完成按钮
        iceCard.tap()
        let doneButton = app.buttons["完成"]
        XCTAssertTrue(doneButton.waitForExistence(timeout: 5), "冰度全景页未弹出")
        let radarCanvas = app.otherElements["ice_radar_canvas"]
        XCTAssertTrue(radarCanvas.waitForExistence(timeout: 5), "六面冰块雷达图未出现")
        doneButton.tap()

        // 3. 切换「探索」Tab 并验证三段视角切换器
        let exploreTab = app.tabBars.buttons["探索"]
        if exploreTab.waitForExistence(timeout: 4) {
            exploreTab.tap()
            XCTAssertTrue(app.navigationBars["探索"].waitForExistence(timeout: 5))
            let macroButton = app.buttons["宏观脉冲"]
            if macroButton.waitForExistence(timeout: 3) {
                macroButton.tap()
            }
            let sectorsButton = app.buttons["行业板块"]
            if sectorsButton.waitForExistence(timeout: 3) {
                sectorsButton.tap()
            }
        }

        // 4. 切换「冰析」Tab
        let digestTab = app.tabBars.buttons["冰析"]
        if digestTab.waitForExistence(timeout: 4) {
            digestTab.tap()
            XCTAssertTrue(app.navigationBars["冰析"].waitForExistence(timeout: 5))
        }

        // 5. 切换「自选」Tab（验证游客免登直接可见自选与设置）
        let watchlistTab = app.tabBars.buttons["自选"]
        if watchlistTab.waitForExistence(timeout: 4) {
            watchlistTab.tap()
            XCTAssertTrue(app.navigationBars["自选"].waitForExistence(timeout: 5))
        }
    }
}
