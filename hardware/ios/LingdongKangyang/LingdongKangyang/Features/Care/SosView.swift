import SwiftUI

/// 紧急求助：对照 Android `SosActivity`（POST /api/v1/sos）。
struct SosView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var countdown = 5
    @State private var running = true
    @State private var contacts: [[String: Any]] = []
    @State private var sent = false
    @State private var errorText: String?
    @State private var timer: Timer?

    var body: some View {
        ZStack {
            Color(hex: 0xE5484D).ignoresSafeArea()
            VStack(spacing: 18) {
                Text("紧急求助")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                Text(sent ? "已通知家人" : "\(countdown)")
                    .font(.system(size: 72, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .monospacedDigit()
                Text(sent ? "已把你的求助与位置发送给家人" : "倒计时结束后将通知家人；如情况紧急请直接拨打 120")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                if let errorText {
                    Text(errorText)
                        .font(.system(size: 12))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                }
                if !contacts.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("家人联系方式")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                        ForEach(Array(contacts.enumerated()), id: \.offset) { _, item in
                            let name = item.str("name") ?? "家人"
                            let phone = item.str("phone") ?? ""
                            if !phone.isEmpty, let url = URL(string: "tel://\(phone)") {
                                Link(destination: url) {
                                    HStack {
                                        Text(name).foregroundStyle(.white)
                                        Spacer()
                                        Text(phone).foregroundStyle(.white.opacity(0.85))
                                    }
                                    .font(.system(size: 13))
                                    .padding(10)
                                    .background(.white.opacity(0.16))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                }
                Spacer()
                if running {
                    Button {
                        cancel()
                    } label: {
                        Text("取消")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color(hex: 0xE5484D))
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(.white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 24)
                } else if sent {
                    NavigationLink {
                        ServiceHubView()
                    } label: {
                        Text("返回全部服务")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color(hex: 0xE5484D))
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(.white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 24)
                }
            }
            .padding(.top, 32)
            .padding(.bottom, 24)
        }
        .navigationTitle("紧急求助")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { start() }
        .onDisappear { timer?.invalidate() }
    }

    private func start() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            Task { @MainActor in
                if countdown > 1 {
                    countdown -= 1
                } else {
                    timer?.invalidate()
                    timer = nil
                    running = false
                    await send()
                }
            }
        }
    }

    private func cancel() {
        timer?.invalidate()
        timer = nil
        running = false
    }

    @MainActor
    private func send() async {
        var body: [String: Any] = ["message": "我按了紧急求助"]
        if let memberId = session.memberId { body["member_id"] = memberId }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/sos", method: "POST", body: body,
                token: session.token, language: session.language))
            contacts = (data["contacts"] as? [[String: Any]]) ?? []
            sent = true
            errorText = nil
        } catch {
            errorText = "求助发送失败：\(error.localizedDescription)，请直接拨打 120"
        }
    }
}
