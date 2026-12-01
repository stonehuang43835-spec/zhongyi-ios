import SwiftUI

struct JoinFamilyView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var code = ""
    @State private var info: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?
    @State private var message: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("加入家庭")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(Tokens.ink)
                            Text("输入家人给你的邀请码，验证后即可加入家庭并共享康养档案。")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                            TextField("邀请码", text: $code)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .font(.system(size: 18, weight: .medium, design: .monospaced))
                                .padding(12)
                                .background(Tokens.background)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            HStack(spacing: 10) {
                                GhostButton(title: loading ? "校验中…" : "校验", icon: "checkmark.seal") {
                                    Task { await validate() }
                                }
                                PrimaryButton(title: "加入", enabled: !loading && !info.isEmpty) {
                                    Task { await redeem() }
                                }
                            }
                            if let familyName = info.str("family_name") ?? info.str("name"), !familyName.isEmpty {
                                Text("家庭：\(familyName)")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.purple)
                            }
                            if let message { Banner(text: message, tone: Tokens.green) }
                            if let errorText { Banner(text: errorText) }
                        }
                    }
                    Text("加入后你的数据仍只对家人可见；可随时在家庭页退出。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
        }
        .navigationTitle("加入家庭")
        .navigationBarTitleDisplayMode(.inline)
    }

    @MainActor
    private func validate() async {
        let value = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            info = APIClient.dict(try await APIClient.payload(
                "/api/v1/invites/validate?code=\(value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value)",
                token: session.token,
                language: session.language
            ))
            if info.isEmpty { errorText = "邀请码无效或已过期" } else { errorText = nil }
        } catch {
            info = [:]
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func redeem() async {
        let value = code.trimmingCharacters(in: .whitespacesAndNewlines)
        loading = true
        defer { loading = false }
        do {
            _ = try await APIClient.payload(
                "/api/v1/invites/\(value)/redeem",
                method: "POST",
                token: session.token,
                language: session.language
            )
            await session.refreshMember()
            message = "已加入家庭"
        } catch {
            errorText = error.localizedDescription
        }
    }
}
