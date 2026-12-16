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
}
