import SwiftUI

/// 灵动机器人绑定：对照 Android `RobotBindActivity`（/xiaozhi/bindings、/xiaozhi/pair/scan）。
struct RobotBindView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var bindings: [[String: Any]] = []
    @State private var deviceId = ""
    @State private var status = ""
    @State private var polling = false
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "XIAOZHI", title: "灵动机器人",
                               subtitle: "查看已绑定的语音设备，或为设备发起一次配对。")
                    if let errorText { Banner(text: errorText) }
                    if !status.isEmpty {
                        HeroCard {
                            Text(status)
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionTitle(title: "配对新的设备")
                            InputField(placeholder: "设备 ID（如 80:F1:B2:D2:EC:A7）", text: $deviceId)
                            Text("在设备屏幕的「配对」页可以看到设备 ID；发起后请到设备上确认。")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                            GhostButton(title: polling ? "等待设备确认…" : "开始配对", icon: "dot.radiowaves.left.and.right") {
                                Task { await startPair() }
                            }
                        }
                    }
                    if loading && bindings.isEmpty { HeroCard { LoadingBar() } }
                    ForEach(Array(bindings.enumerated()), id: \.offset) { _, item in
                        bindingCard(item)
                    }
                    if !loading && bindings.isEmpty {
                        HeroCard {
                            EmptyState(icon: "hifispeaker", title: "还没有绑定设备",
                                       message: "在设备上完成配对后，这里会显示家庭与成员。")
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle("灵动机器人")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func bindingCard(_ item: [String: Any]) -> some View {
        let address = item.str("device_address") ?? item.str("device_id") ?? ""
        let name = item.str("device_name") ?? "灵动机器人"
        let family = item.str("family_name") ?? ""
        let mode = item.str("mode_label") ?? ""
        return HeroCard {
            HStack(spacing: 10) {
                IconCircle(systemName: "hifispeaker.fill", tint: Tokens.purple)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(.system(size: 14, weight: .semibold)).foregroundStyle(Tokens.ink)
                    Text([family, mode, mask(address)].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                Spacer()
                Button {
                    Task { await unbind(address) }
                } label: {
                    Text("解绑")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.hermes)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 30)
                        .background(Tokens.hermes.opacity(0.12))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func mask(_ address: String) -> String {
        guard address.count > 8 else { return address }
        return String(address.prefix(5)) + "…" + String(address.suffix(4))
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/xiaozhi/bindings", token: session.token, language: session.language))
            bindings = (data["items"] as? [[String: Any]]) ?? []
            errorText = nil
        } catch {
            errorText = "绑定列表读取失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func startPair() async {
        let id = deviceId.trimmingCharacters(in: .whitespaces).uppercased()
        guard !id.isEmpty else { return }
        polling = true
        defer { polling = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/xiaozhi/pair/scan", method: "POST",
                body: ["device_id": id, "qr": ""],
                token: session.token, language: session.language))
            let sessionId = data.str("session_id") ?? ""
            status = "配对请求已发送，请在设备上确认…"
            if !sessionId.isEmpty {
                for _ in 0..<20 {
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                    let poll = APIClient.dict(try await APIClient.payload(
                        "/api/v1/xiaozhi/pair/status?session_id=\(sessionId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? sessionId)",
                        token: session.token, language: session.language))
                    let state = poll.str("status") ?? ""
                    status = "配对状态：\(state)"
                    if state == "confirmed" || state == "success" || state == "bound" {
                        status = "已绑定：\(poll.str("device_name") ?? id)"
                        await load()
                        break
                    }
                    if state == "failed" || state == "expired" {
                        break
                    }
                }
            }
            errorText = nil
        } catch {
            errorText = "发起配对失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func unbind(_ address: String) async {
        guard !address.isEmpty else { return }
        let encoded = address.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? address
        do {
            _ = try await APIClient.payload(
                "/api/v1/xiaozhi/bindings/\(encoded)", method: "DELETE",
                token: session.token, language: session.language)
            await load()
        } catch {
            errorText = "解绑失败：\(error.localizedDescription)"
        }
    }
}
