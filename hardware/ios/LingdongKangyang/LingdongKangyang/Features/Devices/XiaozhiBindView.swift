import SwiftUI

/// 小智语音设备绑定：对照 Android `XiaozhiBindActivity`（生成 6 位配对码）。
struct XiaozhiBindView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var families: [[String: Any]] = []
    @State private var members: [[String: Any]] = []
    @State private var familyId = ""
    @State private var memberId = ""
    @State private var mode = "family"
    @State private var code = ""
    @State private var loading = false
    @State private var generating = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "VOICE DEVICE", title: "语音设备绑定",
                               subtitle: "生成 6 位配对码，在灵动语音设备上输入即可绑定到当前家庭。")
                    stepCard
                    if let errorText { Banner(text: errorText) }
                    if !code.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                SectionTitle(title: "配对码已生成")
                                Text(code)
                                    .font(.system(size: 40, weight: .bold))
                                    .tracking(8)
                                    .foregroundStyle(Tokens.purple)
                                    .frame(maxWidth: .infinity)
                                Text("在设备屏幕的配对键盘上输入这 6 位数字；10 分钟内有效。")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.sub)
                            }
                        }
                    }
                    Text("设备绑定后，家庭语音会按当前选择的成员回答；可在设备上说“换成妈妈”等切换成员。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .padding(.bottom, 40)
            }
        }
        .navigationTitle("语音设备绑定")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var stepCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "只需一步")
                Text("选择家庭成员")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                Picker("家庭成员", selection: $memberId) {
                    ForEach(members.indices, id: \.self) { index in
                        Text(members[index].str("name") ?? "成员")
                            .tag(members[index].str("id") ?? "")
                    }
                }
                .pickerStyle(.menu)
                .tint(Tokens.purple)
                Text("绑定模式")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                SegmentPills(items: [("family", "家庭共用"), ("self", "仅本人")], selection: $mode)
                Button {
                    Task { await generate() }
                } label: {
                    Text(generating ? "生成中…" : "生成配对码")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 46)
                        .background(memberId.isEmpty ? Tokens.purple.opacity(0.4) : Tokens.purple)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(generating || memberId.isEmpty)
                if loading { LoadingBar() }
            }
        }
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let familiesData = APIClient.dict(try await APIClient.payload(
                "/api/v1/records/families", token: session.token, language: session.language))
            families = (familiesData["items"] as? [[String: Any]]) ?? (familiesData["families"] as? [[String: Any]]) ?? []
            if let first = families.first {
                familyId = first.str("id") ?? ""
                let membersData = APIClient.dict(try await APIClient.payload(
                    "/api/v1/records/families/\(familyId)/members", token: session.token, language: session.language))
                members = (membersData["items"] as? [[String: Any]]) ?? (membersData["members"] as? [[String: Any]]) ?? []
                memberId = members.first?.str("id") ?? session.memberId ?? ""
            }
            errorText = nil
        } catch {
            errorText = "家庭信息读取失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func generate() async {
        guard !familyId.isEmpty, !memberId.isEmpty else { return }
        generating = true
        defer { generating = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/xiaozhi/device-bind-code", method: "POST",
                body: ["family_id": familyId, "member_id": memberId, "mode": mode],
                token: session.token, language: session.language))
            code = data.str("code") ?? data.str("bind_code") ?? data.str("pairing_code") ?? ""
            if code.isEmpty {
                errorText = "服务端没有返回配对码，请稍后重试"
            } else {
                errorText = nil
            }
        } catch {
            errorText = "生成配对码失败：\(error.localizedDescription)"
        }
    }
}
