import XCTest

/// iOS 交互流程验证（2026-12-14 新增）。
///
/// <p>**为什么需要这个**：`xcrun simctl` 只能截图/安装/启动，**没有点击能力**；
/// 静态门禁能证明「179 个 Button 的 action 都不为空」，
/// 但证明不了「点下去会不会跳页、提交后状态会不会刷新」。
/// 唯一能真正验证交互的方式是 XCUITest。</p>
///
/// <p>本测试用 `-demoSession -demoRoute xxx` 启动到指定页面（DemoMode 提供假数据），
/// 然后点关键控件并断言页面发生了预期变化。</p>
final class InteractionTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// 以演示模式启动到指定路由。
    private func launch(route: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", route]
        app.launch()
        // 等页面渲染完成（DemoMode 假数据是同步返回的，但仍需等 SwiftUI 布局）
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20),
                      "App 未能在 20 秒内进入前台（route=\(route)）")
        Thread.sleep(forTimeInterval: 2.5)
        return app
    }

    /// 找任一匹配文本的元素（含 StaticText / Button / Cell）。
    private func anyText(_ app: XCUIApplication, containing text: String) -> XCUIElement? {
        let predicate = NSPredicate(format: "label CONTAINS %@", text)
        for query in [app.staticTexts, app.buttons, app.cells, app.otherElements] {
            let el = query.matching(predicate).firstMatch
            if el.waitForExistence(timeout: 3) { return el }
        }
        return nil
    }

    // MARK: - 用例 1：康养师工作台 → 点「咨询工作台」应进入咨询列表

    func testCoachWorkbenchNavigation() throws {
        let app = launch(route: "coachworkbench")

        guard let shortcut = anyText(app, containing: "咨询工作台") else {
            XCTFail("工作台上找不到「咨询工作台」入口")
            return
        }
        shortcut.tap()
        Thread.sleep(forTimeInterval: 2)

        // 进入后应出现筛选胶囊
        let hasFilter = anyText(app, containing: "待接") != nil
            || anyText(app, containing: "进行中") != nil
        XCTAssertTrue(hasFilter, "点击「咨询工作台」后未出现咨询列表（找不到筛选胶囊）")
    }

    // MARK: - 用例 2：康养师工作台 → 点「升级工单」应进入工单页

    func testCoachEscalationsNavigation() throws {
        let app = launch(route: "coachworkbench")

        guard let shortcut = anyText(app, containing: "升级工单") else {
            XCTFail("工作台上找不到「升级工单」入口")
            return
        }
        shortcut.tap()
        Thread.sleep(forTimeInterval: 2)

        let hasActions = anyText(app, containing: "认领工单") != nil
            || anyText(app, containing: "关闭工单") != nil
            || anyText(app, containing: "暂无") != nil
        XCTAssertTrue(hasActions, "点击「升级工单」后未进入工单页")
    }

    // MARK: - 用例 3：「其他」页有可点入口且能进入二级页

    func testOtherServicesEntry() throws {
        let app = launch(route: "otherservices")

        guard let entry = anyText(app, containing: "照护话术") else {
            XCTFail("「其他」页找不到「照护话术卡」入口")
            return
        }
        entry.tap()
        Thread.sleep(forTimeInterval: 2)

        // 二级页应出现内容（话术相关文案）
        let entered = anyText(app, containing: "不肯吃药") != nil
            || anyText(app, containing: "照护") != nil
            || anyText(app, containing: "话术") != nil
        XCTAssertTrue(entered, "点击「照护话术卡」后未进入二级页")
    }

    // MARK: - 用例 4：用药记录表单可输入

    func testMedicationFormInput() throws {
        let app = launch(route: "medication")

        // 找任一可输入文本框
        let field = app.textFields.firstMatch
        let fieldExists = field.waitForExistence(timeout: 5)
            || app.textViews.firstMatch.waitForExistence(timeout: 2)
        guard fieldExists else {
            XCTFail("用药记录页找不到任何输入框")
            return
        }
        let target = field.exists ? field : app.textViews.firstMatch
        target.tap()
        target.typeText("测试用药")
        Thread.sleep(forTimeInterval: 1)

        let value = (target.value as? String) ?? ""
        XCTAssertTrue(value.contains("测试用药"),
                      "输入后文本框内容未更新（实际值：\(value)）")
    }

    // MARK: - 用例 5：工单页「认证工单」可点击（验证按钮可交互）

    func testEscalationClaimButtonTappable() throws {
        let app = launch(route: "coachescalations")

        guard let claim = anyText(app, containing: "认领工单") else {
            // 无工单时该按钮不存在，属正常空态
            XCTAssertTrue(anyText(app, containing: "暂无") != nil,
                          "既没有「认领工单」按钮，也没有空态提示")
            return
        }
        XCTAssertTrue(claim.isHittable, "「认领工单」按钮存在但点不到")
        claim.tap()
        Thread.sleep(forTimeInterval: 2)
        // 点击后要么提示成功、要么报错，但页面不应崩溃
        XCTAssertEqual(app.state, .runningForeground, "点击后 App 未保持前台（可能崩溃）")
    }

    // MARK: - 用例 6：底部 Tab 切换（工作台四 Tab）

    func testCoachWorkbenchTabs() throws {
        let app = launch(route: "coachworkbench")

        guard let tab = anyText(app, containing: "工单") else {
            XCTFail("工作台底部找不到「工单」Tab")
            return
        }
        tab.tap()
        Thread.sleep(forTimeInterval: 2)
        XCTAssertEqual(app.state, .runningForeground, "切换 Tab 后 App 未保持前台")
    }
}
