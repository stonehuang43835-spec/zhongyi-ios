import SwiftUI

@main
struct LingdongKangyangApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var session = SessionStore.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .preferredColorScheme(.light)
        }
    }
}

@MainActor
struct RootView: View {
    @EnvironmentObject private var session: SessionStore
    /// 2026-12-11 全局强制：新装首启先引导配齐权限。
    ///
    /// 2026-12-14 截图/UI 测试实测发现的 P0：`PermissionSetupState.isDone` 默认 false，
    /// 于是**演示模式下这个权限 sheet 会盖住所有 `-demoRoute` 页面** ——
    /// `-demoRoute coachescalations` 截出来的其实是「先把权限配齐」引导页，
    /// 而不是工单页；XCUITest 也因此永远点不到工作台的快捷入口。
    /// 演示模式只为截图/自动化服务，不需要真实权限，直接跳过。
    @State private var showPermissionSetup = !PermissionSetupState.isDone
        && !DemoMode.isEnabled

    var body: some View {
        Group {
            if session.isLoggedIn {
                // 2026-12-13 iOS 一致性：康养师账号直接进工作台
                // （对齐 Android `LoginActivity` → `CoachMainActivity`）。
                if session.isCoach {
                    NavigationStack { CoachWorkbenchView() }
                } else {
                    MainTabView()
                }
            } else {
                NavigationStack { LoginView() }
            }
        }
        .sheet(isPresented: $showPermissionSetup) {
            PermissionSetupView()
        }
        .onAppear {
            if session.isLoggedIn { schedulePostLoginServices() }
        }
        .onChange(of: session.isLoggedIn) { loggedIn in
            if loggedIn {
                schedulePostLoginServices()
            } else {
                WearableAutoSync.shared.stop()
                WakeWordService.shared.stop()
                ElderLocationService.shared.stop()
            }
        }
    }

    /// 先让首页完成首次渲染，再启动语音/穿戴/定位；避免启动瞬间申请权限或初始化 SDK 阻塞交互。
    @MainActor
    private func schedulePostLoginServices() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard session.isLoggedIn else { return }
            if !DemoMode.isEnabled { WakeWordService.shared.startIfPossible() }
            WearableAutoSync.shared.start()
            // 2026-12-11 P0：未设设备密码时每 4 小时提醒一次
            DevicePwdWatcher.shared.start()
            await restoreElderLocation()
        }
    }

    @MainActor
    private func restoreElderLocation() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        guard let setting = try? await APIClient.locationSetting(
            memberId: memberId,
            token: session.token,
            language: session.language
        ), setting.flag("enabled") else { return }
        ElderLocationService.shared.configure(
            memberId: memberId,
            memberName: setting.str("member_name") ?? "老人",
            setting: setting,
            token: session.token ?? "",
            language: session.language
        )
        ElderLocationService.shared.start()
    }
}
