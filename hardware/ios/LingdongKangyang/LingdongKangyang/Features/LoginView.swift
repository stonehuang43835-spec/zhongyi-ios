import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var phone = ""
    @State private var password = ""
    @State private var loading = false
    @State private var errorText: String?

    private var canSubmit: Bool {
        phone.count >= 6 && password.count >= 6 && !loading
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("灵动康养云")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                    Text(L10n.t("login.subtitle", session.language))
                        .font(.system(size: 14))
                        .foregroundStyle(Tokens.sub)

                    HeroCard {
                        VStack(alignment: .leading, spacing: 12) {
                            TextField("手机号", text: $phone)
                                .keyboardType(.phonePad)
                                .textContentType(.telephoneNumber)
                                .padding(12)
                                .background(Tokens.background)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            SecureField("密码", text: $password)
                                .textContentType(.password)
                                .padding(12)
                                .background(Tokens.background)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            if let errorText {
                                Text(errorText)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.hermes)
                            }
                            PrimaryButton(title: loading ? "登录中…" : L10n.t("login.submit", session.language), enabled: canSubmit) {
                                submit()
                            }
                        }
                    }

                    NavigationLink {
                        RegisterView()
                    } label: {
                        Text(L10n.t("login.register", session.language))
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Tokens.purple)
                    }

                    Text("与安卓、鸿蒙端使用同一账号与同一份健康档案。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(20)
            }
        }
    }

    private func submit() {
        errorText = nil
        loading = true
        Task {
            defer { loading = false }
            do {
                try await session.login(phone: phone, password: password)
            } catch {
                errorText = error.localizedDescription
            }
        }
    }
}
