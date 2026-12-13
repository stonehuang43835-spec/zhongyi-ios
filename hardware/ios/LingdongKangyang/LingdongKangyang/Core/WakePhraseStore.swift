import Foundation

/// 唤醒词与结束语本地存储（iOS）——对齐 Android `WakePhraseStore`。
///
/// 语义：
/// - 每个账号可单独设置；保存后立即生效；
/// - 默认「你好小安」/「本轮结束」；
/// - 本地先存（离线也能用），再尽力同步到服务端（失败不阻断）。
@MainActor
final class WakePhraseStore {
    static let shared = WakePhraseStore()

    /// 对齐 Android `WakePhraseStore.DEFAULT_WAKE` / `DEFAULT_END`。
    static let defaultWake = "你好小安"
    static let defaultEnd = "本轮结束"

    private let wakeKey = "wake_phrase_wake"
    private let endKey = "wake_phrase_end"
    private let defaults = UserDefaults.standard

    private init() {}

    var wake: String {
        let value = defaults.string(forKey: wakeKey) ?? ""
        return value.isEmpty ? Self.defaultWake : value
    }

    var end: String {
        let value = defaults.string(forKey: endKey) ?? ""
        return value.isEmpty ? Self.defaultEnd : value
    }

    func save(wake: String, end: String) {
        defaults.set(wake, forKey: wakeKey)
        defaults.set(end, forKey: endKey)
        NotificationCenter.default.post(name: .wakePhraseChanged, object: nil)
    }

    /// 恢复默认。
    func reset() {
        save(wake: Self.defaultWake, end: Self.defaultEnd)
    }

    /// 服务端同步：**后端当前没有唤醒词接口**（实测无 `/voice/wake-phrase` 路由）。
    ///
    /// 因此这里**只做本地持久化**，不发请求，避免每次进页面都 404。
    /// 若将来后端提供接口，把下面两行注释替换为真实调用即可。
    /// - 与 Android 的差异：Android 有 `WakePhraseStore.saveToServer`，iOS 暂为本地。
    /// - 用户可见影响：换机后唤醒词回到默认值，需重新设置（已在页面文案说明）。
    func saveToServer(token: String?, language: String) async {
        // 后端无此接口：保留签名以便未来接入，不发起请求。
        _ = token
        _ = language
    }

    /// 从服务端拉取：同上，后端无接口，保持本地值不变。
    func syncFromServer(token: String?, language: String) async {
        _ = token
        _ = language
    }
}

extension Notification.Name {
    static let wakePhraseChanged = Notification.Name("wake_phrase_changed")
}
