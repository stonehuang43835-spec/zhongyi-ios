import SwiftUI

/// 儿童模式开关（iOS）——对齐 Android `ChildModeStore`。
///
/// 语义：开启后首页使用小朋友的称呼与轻量版内容。开关持久化在 UserDefaults，
/// 关闭即恢复常规展示。**只影响称呼与呈现，不隐藏任何功能**（与长辈模式同一原则）。
@MainActor
enum ChildModeStore {
    private static let key = "child_mode_enabled"

    static var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: key) }
        set {
            UserDefaults.standard.set(newValue, forKey: key)
            NotificationCenter.default.post(name: .childModeChanged, object: nil)
        }
    }
}

extension Notification.Name {
    static let childModeChanged = Notification.Name("child_mode_changed")
}
