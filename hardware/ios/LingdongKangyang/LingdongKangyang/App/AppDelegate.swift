import UIKit
import UserNotifications

extension Notification.Name {
    /// 通知点击后要求主界面打开实时语音。
    static let dshOpenRealtimeVoice = Notification.Name("dsh.openRealtimeVoice")
}

/// 统一通知点击路由（iOS 端）。
///
/// 目前只有 WakeWord 的「小安在叫你」通知，userInfo 带 dshPage=realtimeVoice；
/// 后续新增通知时在这里按 dshPage 分发，不要只把 App 拉起到首页。
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let page = response.notification.request.content.userInfo["dshPage"] as? String ?? ""
        if page == "realtimeVoice" {
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .dshOpenRealtimeVoice, object: nil)
            }
        }
        completionHandler()
    }
}
