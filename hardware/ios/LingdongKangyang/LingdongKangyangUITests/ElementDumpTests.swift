import XCTest

/// iOS 页面元素清单采集（2026-12-14 新增，第 2 版：全量路由）。
///
/// <p>**目的**：为「iOS ≡ Android 逐页一致性」提供 **iOS 侧真实渲染的元素清单**。
/// 可访问性树就是 SwiftUI 实际绘制出来的文本/按钮/输入框，
/// 比读源码猜测准确得多。</p>
///
/// <p>**产出**：一行一个元素，格式 `ELEM|route|type|label`，
/// 由 CI 写入 `ci-shots/elements.log`，本地脚本再与 Android 源码文案比对。</p>
///
/// <p>**第 1 版只有 14 个页面（14 个独立 test 方法）**。本版改为
/// **数据驱动 + 单个测试方法遍历全部 66 条路由** ——
/// 避免了 66 个方法的重复代码，也更容易维护。</p>
final class ElementDumpTests: XCTestCase {

    /// 全部演示路由（与 `DemoRouteDestination` 的 case 一一对应，共 66 条）。
    ///
    /// <p>新增页面时必须同步：
    /// `_scratch/list_demo_routes.py` 可自动导出这个数组。</p>
    private static let routes: [String] = [
        // 用户端 · 健康与档案
        "metric", "health", "tongue", "records", "archive", "history",
        // 用户端 · 会员与资产
        "membership", "tokens", "referral", "share",
        // 用户端 · 设备
        "device", "wearable", "capabilities", "capabilityprobe", "xiaozhibind",
        "robotbind",
        // 用户端 · 家庭与照护
        "family", "join", "familycare", "elderlocationhome", "locationrecords",
        "geofence", "livelocation", "sos", "checkin",
        // 用户端 · 内容与工具
        "guide", "weekly", "scripts", "burnout", "dialect", "clinical", "firstcheck", "ecg", "constitutiontest",
        "women", "medicine", "privatekb", "voicehistory", "voicecommand",
        "voice", "consent", "privacy", "monitor", "alerts", "escalations",
        "userescalation", "anomaly", "medication", "extrametric", "wakephrase",
        "consultationchat", "background",
        // 用户端 · 其它
        "coach", "hub", "otherservices", "about", "legal", "avatar",
        "install", "pending", "register", "onboarding", "report", "goals",
        // 康养师专业端
        "coachlogin", "coachworkbench", "coachconsultations",
        "coachescalations", "coachprofile",
    ]

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    /// 遍历全部路由，采集每页的可访问性树元素。
    ///
    /// <p>用单个方法而不是 66 个 —— 每页都「启动 → 等渲染 → dump → 终止」，
    /// 逻辑完全一致，没必要拆开。</p>
    func testDumpAllRoutes() {
        for route in Self.routes {
            dump(route)
        }
    }

    // MARK: - 采集实现

    /// 采集单个页面。
    private func dump(_ route: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", route]
        app.launch()

        guard app.wait(for: .runningForeground, timeout: 25) else {
            print("ELEM|\(route)|__ERROR__|启动超时")
            app.terminate()
            return
        }

        // 等页面真的渲染出内容（有任意非空 label），而不是固定 sleep。
        // DemoMode 的假数据是同步返回的，一般 1–2 秒内就能出。
        var stable = false
        let deadline = Date().addingTimeInterval(12)
        while Date() < deadline {
            let any = app.descendants(matching: .any).firstMatch
            if any.exists && !any.label.isEmpty {
                stable = true
                break
            }
            Thread.sleep(forTimeInterval: 0.4)
        }
        Thread.sleep(forTimeInterval: 1.0)   // 让布局稳定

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
        // 补充枚举：禁用态控件与各类型元素（v1 踩过漏采 `.disabled` 的坑）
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
        if !stable { print("ELEM|\(route)|__WARN__|未观察到稳定内容") }

        app.terminate()
        Thread.sleep(forTimeInterval: 0.5)
    }
}
