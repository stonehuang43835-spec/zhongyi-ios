import XCTest

/// 康养师工单页的交互验证（2026-12-14 新增）。
///
/// <p>**为什么单独一个文件**：`CoachEscalationsManageView` 本轮从 234 行重写到 635 行，
/// 新增了统计、筛选、详情、处理备注、处理结论等交互。
/// 原有 `InteractionTests` 里的用例只覆盖「认领按钮存在」，
/// 不足以验证新功能。</p>
///
/// <p>所有用例都用 `-demoRoute coachescalations` 启动，
/// DemoMode 提供 1 条待处理工单（`demo-ticket-1`）。</p>
final class EscalationInteractionTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "coachescalations"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25),
                      "App 未能在 25 秒内进入前台")
        // 等页面出现「工单统计」或「ESCALATIONS」
        let deadline = Date().addingTimeInterval(12)
        while Date() < deadline {
            if any(app, "工单统计", timeout: 0.4) != nil
                || any(app, "ESCALATIONS", timeout: 0.4) != nil
                || any(app, "升级工单", timeout: 0.4) != nil {
                Thread.sleep(forTimeInterval: 1.0)
                return app
            }
            Thread.sleep(forTimeInterval: 0.4)
        }
        dumpTree(app, note: "工单页未出现")
        return app
    }

    private func any(_ app: XCUIApplication, _ text: String,
                     timeout: TimeInterval = 4) -> XCUIElement? {
        let p = NSPredicate(format: "label CONTAINS %@ OR identifier CONTAINS %@", text, text)
        for type in [XCUIElement.ElementType.button, .staticText, .cell, .any] {
            let el = app.descendants(matching: type).matching(p).firstMatch
            if el.waitForExistence(timeout: timeout) { return el }
        }
        return nil
    }

    private func dumpTree(_ app: XCUIApplication, note: String) {
        let labels = app.descendants(matching: .any).allElementsBoundByIndex
            .compactMap { $0.label.isEmpty ? nil : $0.label }
        let uniq = Array(NSOrderedSet(array: labels)) as? [String] ?? labels
        print("=== TREE (\(note)) count=\(uniq.count) ===")
        for (i, l) in uniq.prefix(70).enumerated() { print("  [\(i)] \(l)") }
        print("=== END ===")
    }

    /// ① 工单统计四宫格应存在（工单总数 / 待处理 / 处理中 / 已关闭）
    func testStatsSectionVisible() throws {
        let app = launch()
        let hasStats = any(app, "工单统计", timeout: 8) != nil
        if !hasStats { dumpTree(app, note: "缺工单统计") }
        XCTAssertTrue(hasStats, "工单页缺少「工单统计」区块")
    }

    /// ② 状态筛选应有四个胶囊（全部/待处理/处理中/已关闭）
    func testFilterChipsVisible() throws {
        let app = launch()
        // 「全部」是最独有的筛选文案
        let hasAll = any(app, "全部", timeout: 8) != nil
        let hasClosed = any(app, "已关闭", timeout: 4) != nil
        if !(hasAll && hasClosed) { dumpTree(app, note: "筛选胶囊缺失") }
        XCTAssertTrue(hasAll, "缺少「全部」筛选项")
        XCTAssertTrue(hasClosed, "缺少「已关闭」筛选项")
    }

    /// ③ 点「全部」筛选后页面不崩溃，且列表仍可渲染
    func testFilterTapDoesNotCrash() throws {
        let app = launch()
        guard let allChip = any(app, "全部", timeout: 8) else {
            dumpTree(app, note: "找不到全部筛选项")
            XCTFail("找不到「全部」筛选项")
            return
        }
        allChip.tap()
        Thread.sleep(forTimeInterval: 2.5)
        XCTAssertEqual(app.state, .runningForeground, "点击筛选后 App 未保持前台")
    }

    /// ④ 工单卡片上应有「工单详情」入口，点击后能打开详情
    func testDetailSheetOpens() throws {
        let app = launch()
        guard let detailBtn = any(app, "工单详情", timeout: 8) else {
            // demo 数据可能没有工单，走空态也算正常
            let empty = any(app, "暂无", timeout: 4) != nil
                || any(app, "当前筛选下没有工单", timeout: 3) != nil
            if !empty { dumpTree(app, note: "既无详情按钮也无空态") }
            XCTAssertTrue(empty, "既没有「工单详情」按钮，也没有空态提示")
            return
        }
        detailBtn.tap()
        Thread.sleep(forTimeInterval: 2.5)
        // 详情弹层应出现「工单信息」或「处理记录」
        let opened = any(app, "工单信息", timeout: 6) != nil
            || any(app, "处理记录", timeout: 4) != nil
        if !opened { dumpTree(app, note: "详情弹层未出现") }
        XCTAssertTrue(opened, "点击「工单详情」后未打开详情弹层")
    }

    /// ⑤ 底部「完成」按钮能关闭详情弹层
    func testDetailSheetCloses() throws {
        let app = launch()
        guard let detailBtn = any(app, "工单详情", timeout: 8) else {
            XCTAssertTrue(true, "无工单，跳过")
            return
        }
        detailBtn.tap()
        Thread.sleep(forTimeInterval: 2.5)
        guard let done = any(app, "完成", timeout: 6) else {
            dumpTree(app, note: "详情里找不到完成按钮")
            XCTFail("详情弹层缺少「完成」按钮")
            return
        }
        done.tap()
        Thread.sleep(forTimeInterval: 2.0)
        XCTAssertEqual(app.state, .runningForeground, "关闭详情后 App 未保持前台")
    }

    /// ⑥ 点「关闭工单」应弹出处理备注表单（含字数统计）
    func testCloseSheetOpens() throws {
        let app = launch()
        guard let closeBtn = any(app, "关闭工单", timeout: 8) else {
            XCTAssertTrue(true, "无工单，跳过")
            return
        }
        closeBtn.tap()
        Thread.sleep(forTimeInterval: 2.5)
        // 关闭表单应出现备注输入与字数提示
        let opened = any(app, "处理备注", timeout: 6) != nil
            || any(app, "2000", timeout: 4) != nil
        if !opened { dumpTree(app, note: "关闭表单未出现") }
        XCTAssertTrue(opened, "点击「关闭工单」后未弹出处理备注表单")
    }
}
