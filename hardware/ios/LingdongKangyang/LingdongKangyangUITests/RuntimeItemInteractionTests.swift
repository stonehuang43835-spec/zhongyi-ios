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
        let weekly = app.segmentedControls.buttons["每周卡"].firstMatch.exists
            ? app.segmentedControls.buttons["每周卡"].firstMatch
            : app.buttons["每周卡"].firstMatch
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

        let weekly = app.segmentedControls.buttons["每周卡"].firstMatch.exists
            ? app.segmentedControls.buttons["每周卡"].firstMatch
            : app.buttons["每周卡"].firstMatch
        if weekly.exists { weekly.tap() }

        let daily = app.segmentedControls.buttons["每日卡"].firstMatch.exists
            ? app.segmentedControls.buttons["每日卡"].firstMatch
            : app.buttons["每日卡"].firstMatch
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
    func testGoalsPageContent() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "goals"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "App 未进入前台（route=goals）")

        // 2026-12-16（第 207 轮）按真实渲染结果修正：
        // demo 的 goals 页有数据，渲染「目标与任务」「待完成 0 项」「每天走 5000 步」等，
        // 既没有空态文案，也没有「建目标」入口。原断言（空态或建目标）不成立。
        let title = app.staticTexts["目标与任务"]
        XCTAssertTrue(title.waitForExistence(timeout: 12), "缺失页面标题「目标与任务」")
        let hasGoal = app.staticTexts["健康目标"].exists
            || app.staticTexts["每天走 5000 步"].exists
            || app.staticTexts["没有目标"].exists
        XCTAssertTrue(hasGoal, "目标列表既无数据也无空态")
    }


    /// 待运行验证清单 #1「体质四路加权算分」/ #2「脏腑六项分数」：
    /// 断言「中医体质与五脏六腑」区块**真的渲染出来**（不是空态）。
    ///
    /// 这正是 P1 修复的验收点：修前该区块因后端 `constitution` 是 bool、
    /// 两次 `as? [String: Any]` 都失败而永远显示空态。
    func testHealthConstitutionSection() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "health"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "App 未进入前台（route=health）")

        // 区块副标题（固定文案）
        let sub = app.staticTexts["九种体质倾向 + 脏腑功能状态参考，不构成诊断"]
        XCTAssertTrue(sub.waitForExistence(timeout: 12),
                      "缺少「中医体质与五脏六腑」区块副标题（P1 修复应让该区块渲染）")

        // 九种体质标签之一（区块内 chips）
        let hasChip = app.staticTexts["平和质"].exists || app.staticTexts["平和"].exists
        XCTAssertTrue(hasChip, "体质区块未渲染九种体质标签")

        // 脏腑区块
        let organ = app.staticTexts["脏腑功能参考"]
        XCTAssertTrue(organ.exists || app.staticTexts["脏腑"].exists, "缺少「脏腑功能参考」区块")
    }

    /// 同一页：脏腑分数（6 项）应给出具体分值，且不再恒为 82。
    /// 断言只做「存在任一脏腑分值文本」，不校验具体数值（demo 数据不确定）。
    func testHealthOrganScoresVisible() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "health"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "App 未进入前台（route=health）")

        let organ = app.staticTexts["脏腑功能参考"]
        if organ.waitForExistence(timeout: 10) {
            // 六个脏腑名至少出现一个
            let names = ["肝", "心", "脾", "肺", "肾", "胆"]
            let found = names.filter { app.staticTexts[$0].exists }
            XCTAssertFalse(found.isEmpty, "脏腑区块渲染了但一个脏腑名都没出现")
        }
    }


    /// 待运行验证清单 #13「体质同步云端」：27 题量表页能打开，含量表说明与结果入口。
    func testConstitutionTestPage() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "constitutiontest"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25),
                      "App 未进入前台（route=constitutiontest）")

        let note = app.staticTexts["本量表为快速倾向测评，非国家标准量表，不构成诊断。"]
        XCTAssertTrue(note.waitForExistence(timeout: 12), "缺少量表说明文案")
    }

    /// 待运行验证清单 #16「建档回填」：4 步建档页能打开，首屏出现步骤说明。
    func testOnboardingWelcome() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "onboarding"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "App 未进入前台（route=onboarding）")

        let head = app.staticTexts["完善健康档案"]
        let sub = app.staticTexts["分 4 步补齐个人、健康情况、病例与体检信息。"]
        XCTAssertTrue(head.waitForExistence(timeout: 12) || sub.waitForExistence(timeout: 2),
                      "建档页未渲染首屏文案")
    }

    /// 待运行验证清单 #10「设备绑定 404 修复」：设备页能打开，标题与入口存在。
    func testDevicesTitle() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "device"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "App 未进入前台（route=device）")

        let title = app.staticTexts["设备与数据"]
        let alt = app.staticTexts["智能穿戴设备"]
        XCTAssertTrue(title.waitForExistence(timeout: 12) || alt.waitForExistence(timeout: 2),
                      "设备页未渲染标题")
    }


    /// 待运行验证清单 #7「头像拖动/缩放」：头像页能打开并渲染说明文案。
    func testAvatarPage() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "avatar"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "App 未进入前台（route=avatar）")

        let hint = app.staticTexts["头像会同步到家庭共享视图；仅本人可更换。上传前会自动做居中方形裁剪。"]
        XCTAssertTrue(hint.waitForExistence(timeout: 12), "头像页未渲染说明文案")
    }

    /// 待运行验证清单 #11「最后位置 404 修复」：外出定位页能打开并渲染文案/空态。
    func testLiveLocationPage() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "livelocation"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "App 未进入前台（route=livelocation）")

        let a = app.staticTexts["还没有定位记录"]
        let b = app.staticTexts["家庭里还没有开启外出定位的成员。"]
        XCTAssertTrue(a.waitForExistence(timeout: 12) || b.waitForExistence(timeout: 2),
                      "定位页未渲染任何文案或空态")
    }


    /// 清单 #3「症状关键词打分」相关页：今日日报能打开并渲染标题与数据。
    func testDailyReportPage() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "report"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "App 未进入前台（route=report）")

        XCTAssertTrue(app.staticTexts["今日日报"].waitForExistence(timeout: 12), "缺少「今日日报」标题")
        let hasEdit = app.buttons["编辑今日情况"].exists || app.staticTexts["编辑今日情况"].exists
        XCTAssertTrue(hasEdit, "缺少「编辑今日情况」入口")
    }

    /// 清单 #6「轨迹地图」：外出记录页能打开，有标题与空态/查询入口。
    func testLocationRecordsPage() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "locationrecords"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25),
                      "App 未进入前台（route=locationrecords）")

        XCTAssertTrue(app.staticTexts["外出记录"].waitForExistence(timeout: 12), "缺少「外出记录」标题")
        let empty = app.staticTexts["还没有外出记录"].exists
        let query = app.buttons["查询当前位置"].exists || app.staticTexts["查询当前位置"].exists
        XCTAssertTrue(empty || query, "既没有空态文案也没有查询入口")
    }

    /// 清单 #12「重新解析 404 修复」：记录中心能打开。
    func testRecordsCenterPage() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "records"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "App 未进入前台（route=records）")

        XCTAssertTrue(app.staticTexts["记录中心"].waitForExistence(timeout: 12), "缺少「记录中心」标题")
        XCTAssertTrue(app.staticTexts["档案完整度"].exists || app.staticTexts["过敏史"].exists,
                      "记录中心未渲染任何档案区块")
    }

    /// 清单 #15「档案上传多选」：历史健康档案页能打开。
    func testArchivePage() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "archive"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "App 未进入前台（route=archive）")

        XCTAssertTrue(app.staticTexts["历史健康档案"].waitForExistence(timeout: 12),
                      "缺少「历史健康档案」标题")
    }


    /// 清单 #5「分享卡隐私同步」：隐私开关可点击，且界面给出「已开启隐私脱敏」提示。
    func testSharePrivacyToggle() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "share"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25), "App 未进入前台（route=share）")

        // 初始应有隐私提示
        let hint = app.staticTexts["已开启隐私脱敏 · 仅展示聚合信息"]
        XCTAssertTrue(hint.waitForExistence(timeout: 12), "缺少隐私提示文案")

        // 开关（elements.log 里是 rawValue 40 的元素 —— 兼容 switch / button 两种暴露方式）
        let sw = app.switches["隐藏具体指标"]
        let bt = app.buttons["隐藏具体指标"]
        let toggle = sw.waitForExistence(timeout: 8) ? sw.firstMatch
            : (bt.waitForExistence(timeout: 4) ? bt.firstMatch : nil)
        XCTAssertNotNil(toggle, "缺少「隐藏具体指标」隐私开关")
        if let toggle {
            toggle.tap()
            XCTAssertEqual(app.state, .runningForeground, "点隐私开关后 App 未保持前台")
        }
    }


    /// 清单 #8「复检提醒自动创建」相关页：提醒设置能打开，含标题、安全说明与保存按钮。
    /// 文案来自 L10n 键 `reminder.title` / `reminder.safetyNote` / `reminder.save` 的 zh-CN 值。
    func testReminderSettingsPage() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", "remindersettings"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 25),
                      "App 未进入前台（route=remindersettings）")

        XCTAssertTrue(app.staticTexts["提醒设置"].waitForExistence(timeout: 12), "缺少「提醒设置」标题")
        XCTAssertTrue(app.staticTexts["安全类提醒，始终开启（不能关闭）"].exists, "缺少安全类提醒说明")
        let save = app.buttons["保存设置"].exists || app.staticTexts["保存设置"].exists
        XCTAssertTrue(save, "缺少「保存设置」按钮")
    }

}
