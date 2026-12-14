import AVFoundation
import CoreLocation
import CoreBluetooth
import Photos
import SwiftUI
import UIKit
import UserNotifications

/// 首次安装权限引导（2026-12-11，全局强制）。
///
/// 三端同一约定：新装首启必须把麦克风/相机/位置/通知/蓝牙等权限配齐并展示状态，
/// 否则语音唤醒、舌象拍摄、老人外出定位、穿戴同步都会被动失效。
struct PermissionSetupView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var micGranted = false
    @State private var cameraGranted = false
    @State private var locationGranted = false
    @State private var notificationsGranted = false
    @State private var bluetoothGranted = false
    @State private var busy = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("SETUP")
                        .font(.system(size: 9, weight: .medium))
                        .tracking(1.4)
                        .foregroundStyle(Color.accentColor)
                    Text("先把权限配齐")
                        .font(.system(size: 20, weight: .bold))
                    Text("为了让语音唤醒、舌象拍摄、老人外出定位和穿戴同步正常工作，"
                         + "请允许以下权限。每一项都有明确用途，不会用于其它目的。")
                        .font(.system(size: 12))
                        .foregroundStyle(.primary)

                    VStack(spacing: 0) {
                        item("麦克风：语音唤醒与问询", micGranted)
                        item("相机：拍摄舌象与上传检查报告", cameraGranted)
                        item("位置：老人外出定位与到家提醒", locationGranted)
                        item("通知：健康预警、提醒与后台常驻", notificationsGranted)
                        item("蓝牙：连接康养戒指/手环", bluetoothGranted)
                    }
                    .padding(.top, 8)

                    Button {
                        Task { await requestAll() }
                    } label: {
                        Text(busy ? "正在请求…" : "一键开启必需权限")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(busy)

                    Button("打开本应用系统设置") {
                        openSystemSettings()
                    }
                    .font(.system(size: 13))

                    Button("完成，进入应用") {
                        PermissionSetupState.markDone()
                        dismiss()
                    }
                    .font(.system(size: 13))

                    Text("未开启的权限会导致对应功能不可用；点未开启项或下方按钮可直达系统设置手动开启。")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }
                .padding(20)
            }
            .navigationTitle("权限检查")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled()
        }
        .task { await refresh() }
    }

    @ViewBuilder
    private func item(_ title: String, _ granted: Bool) -> some View {
        HStack {
            Text(title).font(.system(size: 12))
            Spacer()
            Text(granted ? "已开启" : "未开启 ›")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(granted ? Color.green : Color.orange)
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
        // 2026-12-12：iOS 拒绝后不再弹窗，只能去系统设置手动开启
        .onTapGesture {
            if !granted { openSystemSettings() }
        }
    }

    /// 直达本应用的系统设置页（权限可逐项手动开启）。
    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func refresh() async {
        micGranted = AVAudioSession.sharedInstance().recordPermission == .granted
        cameraGranted = AVCaptureDevice.authorizationStatus(for: .video) == .authorized
        locationGranted = CLLocationManager().authorizationStatus == .authorizedWhenInUse
            || CLLocationManager().authorizationStatus == .authorizedAlways
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationsGranted = settings.authorizationStatus == .authorized
        if #available(iOS 13.1, *) {
            bluetoothGranted = CBManager.authorization == .allowedAlways
        }
    }

    private func requestAll() async {
        // 2026-12-14：演示/截图模式不发起权限申请 —— 系统弹窗会遮挡截图
        // （首次 SpeechRecognition 的「数据将发送给 Apple」确认框无法被脚本绕过）。
        guard !DemoMode.isEnabled else { return }
        busy = true
        defer { busy = false }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            AVAudioSession.sharedInstance().requestRecordPermission { _ in continuation.resume() }
        }
        _ = await AVCaptureDevice.requestAccess(for: .video)
        let manager = CLLocationManager()
        manager.requestWhenInUseAuthorization()
        _ = try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])
        await refresh()
    }
}
