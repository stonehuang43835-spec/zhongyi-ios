import SwiftUI

/// 康养师登录（iOS）——对齐 Android `LoginActivity` 的 coach 分支。
///
/// 后端契约：`POST /api/v1/professional/login`，请求体 `UserLogin`（**email** + password）；
/// 成功后 `GET /api/v1/professional/me` 取 `real_name`，再进入 `CoachWorkbenchView`。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct CoachLoginView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var account = ""
    @State private var password = ""
    @State private var loading = false
    @State private var errorText: String?
    @State private var goWorkbench = false

    private var canSubmit: Bool {
        !account.trimmingCharacters(in: .whitespaces).isEmpty
            && password.count >= 6 && !loading
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    PageHeader(
                        eyebrow: L10n.t("coach.eyebrow.login", session.language),
                        title: L10n.t("coach.login.title", session.language),
                        subtitle: L10n.t("coach.login.subtitle", session.language))

                    HeroCard {
                        VStack(alignment: .leading, spacing: 12) {
                            InputField(placeholder: L10n.t("coach.login.account", session.language),
                                       text: $account)
                            InputField(placeholder: L10n.t("coach.login.password", session.language),
                                       text: $password, secure: true)

                            if let errorText {
                                Text(errorText)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.hermes)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            PrimaryButton(title: loading
                                          ? L10n.t("coach.login.submitting", session.language)
                                          : L10n.t("coach.login.submit", session.language),
                                          enabled: canSubmit) {
                                submit()
                            }
                        }
                    }

                    // 2026-12-15（第 130 轮）：Android `registerHint.setText(coach ? "注册康养师" : …)`。
                    // 第 128 轮 84 页功能判定里，康养师注册是 3 个真实缺口之一。
                    NavigationLink {
                        CoachRegistrationView()
                    } label: {
                        Text("注册康养师账号")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Tokens.purpleDeep)
                    }
                    .accessibilityIdentifier("coach.login.register")

                    // 纯用户账号不走这里；给出明确出口，避免卡在专业端
                    Text(L10n.t("coach.login.switchToUser", session.language))
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(20)
            }
        }
        .navigationTitle(L10n.t("coach.login.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $goWorkbench) {
            CoachWorkbenchView()
        }
    }

    private func submit() {
        errorText = nil
        loading = true
        Task {
            defer { loading = false }
            do {
                try await session.loginAsCoach(account: account, password: password)
                goWorkbench = true
            } catch {
                errorText = APIClient.clean(error.localizedDescription)
            }
        }
    }
}
