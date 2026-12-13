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

    /// 尽力同步到服务端；失败静默（本地已生效）。
    func saveToServer(token: String?, language: String) async {
        guard let token, !token.isEmpty else { return }
        _ = try? await APIClient.payload(
            "/api/v1/voice/wake-phrase",
            method: "PUT",
            body: ["wake": wake, "end": end],
            token: token, language: language)
    }

    /// 从服务端拉取（多设备/换机后一致）；服务端为空时保留本地默认。
    func syncFromServer(token: String?, language: String) async {
        guard let token, !token.isEmpty else { return }
        guard let payload = try? await APIClient.payload(
            "/api/v1/voice/wake-phrase", token: token, language: language) else { return }
        let data = APIClient.dict(payload)
        let wakeValue = data.str("wake") ?? ""
        let endValue = data.str("end") ?? ""
        if !wakeValue.isEmpty || !endValue.isEmpty {
            defaults.set(wakeValue.isEmpty ? Self.defaultWake : wakeValue, forKey: wakeKey)
            defaults.set(endValue.isEmpty ? Self.defaultEnd : endValue, forKey: endKey)
            NotificationCenter.default.post(name: .wakePhraseChanged, object: nil)
        }
    }
}

extension Notification.Name {
    static let wakePhraseChanged = Notification.Name("wake_phrase_changed")
}
