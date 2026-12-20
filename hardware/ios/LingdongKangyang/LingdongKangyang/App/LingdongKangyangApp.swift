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
    /// 2026-12-15：用于「回前台时检查晨间起床」（iOS 无后台常驻计步）。
    @Environment(\.scenePhase) private var scenePhase
    /// 2026-12-11 全局强制：新装首启先引导配齐权限。
    ///
    /// 2026-12-14 截图/UI 测试实测发现的 P0：权限 sheet 会盖住所有 `-demoRoute` 页面，
    /// 截出来的是「先把权限配齐」而非目标页，XCUITest 也点不到任何入口。
    ///
    /// <p>修法演进：<br>
    /// ① `@State = !isDone && !DemoMode.isEnabled` —— **无效**，sheet 仍弹出；<br>
    /// ② 改为**默认 false**，由 `.onAppear` 在非演示模式时才置 true —— 这样
    /// `@State` 初值永远不会让 sheet 有机会挂上，最稳。</p>
    @State private var showPermissionSetup = false

    var body: some View {
        Group {
            if session.isLoggedIn {
                // 2026-12-14：演示模式下**优先按 -demoRoute 渲染**。
                // 否则 coach 账号会被 `isCoach` 直接送到工作台，
                // `-demoRoute coachescalations` 之类的深链永远不生效
                // （实测：该路由截出来的是工作台，不是工单页）。
                if DemoMode.isEnabled, DemoMode.route != nil {
                    NavigationStack { DemoRouteHost() }
                } else if session.isCoach {
                    // 2026-12-13 iOS 一致性：康养师账号直接进工作台
                    // （对齐 Android `LoginActivity` → `CoachMainActivity`）。
                    NavigationStack { CoachWorkbenchView() }
                } else if session.familyApprovalPending {
                    // 2026-12-15（第 140 轮）：家庭邀请注册待审核拦截。
                    // Android 用 `PendingApprovalActivity` 拦住，审核通过前进不了首页；
                    // 审核通过后 PendingApprovalView 会清除该标记，这里自动切到 MainTabView。
                    NavigationStack { PendingApprovalView() }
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
            // 演示/截图模式跳过权限引导（否则会盖住所有 -demoRoute 页面）
            if !DemoMode.isEnabled && !PermissionSetupState.isDone {
                showPermissionSetup = true
            }
            if session.isLoggedIn { schedulePostLoginServices() }
        }
        .onChange(of: session.isLoggedIn) { loggedIn in
            if loggedIn {
                schedulePostLoginServices()
            } else {
                WearableAutoSync.shared.stop()
                AiSlotPrefetcher.shared.stop()
                WakeWordService.shared.stop()
                ElderLocationService.shared.stop()
            }
        }
        // 2026-12-15 用户需求：5 点后检测到走动 → 晨间语音问候 + 今日首检提醒。
        // iOS 无后台常驻计步（审核与耗电限制），采用「回前台时检查」：
        // 用户起床后打开 App 即触发，与 Android 后台随时判定略有差异但不影响体验。
        .onChange(of: scenePhase) { phase in
            if phase == .active, session.isLoggedIn, !DemoMode.isEnabled {
                Task { await MorningBriefingPlayer.shared.checkMorningWakeIfNeeded(session: session) }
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
            AiSlotPrefetcher.shared.start()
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
