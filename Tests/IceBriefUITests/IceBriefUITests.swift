import XCTest

final class IceBriefUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testLaunchTabsAndIceLabFlow() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-icebrief-static-motion"]
        app.launch()

        // 1. 验证首页纯白聚合雷达（活体冰核 + 跨资产条 + 右上角浮动搜索钮）
        let iceCard = app.buttons["ice_index_card"]
        XCTAssertTrue(iceCard.waitForExistence(timeout: 10), "首页今日冰度主舞台未出现")

        let crossStrip = app.descendants(matching: .any)["cross_asset_strip"]
        XCTAssertTrue(crossStrip.waitForExistence(timeout: 5), "跨资产参考条未出现")

        let floatingSearch = app.buttons["global_floating_search_button"]
        XCTAssertTrue(floatingSearch.waitForExistence(timeout: 5), "右上角浮动搜索按钮未出现")

        // 2. 打开冰度全景页（Ice Lab）并验证六面雷达与完成按钮
        iceCard.tap()
        let doneButton = app.buttons["ice_lab_done_button"]
        XCTAssertTrue(doneButton.waitForExistence(timeout: 6), "冰度全景页未弹出")
        let radarCanvas = app.descendants(matching: .any)["ice_radar_canvas"]
        // The V3 macro and AI sections may put the lazy radar below the initial viewport.
        for _ in 0..<3 {
            if radarCanvas.waitForExistence(timeout: 1) { break }
            app.swipeUp()
        }
        XCTAssertTrue(radarCanvas.waitForExistence(timeout: 5), "六面冰块雷达图未出现")
        doneButton.tap()

        // 3. 切换「探索」Tab 并验证三段视角切换器
        let exploreTab = tabButton(named: "探索", in: app)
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
        let digestTab = tabButton(named: "冰析", in: app)
        if digestTab.waitForExistence(timeout: 4) {
            digestTab.tap()
            XCTAssertTrue(app.navigationBars["冰析"].waitForExistence(timeout: 5))
        }

        // 5. 切换「自选」Tab（纯粹自选列表）
        let watchlistTab = tabButton(named: "自选", in: app)
        if watchlistTab.waitForExistence(timeout: 4) {
            watchlistTab.tap()
            XCTAssertTrue(app.navigationBars["自选"].waitForExistence(timeout: 5))
        }

        // 6. 切换独立「设置」Tab（验证游客免登即可进入完整设置页）
        let settingsTab = tabButton(named: "设置", in: app)
        if settingsTab.waitForExistence(timeout: 4) {
            settingsTab.tap()
            XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5))
        }
    }

    private func tabButton(named title: String, in app: XCUIApplication) -> XCUIElement {
        let barButton = app.tabBars.buttons[title]
        if barButton.exists {
            return barButton
        }
        return app.buttons[title]
    }
}
