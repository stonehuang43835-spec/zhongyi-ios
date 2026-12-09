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

    var body: some View {
        Group {
            if session.isLoggedIn {
                MainTabView()
            } else {
                NavigationStack { LoginView() }
            }
        }
        .onAppear {
            if session.isLoggedIn {
                if !DemoMode.isEnabled { WakeWordService.shared.startIfPossible() }
                WearableAutoSync.shared.start()
                Task { await restoreElderLocation() }
            }
        }
        .onChange(of: session.isLoggedIn) { loggedIn in
            if loggedIn {
                if !DemoMode.isEnabled { WakeWordService.shared.startIfPossible() }
                WearableAutoSync.shared.start()
                Task { await restoreElderLocation() }
            } else {
                WearableAutoSync.shared.stop()
                WakeWordService.shared.stop()
                ElderLocationService.shared.stop()
            }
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
