import SwiftUI

/// 灵动机器人绑定：对照 Android `RobotBindActivity`（/xiaozhi/bindings、/xiaozhi/pair/scan）。
struct RobotBindView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var bindings: [[String: Any]] = []
    // 2026-12-16（BIND-UI-001）名下灵动机器人（家庭创建者可见）台数
    @State private var total = 0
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
                    PageHeader(eyebrow: "XIAOZHI",
                               title: total > 0 ? "灵动机器人（\\(total) 台）" : "灵动机器人",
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
        let member = item.str("member_name") ?? ""
        return HeroCard {
            HStack(spacing: 10) {
                IconCircle(systemName: "hifispeaker.fill", tint: Tokens.purple)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(.system(size: 14, weight: .semibold)).foregroundStyle(Tokens.ink)
                    Text([family, member, mode, mask(address)]
                         .filter { !$0.isEmpty }.joined(separator: " · "))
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
            // 2026-12-16（BIND-UI-001）台数以服务端 total 为准
            total = (data["total"] as? Int) ?? bindings.count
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
                    // 2026-12-15（第 104 轮）：状态映射为 Android 同一套中文，
                    // 原来只显示原始 status 字符串。
                    status = RobotCopy.stateLabel(state, deviceName: poll.str("device_name") ?? id)
                    if state == "confirmed" || state == "success" || state == "bound" {
                        await load()
                        break
                    }
                    if state == "failed" || state == "expired"
                        || state == "rejected" || state == "declined" {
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

// MARK: - 灵动语音设备绑定文案（对齐 Android `RobotBindActivity`）

enum RobotCopy {
    static let eyebrow = "LINGDONG ROBOT"
    static let title = "灵动语音设备"
    static let addressLabel = "地址："
    static let ownerLabel = "发起人："
    static let bindSuccess = "绑定成功"
    static let bindRejected = "设备已拒绝"
    static let bindExpired = "绑定已过期"
    static let waitFailed = "等待失败"
    static let waitingDevice = "等待设备确认"
    static let generatingConfirm = "正在生成绑定确认…"
    static let confirmBindInfo = "确认绑定信息"
    static let confirmBind = "确认绑定"
    static let boundToAccount = "已绑定到当前账号"
    static let requestFailed = "绑定请求失败"
    static let readFailed = "读取失败"
    static let expiredHint = "二维码/请求已过期，请重新扫描设备二维码。"
    static let memberModeHint = "其他成员扫码则为个人模式。"
    static let devicePageHint = "在设备屏幕的设备绑定页输入即可绑定到当前家庭。"
    static let back = "返回"

    /// 把后端 status 映射为 Android 同一套中文提示。
    static func stateLabel(_ state: String, deviceName: String) -> String {
        switch state {
        case "confirmed", "success", "bound":
            return bindSuccess + "：" + deviceName
        case "rejected", "declined":
            return bindRejected
        case "expired":
            return bindExpired
        case "failed":
            return waitFailed
        case "pending", "waiting", "":
            return waitingDevice
        default:
            return waitingDevice
        }
    }
}
