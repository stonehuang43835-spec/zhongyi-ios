import SwiftUI

@main
struct LingdongKangyangApp: App {
    @StateObject private var session = SessionStore.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .preferredColorScheme(.light)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        if session.token?.isEmpty == false {
            HomeView()
        } else {
            LoginView()
        }
    }
}
