import SwiftUI

struct RegisterView: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss

    @State private var username = ""
    @State private var phone = ""
    @State private var password = ""
    @State private var loading = false
    @State private var errorText: String?

    private var canSubmit: Bool {
        username.count >= 1 && phone.count >= 6 && password.count >= 6 && !loading
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("创建账号")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                    Text("注册后与安卓、鸿蒙共用同一账号与健康档案。")
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)

                    HeroCard {
                        VStack(alignment: .leading, spacing: 12) {
                            InputField(placeholder: L10n.t("auth.nickname", session.language), text: $username)
                            InputField(placeholder: L10n.t("auth.phone", session.language), text: $phone)
                            InputField(placeholder: L10n.t("auth.password", session.language) + "（至少 6 位）", text: $password, secure: true)
                            if let errorText { Banner(text: errorText) }
                            PrimaryButton(title: loading ? "注册中…" : L10n.t("auth.register", session.language), enabled: canSubmit) {
                                submit()
                            }
                        }
                    }
                    Text("注册即表示同意《用户协议》与《隐私政策》；健康数据默认仅本人可见，可随时撤回授权。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(20)
            }
        }
        .navigationTitle("注册")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func submit() {
        errorText = nil
        loading = true
        Task {
            defer { loading = false }
            do {
                _ = try await APIClient.payload(
                    "/api/v1/users/register",
                    method: "POST",
                    body: [
                        "username": username,
                        "phone": phone,
                        "password": password,
                        "role": "patient"
                    ],
                    language: session.language
                )
                try await session.login(phone: phone, password: password)
                dismiss()
            } catch {
                errorText = error.localizedDescription
            }
        }
    }
}
