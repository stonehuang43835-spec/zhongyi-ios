import UIKit
import UserNotifications

extension Notification.Name {
    /// 通知点击后要求主界面跳转到指定页面（userInfo 里的 dshPage）。
    static let dshOpenPage = Notification.Name("dsh.openPage")
    /// 兼容旧用法：实时语音。
    static let dshOpenRealtimeVoice = Notification.Name("dsh.openRealtimeVoice")
}

/// 统一通知点击路由（iOS 端，2026-12-11 全局强制）。
///
/// 约定：所有通知的 `userInfo["dshPage"]` 指定目标页面；点开后由主界面按该值跳转，
/// **不允许一律回首页**。未知或不带 dshPage 时落到家庭关怀页。
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        // 首次安装立刻引导权限（麦克风/相机/位置/通知/蓝牙）
        PermissionSetupState.markLaunchChecked()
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
        let info = response.notification.request.content.userInfo
        let page = info["dshPage"] as? String ?? ""
        DispatchQueue.main.async {
            if page == "realtimeVoice" {
                NotificationCenter.default.post(name: .dshOpenRealtimeVoice, object: nil)
            }
            // 统一分发：主界面按 page 跳转（devicePwd / records / healthStatus /
            // location / familyCare / sos / firstCheck / metric:xxx）
            NotificationCenter.default.post(
                name: .dshOpenPage,
                object: nil,
                userInfo: info)
        }
        completionHandler()
    }
}

/// 首启权限引导标记（2026-12-11，全局强制）。
///
/// 新安装后第一次启动必须把麦克风/相机/位置/通知等权限配齐，
/// 否则语音唤醒、舌象拍摄、老人定位、穿戴同步都会被动失效。
enum PermissionSetupState {
    private static let key = "permission_setup_done"

    static var isDone: Bool {
        UserDefaults.standard.bool(forKey: key)
    }

    static func markDone() {
        UserDefaults.standard.set(true, forKey: key)
    }

    /// 启动时仅记录本次已检查，真正的引导由 MainView 弹出。
    static func markLaunchChecked() {
        if !isDone {
            UserDefaults.standard.set(false, forKey: "permission_setup_launched")
        }
    }
}
