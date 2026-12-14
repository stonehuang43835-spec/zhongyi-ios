import XCTest

/// iOS 页面元素清单采集（2026-12-14 新增）。
///
/// <p>**目的**：为「iOS ≡ Android 逐页一致性」提供 **iOS 侧的真实渲染元素清单**。
/// 可访问性树就是 SwiftUI 实际绘制出来的文本/按钮/输入框，
/// 比读源码猜测准确得多。</p>
///
/// <p>产出一行一个元素，格式 `<route>|<type>|<label>`，
/// 由 CI 追加到 `ci-shots/elements.log`，本地脚本再与 Android 源码文案比对。</p>
///
/// <p>**为什么不用截图做这件事**：截图只能人眼看，无法机器比对；
/// 可访问性树是结构化的，能直接算出覆盖率。</p>
final class ElementDumpTests: XCTestCase {

    /// 需要采集的页面（与 CI workflow 的 ROUTES 对应）。
    private static let routes = [
        "medication", "consultationchat", "extrametric", "wearable", "otherservices",
        "familycare", "background", "userescalation", "elderlocationhome", "anomaly",
        "wakephrase", "capabilityprobe", "coachlogin", "coachworkbench",
        "coachconsultations", "coachescalations", "coachprofile",
    ]

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    /// 采集单个页面的元素清单并打印（用唯一前缀便于 CI 用 grep 提取）。
    private func dump(_ route: String, expect: [String]) {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", route]
        app.launch()
        guard app.wait(for: .runningForeground, timeout: 25) else {
            print("ELEM|\(route)|__ERROR__|启动超时")
            return
        }

        // 等目标页出现
        let deadline = Date().addingTimeInterval(12)
        var appeared = false
        while Date() < deadline {
            for text in expect {
                let p = NSPredicate(format: "label CONTAINS %@", text)
                if app.descendants(matching: .any).matching(p).firstMatch
                    .waitForExistence(timeout: 0.4) {
                    appeared = true
                    break
                }
            }
            if appeared { break }
            Thread.sleep(forTimeInterval: 0.4)
        }
        Thread.sleep(forTimeInterval: 1.0)

        // 采集所有非空 label（去重保序）
        //
        // 2026-12-14 踩坑：`allElementsBoundByIndex` 对**禁用态**控件
        // （如 `.disabled(!enabled)` 的 Toggle）可能不返回，
        // 导致「久坐语音播报」这类真实存在的开关被漏采，
        // 从而在比对里误判为「iOS 缺失」。
        // 因此额外按类型做一轮 `matching()` 全量枚举，合并结果。
        var seen = Set<String>()
        var count = 0

        func record(_ el: XCUIElement) {
            let label = el.label.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !label.isEmpty, !seen.contains(label) else { return }
            if label == "灵动康养云" || label.hasPrefix("Vertical scroll bar") { return }
            seen.insert(label)
            let type = String(describing: el.elementType)
            print("ELEM|\(route)|\(type)|\(label.replacingOccurrences(of: "|", with: "/"))")
            count += 1
        }

        for el in app.descendants(matching: .any).allElementsBoundByIndex {
            if count >= 120 { break }
            record(el)
        }
        // 补充枚举：禁用态控件与各类型元素
        if count < 120 {
            for type in [XCUIElement.ElementType.staticText, .button, .switch,
                         .textField, .textView, .cell, .other] {
                for el in app.descendants(matching: type).allElementsBoundByIndex {
                    if count >= 120 { break }
                    record(el)
                }
            }
        }
        print("ELEM|\(route)|__COUNT__|\(count)")
        app.terminate()
    }

    func testDumpMedication() {
        dump("medication", expect: ["每日用药记录", "新增用药记录"])
    }

    func testDumpOtherServices() {
        dump("otherservices", expect: ["照护话术", "MORE"])
    }

    func testDumpWearable() {
        dump("wearable", expect: ["智能穿戴设备", "SMART WEARABLE"])
    }

    func testDumpFamilyCare() {
        dump("familycare", expect: ["家人留言", "FAMILY"])
    }

    func testDumpBackground() {
        dump("background", expect: ["后台", "BACKGROUND"])
    }

    func testDumpUserEscalation() {
        dump("userescalation", expect: ["需要支持", "SUPPORT"])
    }

    func testDumpElderLocationHome() {
        dump("elderlocationhome", expect: ["外出设置", "ELDER"])
    }

    func testDumpAnomaly() {
        dump("anomaly", expect: ["健康异常", "HEALTH ALERT"])
    }

    func testDumpWakePhrase() {
        dump("wakephrase", expect: ["唤醒", "WAKE WORD"])
    }

    func testDumpCapabilityProbe() {
        dump("capabilityprobe", expect: ["设备能力", "CAPABILITY PROBE"])
    }

    func testDumpCoachWorkbench() {
        dump("coachworkbench", expect: ["工作台概览", "康养师"])
    }

    func testDumpCoachEscalations() {
        dump("coachescalations", expect: ["升级工单", "ESCALATIONS"])
    }

    func testDumpCoachProfile() {
        dump("coachprofile", expect: ["我的资料", "COACH PROFILE"])
    }

    func testDumpCoachConsultations() {
        dump("coachconsultations", expect: ["咨询工作台", "CONSULTATIONS"])
    }
}
