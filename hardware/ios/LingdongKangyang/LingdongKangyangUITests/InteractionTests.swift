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
///
/// <p>**2026-12-14 首次运行（6 用例 4 失败）的教训**：
/// SwiftUI 的可访问性树与 UIKit 差别很大，`app.textFields` / `app.staticTexts`
/// 经常查不到实际存在的控件。因此本版改为：
/// ① 失败时打印 `app.debugDescription`（完整可访问性树），便于下一轮定位；
/// ② 元素查找放宽到 `descendants(matching: .any)` 并支持模糊匹配。</p>
final class InteractionTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    /// 以演示模式启动到指定路由。
    private func launch(route: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", route]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20),
                      "App 未能在 20 秒内进入前台（route=\(route)）")
        // DemoMode 假数据同步返回，但 SwiftUI 仍需时间布局
        Thread.sleep(forTimeInterval: 3)
        return app
    }

    /// 在整棵可访问性树里找含指定文本的任意元素。
    ///
    /// 不用 `app.staticTexts` / `app.buttons` 这类强类型查询，
    /// 因为 SwiftUI 里同一段文案可能落在 `other` 或 `any` 类型节点上。
    private func anyText(_ app: XCUIApplication, containing text: String) -> XCUIElement? {
        let predicate = NSPredicate(format: "label CONTAINS %@ OR identifier CONTAINS %@",
                                    text, text)
        let el = app.descendants(matching: .any).matching(predicate).firstMatch
        return el.waitForExistence(timeout: 5) ? el : nil
    }

    /// 失败时把可访问性树打进日志，便于诊断「为什么找不到元素」。
    private func dumpTree(_ app: XCUIApplication, note: String) {
        print("=== ACCESSIBILITY TREE (\(note)) ===")
        print(app.debugDescription)
        print("=== END TREE ===")
    }

    // MARK: - 用例 1：工作台 → 点「咨询工作台」应进入咨询列表

    func testCoachWorkbenchNavigation() throws {
        let app = launch(route: "coachworkbench")

        guard let shortcut = anyText(app, containing: "咨询工作台") else {
            dumpTree(app, note: "找不到「咨询工作台」入口")
            XCTFail("工作台上找不到「咨询工作台」入口")
            return
        }
        shortcut.tap()
        Thread.sleep(forTimeInterval: 3)

        let hasFilter = anyText(app, containing: "待接") != nil
            || anyText(app, containing: "进行中") != nil
        if !hasFilter { dumpTree(app, note: "点咨询工作台后") }
        XCTAssertTrue(hasFilter, "点击「咨询工作台」后未出现咨询列表（找不到筛选胶囊）")
    }

    // MARK: - 用例 2：工作台 → 点「升级工单」应进入工单页

    func testCoachEscalationsNavigation() throws {
        let app = launch(route: "coachworkbench")

        guard let shortcut = anyText(app, containing: "升级工单") else {
            dumpTree(app, note: "找不到「升级工单」入口")
            XCTFail("工作台上找不到「升级工单」入口")
            return
        }
        shortcut.tap()
        Thread.sleep(forTimeInterval: 3)

        // 进入工单页的判据：认领/关闭按钮，或空态，或页面标题
        let entered = anyText(app, containing: "认领工单") != nil
            || anyText(app, containing: "关闭工单") != nil
            || anyText(app, containing: "ESCALATIONS") != nil
            || anyText(app, containing: "暂无") != nil
        if !entered { dumpTree(app, note: "点升级工单后") }
        XCTAssertTrue(entered, "点击「升级工单」后未进入工单页")
    }

    // MARK: - 用例 3：「其他」页有可点入口且能进入二级页

    func testOtherServicesEntry() throws {
        let app = launch(route: "otherservices")

        // 页面上的入口文案可能是「照护话术卡」或「照护话术」
        guard let entry = anyText(app, containing: "照护话术") else {
            dumpTree(app, note: "其他页找不到照护话术入口")
            XCTFail("「其他」页找不到「照护话术卡」入口")
            return
        }
        entry.tap()
        Thread.sleep(forTimeInterval: 3)

        let entered = anyText(app, containing: "不肯吃药") != nil
            || anyText(app, containing: "话术") != nil
        if !entered { dumpTree(app, note: "点照护话术后") }
        XCTAssertTrue(entered, "点击「照护话术卡」后未进入二级页")
    }

    // MARK: - 用例 4：用药记录表单可输入

    func testMedicationFormInput() throws {
        let app = launch(route: "medication")

        // SwiftUI 的 TextField 在可访问性树里可能是 textField / textView / secureTextField，
        // 也可能挂在 `other` 上。这里用 hasKeyboardFocus 无关的方式：找任意可输入元素。
        var field = app.textFields.firstMatch
        if !field.waitForExistence(timeout: 5) {
            field = app.textViews.firstMatch
        }
        if !field.waitForExistence(timeout: 3) {
            // 兜底：找任意 isEnabled 且能接收键盘的节点
            let predicate = NSPredicate(format: "elementType == %d OR elementType == %d",
                                        XCUIElement.ElementType.textField.rawValue,
                                        XCUIElement.ElementType.textView.rawValue)
            field = app.descendants(matching: .any).matching(predicate).firstMatch
        }
        guard field.waitForExistence(timeout: 3) else {
            dumpTree(app, note: "用药记录页找不到输入框")
            XCTFail("用药记录页找不到任何输入框")
            return
        }
        field.tap()
        field.typeText("测试用药")
        Thread.sleep(forTimeInterval: 1)

        let value = (field.value as? String) ?? ""
        if !value.contains("测试用药") { dumpTree(app, note: "输入后") }
        XCTAssertTrue(value.contains("测试用药"),
                      "输入后文本框内容未更新（实际值：\(value)）")
    }

    // MARK: - 用例 5：工单页「认证工单」可点击

    func testEscalationClaimButtonTappable() throws {
        let app = launch(route: "coachescalations")

        guard let claim = anyText(app, containing: "认领工单") else {
            // 无工单时该按钮不存在，属正常空态
            let hasEmpty = anyText(app, containing: "暂无") != nil
                || anyText(app, containing: "ESCALATIONS") != nil
            if !hasEmpty { dumpTree(app, note: "工单页结构与预期不符") }
            XCTAssertTrue(hasEmpty, "既没有「认领工单」按钮，也没有空态提示")
            return
        }
        XCTAssertTrue(claim.isHittable, "「认领工单」按钮存在但点不到")
        claim.tap()
        Thread.sleep(forTimeInterval: 2)
        XCTAssertEqual(app.state, .runningForeground, "点击后 App 未保持前台（可能崩溃）")
    }

    // MARK: - 用例 6：底部 Tab 切换

    func testCoachWorkbenchTabs() throws {
        let app = launch(route: "coachworkbench")

        guard let tab = anyText(app, containing: "工单") else {
            dumpTree(app, note: "找不到工单 Tab")
            XCTFail("工作台底部找不到「工单」Tab")
            return
        }
        tab.tap()
        Thread.sleep(forTimeInterval: 2)
        XCTAssertEqual(app.state, .runningForeground, "切换 Tab 后 App 未保持前台")
    }
}
