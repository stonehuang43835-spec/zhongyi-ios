import Foundation
import UserNotifications

/// 设备密码 4 小时巡检（2026-12-11，P0 安全）。
///
/// 出厂密码 0000 是公开值，不设新密码等于设备对任何 App 敞开。
/// 只要有「已绑定但未设新密码」的设备，每 4 小时提醒一次，直到用户完成设置。
/// 通知点击直达设备密码设置页（userInfo["dshPage"] = "devicePwd"）。
@MainActor
final class DevicePwdWatcher {
    static let shared = DevicePwdWatcher()

    /// 4 小时。
    static let interval: TimeInterval = 4 * 60 * 60

    private var task: Task<Void, Never>?
    private let defaults = UserDefaults.standard
    private let lastCheckKey = "device_pwd_last_check"

    private init() {}

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.tick()
                try? await Task.sleep(nanoseconds: UInt64(Self.interval * 1_000_000_000))
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private func tick() async {
        guard let token = SessionStore.shared.token, !token.isEmpty,
              let memberId = SessionStore.shared.memberId, !memberId.isEmpty else { return }
        defaults.set(Date().timeIntervalSince1970, forKey: lastCheckKey)
        guard let payload = try? await APIClient.payload(
            "/api/v1/devices/password-pending?member_id=\(memberId)",
            token: token,
            language: SessionStore.shared.language) else { return }
        let data = APIClient.dict(payload)
        guard data.flag("pending") else { return }
        await notify(mac: data.str("external_id") ?? "",
                     deviceId: data.str("device_id") ?? "",
                     name: data.str("name") ?? "穿戴设备")
    }

    private func notify(mac: String, deviceId: String, name: String) async {
        let center = UNUserNotificationCenter.current()
        guard let granted = try? await center.requestAuthorization(options: [.alert, .sound]),
              granted else { return }
        let content = UNMutableNotificationContent()
        content.title = "为穿戴设备设置专属密码"
        content.body = "出厂密码 0000 是公开的，其他 App 也能连上你的设备。点此设置 4 位新密码。"
        content.userInfo = [
            "dshPage": "devicePwd",
            "deviceMac": mac,
            "deviceId": deviceId,
            "deviceName": name,
        ]
        let request = UNNotificationRequest(
            identifier: "device_pwd_9421",
            content: content,
            trigger: nil)
        try? await center.add(request)
    }
}
