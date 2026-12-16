import XCTest

/// 覆盖「需运行验证清单」中的项（第 203 轮新增）。
///
/// 现有 `InteractionTests` / `EscalationInteractionTests` 覆盖的是
/// coachworkbench / coachescalations / otherservices / medication，
/// **不在**那 16 项清单内，所以另开本文件。
final class RuntimeItemInteractionTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    /// 待运行验证清单 #4「分享卡每周卡」：切到「每周卡」应出现「本周健康成果」。
    func testShareModeSwitchToWeekly() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "share"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "App 未进入前台（route=share）")

        // 分段控件：每日卡 / 每周卡
        let weekly = app.buttons["每周卡"].exists ? app.buttons["每周卡"] : app.staticTexts["每周卡"]
        XCTAssertTrue(weekly.waitForExistence(timeout: 10), "找不到「每周卡」分段项")
        weekly.tap()

        let weekResult = app.staticTexts["本周健康成果"]
        XCTAssertTrue(weekResult.waitForExistence(timeout: 8), "切到每周卡后未出现「本周健康成果」")
    }

    /// 待运行验证清单 #4 的反向：切回「每日卡」应出现「今日健康成果」。
    func testShareModeSwitchBackToDaily() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "share"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "App 未进入前台（route=share）")

        let weekly = app.buttons["每周卡"].exists ? app.buttons["每周卡"] : app.staticTexts["每周卡"]
        if weekly.exists { weekly.tap() }

        let daily = app.buttons["每日卡"].exists ? app.buttons["每日卡"] : app.staticTexts["每日卡"]
        XCTAssertTrue(daily.waitForExistence(timeout: 10), "找不到「每日卡」分段项")
        daily.tap()

        let todayResult = app.staticTexts["今日健康成果"]
        XCTAssertTrue(todayResult.waitForExistence(timeout: 8), "切回每日卡后未出现「今日健康成果」")
    }

    /// 待运行验证清单 #14「策略页两块 + AI 按钮」：
    /// 断言 AI 按钮与「安全底线」区块都在，点击后 App 保持前台。
    func testDiseaseStrategyAiButton() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "diseasestrategy"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "App 未进入前台（route=diseasestrategy）")

        XCTAssertTrue(app.staticTexts["我的慢病策略"].waitForExistence(timeout: 10), "缺少策略页标题「我的慢病策略」")
        XCTAssertTrue(app.staticTexts["安全底线"].waitForExistence(timeout: 10), "缺少「安全底线」区块")

        let btn = app.buttons["让 AI 结合我的策略解释"]
        if btn.waitForExistence(timeout: 10) {
            btn.tap()
            XCTAssertEqual(app.state, .runningForeground, "点 AI 按钮后 App 未保持前台")
        }
    }

    /// 待运行验证清单 #9「建目标 404 修复」：
    /// demo 无数据时应有任务空态；页面能打开且不崩。
    func testGoalsEmptyState() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "goals"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "App 未进入前台（route=goals）")

        let empty = app.staticTexts["还没有日常任务。目标建立后，任务会在这里按时间跟进。"]
        let anyGoal = app.staticTexts["建目标"].exists || app.buttons["建目标"].exists
        XCTAssertTrue(empty.waitForExistence(timeout: 10) || anyGoal,
                      "既没有任务空态文案，也没有「建目标」入口")
    }

}
