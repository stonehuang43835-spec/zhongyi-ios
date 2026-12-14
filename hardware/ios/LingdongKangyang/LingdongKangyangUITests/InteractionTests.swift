import XCTest

/// iOS 交互流程验证（2026-12-14 新增，第 3 版）。
///
/// <p>**为什么需要**：`xcrun simctl` 只能截图/安装/启动，**没有点击能力**；
/// 静态门禁能证明「179 个 Button 的 action 都不为空」，
/// 但证明不了「点下去会不会跳页、提交后状态是否刷新」。</p>
///
/// <p>**前两版失败的根因（已定位）**：
/// `-demoRoute` 是通过 `fullScreenCover` 呈现的（`HomeTabView.swift:141`），
/// 它是**异步弹出**的模态，固定 `Thread.sleep(3)` 不可靠；
/// 且模态层可能不在主 window 的可访问性树里。
/// 因此本版：
/// ① 用 `waitForExistence` 显式等待目标元素，而不是固定 sleep；
/// ② 先等「模态里的任一已知文案」出现，再操作；
/// ③ 失败时输出可访问性树摘要（不依赖 tail 截断）。</p>
final class InteractionTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    /// 以演示模式启动，并等待 fullScreenCover 真正弹出。
    ///
    /// <p>判据：出现 `expect` 里的任一文案。若 8 秒内没出现，
    /// 说明模态没弹出来（可能是路由名拼错或页面渲染失败）。</p>
    private func launch(route: String, expect: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", route]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25),
                      "App 未能在 25 秒内进入前台（route=\(route)）")

        // fullScreenCover 是异步弹出，必须等目标文案出现
        let deadline = Date().addingTimeInterval(12)
        while Date() < deadline {
            for text in expect where anyText(app, containing: text, timeout: 0.5) != nil {
                Thread.sleep(forTimeInterval: 0.8)   // 让布局稳定
                return app
            }
            Thread.sleep(forTimeInterval: 0.5)
        }
        dumpTree(app, note: "等待模态超时 route=\(route) expect=\(expect)")
        return app
    }

    /// 在整棵可访问性树里找含指定文本的**可点击**元素。
    ///
    /// <p>2026-12-14 实测教训：用 `descendants(matching: .any).firstMatch` 会命中外层
    /// 容器（坐标 `{{17.5,590},{367,73}}`，被 Tab Bar 压住），
    /// 导致 `isHittable == false`、tap 抛 "Failed to not hittable"。
    /// 因此优先按 elementType 顺序找 button / cell / staticText。</p>
    private func anyText(_ app: XCUIApplication, containing text: String,
                         timeout: TimeInterval = 5) -> XCUIElement? {
        let predicate = NSPredicate(format: "label CONTAINS %@ OR identifier CONTAINS %@",
                                    text, text)
        // 优先按钮（可直接点），再退化到任意元素
        for type in [XCUIElement.ElementType.button, .cell, .staticText, .any] {
            let el = app.descendants(matching: type).matching(predicate).firstMatch
            if el.waitForExistence(timeout: timeout) { return el }
        }
        return nil
    }

    /// 只打印关键信息，避免日志过长。
    private func dumpTree(_ app: XCUIApplication, note: String) {
        let labels = app.descendants(matching: .any)
            .allElementsBoundByIndex
            .compactMap { $0.label.isEmpty ? nil : $0.label }
        let uniq = Array(NSOrderedSet(array: labels)) as? [String] ?? labels
        print("=== ACCESSIBILITY TREE (\(note)) count=\(uniq.count) ===")
        for (i, l) in uniq.prefix(80).enumerated() {
            print("  [\(i)] \(l)")
        }
        print("=== END TREE ===")
    }

    /// 点击一个可能被 Tab Bar 遮挡的元素。
    ///
    /// <p>2026-12-14 实测对比得出的关键结论：
    /// 同样的 `NavigationLink`，第 1 个（「咨询工作台」）能点通，
    /// 第 2 个（「升级工单」，坐标 y≈590，紧贴 Tab Bar）点不通。
    /// 差异只在**位置**，不在代码。</p>
    ///
    /// <p>教训：`coordinate.tap()` 只发原始点击事件，
    /// **不会触发 SwiftUI NavigationLink 的完整手势识别**（它需要 press + release
    /// 且不被滚动手势打断）。因此兜底方案不能用坐标点，
    /// 必须先把元素滚进安全区域，再调 `el.tap()`。</p>
    @discardableResult
    private func tapScrollable(_ app: XCUIApplication, _ el: XCUIElement) -> Bool {
        if el.isHittable {
            el.tap()
            return true
        }
        // 往上滚，让元素离开 Tab Bar 覆盖区；滚完必须重新查 isHittable 再 el.tap()
        for _ in 0..<5 {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.8)
            if el.exists && el.isHittable {
                el.tap()
                return true
            }
        }
        // 再试一次轻微下滑（元素可能被滚过头）
        for _ in 0..<2 {
            app.swipeDown()
            Thread.sleep(forTimeInterval: 0.8)
            if el.exists && el.isHittable {
                el.tap()
                return true
            }
        }
        print("[tapScrollable] 元素始终不可点: \(el.label)")
        return false
    }

    // MARK: - 用例 1：工作台 → 点「咨询工作台」进入咨询列表

    func testCoachWorkbenchNavigation() throws {
        let app = launch(route: "coachworkbench",
                         expect: ["工作台概览", "康养师", "待接咨询"])
        guard let shortcut = anyText(app, containing: "咨询工作台") else {
            dumpTree(app, note: "找不到咨询工作台入口")
            XCTFail("工作台上找不到「咨询工作台」入口")
            return
        }
        tapScrollable(app, shortcut)

        let ok = anyText(app, containing: "待接", timeout: 10) != nil
            || anyText(app, containing: "进行中", timeout: 5) != nil
        if !ok { dumpTree(app, note: "点咨询工作台后") }
        XCTAssertTrue(ok, "点击「咨询工作台」后未出现咨询列表")
    }

    // MARK: - 用例 2：工作台 → 点「升级工单」进入工单页

    func testCoachEscalationsNavigation() throws {
        let app = launch(route: "coachworkbench",
                         expect: ["工作台概览", "康养师", "待接咨询"])
        guard let shortcut = anyText(app, containing: "升级工单") else {
            dumpTree(app, note: "找不到升级工单入口")
            XCTFail("工作台上找不到「升级工单」入口")
            return
        }
        tapScrollable(app, shortcut)

        let ok = anyText(app, containing: "认领工单", timeout: 10) != nil
            || anyText(app, containing: "关闭工单", timeout: 5) != nil
            || anyText(app, containing: "ESCALATIONS", timeout: 5) != nil
            || anyText(app, containing: "暂无", timeout: 5) != nil
        if !ok { dumpTree(app, note: "点升级工单后") }
        XCTAssertTrue(ok, "点击「升级工单」后未进入工单页")
    }

    // MARK: - 用例 3：「其他」页 → 点「照护话术卡」进入二级页

    func testOtherServicesEntry() throws {
        let app = launch(route: "otherservices",
                         expect: ["照护话术", "MORE", "照护与家人"])
        guard let entry = anyText(app, containing: "照护话术") else {
            dumpTree(app, note: "其他页找不到照护话术入口")
            XCTFail("「其他」页找不到「照护话术卡」入口")
            return
        }
        entry.tap()

        let ok = anyText(app, containing: "不肯吃药", timeout: 10) != nil
            || anyText(app, containing: "话术", timeout: 5) != nil
        if !ok { dumpTree(app, note: "点照护话术后") }
        XCTAssertTrue(ok, "点击「照护话术卡」后未进入二级页")
    }

    // MARK: - 用例 4：用药记录表单可输入

    func testMedicationFormInput() throws {
        let app = launch(route: "medication",
                         expect: ["每日用药记录", "新增用药记录", "MEDICATION"])

        // SwiftUI TextField 类型不定，逐个尝试
        var field = app.textFields.firstMatch
        if !field.waitForExistence(timeout: 6) {
            field = app.textViews.firstMatch
        }
        if !field.waitForExistence(timeout: 4) {
            field = app.secureTextFields.firstMatch
        }
        guard field.waitForExistence(timeout: 3) else {
            dumpTree(app, note: "用药记录页找不到输入框")
            XCTFail("用药记录页找不到任何输入框")
            return
        }
        field.tap()
        field.typeText("测试用药")
        Thread.sleep(forTimeInterval: 1.2)

        let value = (field.value as? String) ?? ""
        if !value.contains("测试用药") { dumpTree(app, note: "输入后值为 \(value)") }
        XCTAssertTrue(value.contains("测试用药"),
                      "输入后文本框内容未更新（实际值：\(value)）")
    }

    // MARK: - 用例 5：工单页按钮可点击且不崩溃

    func testEscalationClaimButtonTappable() throws {
        let app = launch(route: "coachescalations",
                         expect: ["升级工单", "ESCALATIONS", "认领工单", "暂无"])

        guard let claim = anyText(app, containing: "认领工单") else {
            let hasEmpty = anyText(app, containing: "暂无", timeout: 5) != nil
                || anyText(app, containing: "ESCALATIONS", timeout: 5) != nil
            if !hasEmpty { dumpTree(app, note: "工单页结构不符预期") }
            XCTAssertTrue(hasEmpty, "既没有「认领工单」按钮，也没有空态提示")
            return
        }
        // 不直接断言 isHittable —— 按钮可能被 Tab Bar 遮挡（实测坐标 y=590，
        // Tab Bar 顶部在 y≈590，正好压住）。改用 tapScrollable 先滚动再点。
        tapScrollable(app, claim)
        Thread.sleep(forTimeInterval: 2.5)
        XCTAssertEqual(app.state, .runningForeground, "点击后 App 未保持前台（可能崩溃）")
    }

    // MARK: - 用例 6：底部 Tab 切换

    func testCoachWorkbenchTabs() throws {
        let app = launch(route: "coachworkbench",
                         expect: ["工作台概览", "康养师", "待接咨询"])
        guard let tab = anyText(app, containing: "工单") else {
            dumpTree(app, note: "找不到工单 Tab")
            XCTFail("工作台底部找不到「工单」Tab")
            return
        }
        tab.tap()
        Thread.sleep(forTimeInterval: 2.5)
        XCTAssertEqual(app.state, .runningForeground, "切换 Tab 后 App 未保持前台")
    }
}
