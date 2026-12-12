import XCTest

final class IceBriefUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testLaunchTabsAndIceLabFlow() throws {
        let app = XCUIApplication()
        app.launch()

        let iceCard = app.buttons["ice_index_card"]
        XCTAssertTrue(iceCard.waitForExistence(timeout: 8), "首页今日冰度卡片未出现")

        iceCard.tap()
        let doneButton = app.buttons["完成"]
        XCTAssertTrue(doneButton.waitForExistence(timeout: 5), "冰度全景页未弹出")
        doneButton.tap()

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
