import XCTest

final class IceBriefUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testLaunchTabsAndIceLabFlow() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-icebrief-static-motion", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()

        // 1. 验证首页纯白聚合雷达（活体冰核 + 指标说明入口 + 跨资产条 + 右上角设置与底部搜索）
        let iceCard = app.buttons["ice_index_card"]
        XCTAssertTrue(iceCard.waitForExistence(timeout: 10), "首页今日冰度主舞台未出现")

        let glossaryBtn = app.buttons["home_glossary_button"]
        XCTAssertTrue(glossaryBtn.waitForExistence(timeout: 5), "首页冰度指标说明入口未出现")

        let crossStrip = app.descendants(matching: .any)["cross_asset_strip"]
        XCTAssertTrue(crossStrip.waitForExistence(timeout: 5), "跨资产参考条未出现")

        let settings = app.buttons["home_settings_button"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        XCTAssertFalse(app.tabBars.buttons["设置"].exists)
        let search = searchButton(in: app)
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(search.frame.midX, tabButton(named: "自选", in: app).frame.midX)

        // 2. 打开冰度全景页（Ice Lab）并验证六面雷达与完成按钮
        iceCard.tap()
        let doneButton = app.buttons["ice_lab_done_button"]
        XCTAssertTrue(doneButton.waitForExistence(timeout: 6), "冰度全景页未弹出")
        let radarCanvas = app.descendants(matching: .any)["ice_radar_canvas"]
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

        // Search is an action. Cancel should keep the selected tab and its state.
        XCTAssertTrue(app.navigationBars["自选"].waitForExistence(timeout: 5))
        searchButton(in: app).tap()
        let cancel = app.buttons["search_cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        cancel.tap()
        XCTAssertTrue(app.navigationBars["自选"].waitForExistence(timeout: 5))
        tabButton(named: "今日", in: app).tap()
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        let done = app.buttons["settings_done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        XCTAssertTrue(iceCard.waitForExistence(timeout: 5))
    }

    /// 全应用 6.9 英寸全屏视觉审计与关键交互回归测试：
    /// 逐屏覆盖首页冰度（多周期/0° 轴/四维展开）、跨资产详情 K 线与副图指标、
    /// 冰度指标说明（7 档直出 + 3D 厚薄/冰裂图）、冰度全景、个股详情（展开估值/热讯轮播/目标价）、
    /// 探索、冰析、自选报价与 BYOK 申请引导页，并保留所有截图附件供 CI 逐屏复查。
    func testFullAppVisualAuditScreenshots() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-icebrief-static-motion", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()

        let iceCard = app.buttons["ice_index_card"]
        XCTAssertTrue(iceCard.waitForExistence(timeout: 12), "首页冰度主舞台加载超时")

        // 等首页跨资产与冰度历史加载稳定
        let statCracks = app.buttons["ice_stat_cracks"]
        _ = statCracks.waitForExistence(timeout: 8)
        capture("01_today_top")

        // 0.5 验证「今日冰签」光学分享卡弹窗
        let shareCardBtn = app.buttons["home_ice_card_share_button"]
        if shareCardBtn.waitForExistence(timeout: 4) {
            shareCardBtn.tap()
            let shareDone = app.buttons["ice_card_share_done"]
            XCTAssertTrue(shareDone.waitForExistence(timeout: 5), "今日冰签分享卡未弹出")
            capture("01b_today_ice_card_share")
            shareDone.tap()
            _ = iceCard.waitForExistence(timeout: 5)
        }

        // 1. 首页展开紧凑冰度走势条 -> 切换 90日 + 展开「大盘冰裂」四维抽屉
        let expandTrendBtn = app.buttons["ice_trend_expand_toggle"]
        if expandTrendBtn.waitForExistence(timeout: 4) {
            expandTrendBtn.tap()
        }
        let range90 = app.buttons["ice_trend_range_90日"]
        if range90.waitForExistence(timeout: 4) {
            range90.tap()
        }
        if statCracks.exists && statCracks.isEnabled {
            statCracks.tap()
            let cracksDrawer = app.descendants(matching: .any)["ice_metric_drawer_2"]
            XCTAssertTrue(cracksDrawer.waitForExistence(timeout: 4), "点击大盘冰裂应展开详情抽屉")
            capture("02_today_90d_cracks_drawer")
        }

        // 2. 切换展开「冰层厚度」抽屉（验证 3D 冰层厚度图与曲线）
        let statDepth = app.buttons["ice_stat_depth"]
        if statDepth.waitForExistence(timeout: 3) && statDepth.isEnabled {
            statDepth.tap()
            let depthDrawer = app.descendants(matching: .any)["ice_metric_drawer_1"]
            XCTAssertTrue(depthDrawer.waitForExistence(timeout: 4), "点击冰层厚度应展开详情抽屉")
            capture("03_today_depth_drawer")
            // 收起抽屉与走势还原紧凑空间
            statDepth.tap()
        }
        if expandTrendBtn.exists {
            expandTrendBtn.tap()
        }

        // 3. 点击黄金跨资产进入全屏 K 线详情页，校验 日K/周K/月K/年K 顶部直选 + 多副图自由叠加（选2展2）
        let goldTile = app.buttons["cross_asset_GOLD"]
        if goldTile.waitForExistence(timeout: 5) {
            goldTile.tap()
            let detailView = app.descendants(matching: .any)["cross_asset_detail_view"]
            XCTAssertTrue(detailView.waitForExistence(timeout: 8), "跨资产详情页未推入")

            let macdBtn = app.buttons["sub_indicator_MACD"]
            if macdBtn.waitForExistence(timeout: 10) {
                XCTAssertTrue(app.buttons["kline_interval_daily"].exists, "顶部应展示日K选择器")
                XCTAssertTrue(app.buttons["kline_interval_weekly"].exists, "顶部应展示周K选择器")
                XCTAssertTrue(app.buttons["kline_interval_monthly"].exists, "顶部应展示月K选择器")
                XCTAssertTrue(app.buttons["kline_interval_yearly"].exists, "顶部应展示年K选择器")
                capture("04_cross_asset_gold_daily")

                // 叠加 BOLL + 同时选中第二个副图 MACD（验证选两个副图即同时叠展两个）
                let bollBtn = app.buttons["chart_overlay_BOLL"]
                if bollBtn.waitForExistence(timeout: 3) {
                    bollBtn.tap()
                }
                macdBtn.tap()
                XCTAssertTrue(app.descendants(matching: .any)["sub_chart_pane_MACD"].waitForExistence(timeout: 4), "选中 MACD 应展示副图")
                let volBtn = app.buttons["sub_indicator_VOL"]
                if volBtn.exists && volBtn.isSelected {
                    XCTAssertTrue(app.descendants(matching: .any)["sub_chart_pane_VOL"].exists, "同时选中 VOL 与 MACD 应双副图叠展")
                }
                capture("05_cross_asset_gold_boll_vol_macd")

                // 切换周K + 切换副图为 MACD + RSI 双叠展
                let weeklyBtn = app.buttons["kline_interval_weekly"]
                weeklyBtn.tap()
                if volBtn.exists && volBtn.isSelected {
                    volBtn.tap()
                }
                let rsiBtn = app.buttons["sub_indicator_RSI"]
                if rsiBtn.waitForExistence(timeout: 3) {
                    rsiBtn.tap()
                    XCTAssertTrue(app.descendants(matching: .any)["sub_chart_pane_RSI"].waitForExistence(timeout: 3))
                    capture("06_cross_asset_gold_weekly_macd_rsi")
                }

                // 切换月K + KDJ，再切换年K
                let monthlyBtn = app.buttons["kline_interval_monthly"]
                monthlyBtn.tap()
                if macdBtn.isSelected { macdBtn.tap() }
                let kdjBtn = app.buttons["sub_indicator_KDJ"]
                if kdjBtn.waitForExistence(timeout: 3) {
                    kdjBtn.tap()
                    capture("07_cross_asset_gold_monthly_rsi_kdj")
                }

                let yearlyBtn = app.buttons["kline_interval_yearly"]
                yearlyBtn.tap()
                capture("07b_cross_asset_gold_yearly")
            } else {
                capture("04_cross_asset_gold_fallback")
            }

            let backBtn = app.navigationBars.buttons.element(boundBy: 0)
            if backBtn.waitForExistence(timeout: 4) {
                backBtn.tap()
            }
            _ = iceCard.waitForExistence(timeout: 6)
        }

        // 4. 首页分段下滚截「重点催化叠卡 + 结构速览 + 日报封面」、「海报级期权雷达」以及「期权完整日报阅读页」
        app.swipeUp()
        capture("08_today_catalysts_reports")
        let optionReportCard = app.buttons["daily_report_card_option"]
        if optionReportCard.waitForExistence(timeout: 3) {
            optionReportCard.tap()
            let reportDone = app.buttons["daily_report_done_button"]
            if reportDone.waitForExistence(timeout: 6) {
                // Verify real WKWebView poster content rendered (never blank white)
                let webText = app.webViews.staticTexts.firstMatch
                XCTAssertTrue(webText.waitForExistence(timeout: 12), "期权日报 WebView 正文未渲染")
                capture("08c_daily_report_option")
                let premarketTab = app.buttons["盘前"]
                if premarketTab.waitForExistence(timeout: 3) {
                    premarketTab.tap()
                    _ = app.webViews.staticTexts.firstMatch.waitForExistence(timeout: 10)
                    capture("08e_daily_report_premarket")
                }
                reportDone.tap()
            }
        }
        app.swipeUp()
        capture("08b_today_watchlist_radar")
        app.swipeUp()
        capture("08d_today_option_radar")
        for _ in 0..<4 {
            app.swipeDown()
        }
        _ = iceCard.waitForExistence(timeout: 5)

        // 5. 首页直接进入「冰度指标说明」：核对 7 档冰块直接渲染 + 3D 冰层厚度/冰裂图
        let glossaryBtn = app.buttons["home_glossary_button"]
        if glossaryBtn.waitForExistence(timeout: 4) {
            glossaryBtn.tap()
            let firstBand = app.buttons["preview-ice-deep-freeze"]
            XCTAssertTrue(firstBand.waitForExistence(timeout: 5), "指标说明页 7 档冰度表未直接呈现")
            capture("09_glossary_7bands_top")
            app.swipeUp()
            app.swipeUp()
            capture("10_glossary_3d_indicators")
            let closeGlossary = app.buttons["知道了"]
            if closeGlossary.waitForExistence(timeout: 4) {
                closeGlossary.tap()
            }
            _ = iceCard.waitForExistence(timeout: 5)
        }

        // 6. 冰度全景页（Ice Lab：含六维雷达 + 对照 + AI 链 + 矩阵）
        iceCard.tap()
        let labDone = app.buttons["ice_lab_done_button"]
        if labDone.waitForExistence(timeout: 6) {
            capture("11_ice_lab_top")
            app.swipeUp()
            capture("12_ice_lab_radar")
            let compareBtn = app.buttons["对照"]
            if compareBtn.waitForExistence(timeout: 3) {
                compareBtn.tap()
                capture("12a_ice_lab_compare")
                let radarBtn = app.buttons["雷达"]
                if radarBtn.exists { radarBtn.tap() }
            }
            app.swipeUp()
            capture("12b_lab_chain")
            checkGutters("lab_chain_content", in: app)
            app.swipeUp()
            capture("12c_lab_matrix")
            checkGutters("ice_matrix_grid", in: app)
            labDone.tap()
            _ = iceCard.waitForExistence(timeout: 5)
        }

        // 7. 全局搜索进入 NVDA 个股终端（核对折叠估值 + 热点资讯轮播 + K 线槽 + 概览目标价）
        let searchBtn = searchButton(in: app)
        XCTAssertTrue(searchBtn.waitForExistence(timeout: 5))
        if searchBtn.waitForExistence(timeout: 4) {
            searchBtn.tap()
            let nvdaQuick = app.buttons["quick_ticker_NVDA"]
            XCTAssertTrue(nvdaQuick.waitForExistence(timeout: 5))
            capture("12d_search")
            if nvdaQuick.exists {
                nvdaQuick.tap()
                let stockHub = app.descendants(matching: .any)["stock_hub_view"]
                XCTAssertTrue(stockHub.waitForExistence(timeout: 8), "NVDA 个股详情页未打开")

                let toggle = app.buttons["stock_metrics_toggle"]
                XCTAssertTrue(toggle.waitForExistence(timeout: 12))
                XCTAssertFalse(app.buttons["stock_collapsible_intro"].exists)
                capture("13_stock_nvda_top")
                toggle.tap()
                let details = app.descendants(matching: .any)["stock_metrics_details"]
                XCTAssertTrue(details.waitForExistence(timeout: 5))
                capture("14_stock_nvda_valuation")
                toggle.tap()
                XCTAssertTrue(details.waitForNonExistence(timeout: 5))
                let firstTarget = app.buttons["overview_target_card_0"]
                if firstTarget.waitForExistence(timeout: 3) {
                    firstTarget.tap()
                    let closeTarget = app.buttons["analyst_target_close_button"]
                    _ = closeTarget.waitForExistence(timeout: 4)
                    capture("15a_stock_nvda_target_thesis")
                    if closeTarget.exists {
                        closeTarget.tap()
                    } else {
                        app.swipeDown()
                    }
                }
                app.swipeUp()
                capture("15b_stock_nvda_overview")

                let finTab = app.buttons["财报"]
                if finTab.waitForExistence(timeout: 3) {
                    finTab.tap()
                    capture("15c_stock_nvda_financials")
                }
                let newsTab = app.buttons["资讯"]
                if newsTab.waitForExistence(timeout: 3) {
                    newsTab.tap()
                    capture("15d_stock_nvda_news")
                }
                let profileTab = app.buttons["简况"]
                if profileTab.waitForExistence(timeout: 3) {
                    profileTab.tap()
                    capture("15e_stock_nvda_profile")
                }

                let backBtn = app.navigationBars.buttons.element(boundBy: 0)
                if backBtn.waitForExistence(timeout: 4) {
                    backBtn.tap()
                }
                _ = iceCard.waitForExistence(timeout: 5)
            }
        }

        // 8. 探索 Tab（AI 链 + 宏观脉冲）
        let exploreTab = tabButton(named: "探索", in: app)
        if exploreTab.waitForExistence(timeout: 4) {
            exploreTab.tap()
            _ = app.navigationBars["探索"].waitForExistence(timeout: 5)
            let rings = app.buttons["双环"]
            if rings.waitForExistence(timeout: 6) {
                capture("16_explore_ai_chain")
                rings.tap()
                let matrix = app.buttons["矩形"]
                XCTAssertTrue(matrix.waitForExistence(timeout: 4))
                XCTAssertTrue(rings.isSelected)
                capture("16b_explore_ai_rings")
                matrix.tap()
                XCTAssertTrue(matrix.isSelected)
            }
            let macroBtn = app.buttons["宏观脉冲"]
            if macroBtn.waitForExistence(timeout: 3) {
                macroBtn.tap()
                capture("17_explore_macro")
                app.swipeUp()
                app.swipeUp()
                capture("17a_explore_polymarket")
                app.swipeDown()
                app.swipeDown()
            }
            let sectors = app.buttons["行业板块"]
            if sectors.waitForExistence(timeout: 3) {
                sectors.tap()
                capture("17b_sectors")
            }
        }

        // 9. 冰析 Tab
        let digestTab = tabButton(named: "冰析", in: app)
        if digestTab.waitForExistence(timeout: 4) {
            digestTab.tap()
            _ = app.navigationBars["冰析"].waitForExistence(timeout: 5)
            let lead = app.buttons["digest_lead"]
            _ = lead.waitForExistence(timeout: 6)
            capture("18_digest_list")
            if lead.exists {
                lead.tap()
                let summary = app.buttons["速读摘要"]
                if summary.waitForExistence(timeout: 5) {
                    summary.tap()
                    capture("18b_summary")
                }
                let back = app.navigationBars.buttons.firstMatch
                if back.waitForExistence(timeout: 4) { back.tap() }
            }
        }

        // 10. 自选 Tab（核对证券级实时/参考价格与涨跌幅胶囊 + 关注行业）
        let watchlistTab = tabButton(named: "自选", in: app)
        if watchlistTab.waitForExistence(timeout: 4) {
            watchlistTab.tap()
            _ = app.navigationBars["自选"].waitForExistence(timeout: 5)
            capture("19_watchlist_quotes")
            let segTab = app.buttons["关注行业"]
            if segTab.waitForExistence(timeout: 3) {
                segTab.tap()
                capture("19b_watchlist_segments")
            }
            let bookmarkTab = app.buttons["收藏冰析"]
            if bookmarkTab.waitForExistence(timeout: 3) {
                bookmarkTab.tap()
                capture("19c_watchlist_bookmarks_empty")
                let stockTab = app.buttons["自选股"]
                if stockTab.exists { stockTab.tap() }
            }
        }

        // 11. 首页设置 + Pro 订阅权益页 + 行情源配置
        let home = tabButton(named: "今日", in: app)
        XCTAssertTrue(home.waitForExistence(timeout: 5))
        home.tap()
        let settings = app.buttons["home_settings_button"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        XCTAssertTrue(app.buttons["settings_done"].waitForExistence(timeout: 5))
        capture("20_settings")

        do {
            let proBanner = app.buttons["settings_pro_banner"]
            if proBanner.waitForExistence(timeout: 4) {
                proBanner.tap()
                let proTitle = app.navigationBars["IceBrief Pro"]
                if proTitle.waitForExistence(timeout: 5) {
                    capture("20b_pro_subscription_sheet")
                    let closePro = proTitle.buttons["完成"]
                    if closePro.exists { closePro.tap() }
                }
            }
        }

        do {
            let byokBtn = app.buttons["settings_byok_button"]
            if byokBtn.waitForExistence(timeout: 4) {
                byokBtn.tap()
                let guideToggle = app.buttons["byok_guide_toggle_finnhub"]
                XCTAssertTrue(guideToggle.waitForExistence(timeout: 5), "BYOK 免费申请引导按钮未出现")
                guideToggle.tap()
                capture("21_byok_guide_sheet")
            }
        }
    }

    private func searchButton(in app: XCUIApplication) -> XCUIElement {
        for title in ["搜索", "Search"] {
            let button = tabButton(named: title, in: app)
            if button.exists { return button }
        }
        return app.tabBars.buttons.element(boundBy: 4)
    }

    // These sections are data-dependent. Validate the actual content frame before padding.
    private func checkGutters(_ id: String, in app: XCUIApplication) {
        let content = app.descendants(matching: .any)[id]
        if content.waitForExistence(timeout: 2) {
            XCTAssertGreaterThanOrEqual(content.frame.minX - app.frame.minX, 15)
            XCTAssertGreaterThanOrEqual(app.frame.maxX - content.frame.maxX, 15)
        }
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tabButton(named title: String, in app: XCUIApplication) -> XCUIElement {
        let barButton = app.tabBars.buttons[title]
        if barButton.exists {
            return barButton
        }
        return app.buttons[title]
    }
}
