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
/// **数据驱动 + 单个测试方法遍历全部 82 条路由** ——
/// 避免了 66 个方法的重复代码，也更容易维护。</p>
final class ElementDumpTests: XCTestCase {

    /// 全部演示路由（与 `DemoRouteDestination` 的 case 一一对应，共 82 条）。
    ///
    /// <p>新增页面时必须同步：
    /// `_scratch/list_demo_routes.py` 可自动导出这个数组。</p>
    private static let routes: [String] = [
        // 用户端 · 健康与档案
        "metric", "health", "focusweight", "realtimevoice", "unifieduser", "voicerobot", "smsauth", "permissionsetup", "mycare", "login", "followupplan", "devicepwdsetup", "coachregistration", "diseasestrategy", "tongue", "records", "archive", "history",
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
        "voice", "consent", "privacy", "privacysettings", "monitor", "alerts", "escalations",
        "userescalation", "anomaly", "medication", "remindersettings", "extrametric", "wakephrase",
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
    ///
    /// **性能（2026-12-15 优化）**：`allElementsBoundByIndex` 每次都要把整棵可访问性树
    /// 通过 IPC 拉回来，复杂页要几秒。原实现按 7 种类型各遍历一次 = 7 次全树快照，
    /// 69 页累计会拖到 40 分钟以上。
    /// 现在**只做一次全量快照**，靠 `elementType` 天然覆盖所有类型
    /// （`descendants(matching: .any)` 已包含按钮/文本/输入/开关）。
    private func dump(_ route: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-demoSession", "-demoRoute", route]
        app.launch()

        guard app.wait(for: .runningForeground, timeout: 15) else {
            print("ELEM|\(route)|__ERROR__|启动超时")
            app.terminate()
            return
        }

        // 等页面渲染出内容（有任意非空 label）。DemoMode 假数据同步返回，一般 1–2 秒。
        // 上限从 12s 降到 8s：超时的页面本来也采不到有效内容，早退出省时间。
        // 2026-12-15（第 143 轮）：原实现用
        //   `app.descendants(matching: .any).firstMatch`
        // 判「有没有渲染出内容」，但 firstMatch 通常是**没有 label 的容器**
        // （根 Window / ScrollView），于是 about、alerts 这种明明有 10-20 条文本的
        // 页面也被标成「未观察到稳定内容」。
        // 改为等「至少一个 staticText 或 button 出现」。
        let deadline = Date().addingTimeInterval(8)
        while Date() < deadline {
            if app.staticTexts.count > 0 || app.buttons.count > 0 {
                break
            }
            Thread.sleep(forTimeInterval: 0.3)
        }

        var seen = Set<String>()
        var count = 0

        // 单次全量快照
        let all = app.descendants(matching: .any).allElementsBoundByIndex
        for el in all {
            if count >= 150 { break }
            let label = el.label.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !label.isEmpty, !seen.contains(label) else { continue }
            if label == "灵动康养云" || label.hasPrefix("Vertical scroll bar") { continue }
            seen.insert(label)
            let type = String(describing: el.elementType)
            print("ELEM|\(route)|\(type)|\(label.replacingOccurrences(of: "|", with: "/"))")
            count += 1
        }

        print("ELEM|\(route)|__COUNT__|\(count)")
        // 2026-12-15（第 143 轮）：只有真的一条都没采到才报警。
        if count == 0 { print("ELEM|\(route)|__WARN__|未观察到稳定内容") }

        app.terminate()
    }
}
