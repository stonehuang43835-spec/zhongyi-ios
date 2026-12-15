import SwiftUI

/// 康养师注册 —— 对齐 Android `CoachRegistrationActivity`（366 行）。
///
/// 2026-12-15（第 130 轮）：iOS 此前**完全没有**康养师注册页。
/// 第 128 轮的 84 页功能判定把它标为 3 个真实缺口之一（41 条 Android 文案）。
///
/// ## Android 契约（已核实源码）
///
/// ```
/// POST /api/v1/professional/register
/// { username, email, password, real_name, phone }      // phone 选填
/// ```
///
/// 成功后不直接登录，提示「注册成功后可登录工作台，继续完善擅长领域与认证材料。」
/// （Android 同：注册完返回登录页。）
///
/// 错误映射（Android 原文）：
/// ```
/// 邮箱已注册          → 该邮箱已注册，请直接登录
/// 用户名已存在        → 用户名已被使用，请换一个
/// 邮箱格式            → 邮箱格式不正确，请检查后重试
/// （其它 400/422）     → 注册信息格式有误，请检查后重试
/// 兜底                → 注册失败，请稍后重试
/// ```
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct CoachRegistrationView: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss

    @State private var username = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var realName = ""
    @State private var phone = ""

    @State private var loading = false
    @State private var errorText: String?
    @State private var successText: String?

    private var canSubmit: Bool {
        !loading
            && !username.trimmingCharacters(in: .whitespaces).isEmpty
            && password.count >= 6
            && !confirmPassword.isEmpty
            && !realName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    PageHeader(eyebrow: "COACH SIGN UP",
                               title: "康养师注册",
                               subtitle: "创建账号，加入康养师工作台；用专业与耐心服务用户。")

                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(title: "注册信息")

                            InputField(placeholder: "用户名", text: $username)
                            hint("2–50 个字符")

                            InputField(placeholder: "邮箱", text: $email)
                                .keyboardType(.emailAddress)
                                .textContentType(.username)
                            hint("用于登录康养师工作台")

                            InputField(placeholder: "密码", text: $password, secure: true)
                                .textContentType(.newPassword)
                            hint("至少 6 位")

                            InputField(placeholder: "确认密码", text: $confirmPassword, secure: true)
                            hint("再输入一次密码")

                            InputField(placeholder: "真实姓名", text: $realName)
                            hint("用户看到的康养师姓名")

                            InputField(placeholder: "手机号（选填）", text: $phone)
                                .keyboardType(.phonePad)
                            hint("11 位手机号，便于联系")

                            if let successText {
                                Text(successText)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.green)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            if let errorText {
                                Text(errorText)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.hermes)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            PrimaryButton(title: loading ? "正在注册…" : "注册康养师账号",
                                          enabled: canSubmit) {
                                Task { await submit() }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("注册后使用邮箱登录；认证通过后，用户可以在康养师列表找到你。")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.muted)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("注册成功后可登录工作台，继续完善擅长领域与认证材料。")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.muted)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            dismiss()
                        } label: {
                            Text("已有康养师账号？返回登录")
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.purpleDeep)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("康养师注册")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func hint(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10))
            .foregroundStyle(Tokens.muted)
    }

    // MARK: - 网络

    @MainActor
    private func submit() async {
        errorText = nil
        successText = nil

        let name = username.trimmingCharacters(in: .whitespaces)
        let mail = email.trimmingCharacters(in: .whitespaces)
        let real = realName.trimmingCharacters(in: .whitespaces)
        let tel = phone.trimmingCharacters(in: .whitespaces)

        guard (2...50).contains(name.count) else {
            errorText = "用户名需为 2–50 个字符"
            return
        }
        guard mail.contains("@"), mail.contains(".") else {
            errorText = "请输入正确的邮箱"
            return
        }
        guard password.count >= 6 else {
            errorText = "密码至少 6 位"
            return
        }
        guard password == confirmPassword else {
            errorText = "两次输入的密码不一致"
            return
        }
        guard (2...50).contains(real.count) else {
            errorText = "请填写 2–50 个字符的真实姓名"
            return
        }
        if !tel.isEmpty {
            guard tel.count == 11, tel.allSatisfy({ $0.isNumber }) else {
                errorText = "请输入正确的 11 位手机号"
                return
            }
        }

        loading = true
        defer { loading = false }

        var body: [String: Any] = [
            "username": name,
            "email": mail,
            "password": password,
            "real_name": real,
        ]
        if !tel.isEmpty { body["phone"] = tel }

        do {
            _ = try await APIClient.payload(
                "/api/v1/professional/register",
                method: "POST",
                body: body,
                language: session.language)
            successText = "注册成功后可登录工作台，继续完善擅长领域与认证材料。"
        } catch {
            errorText = Self.friendlyError(error.localizedDescription)
        }
    }

    /// 把后端错误映射成 Android 同款中文（Android `submit` 的分支）。
    private static func friendlyError(_ raw: String) -> String {
        let text = APIClient.clean(raw)
        if text.contains("邮箱已注册") || text.contains("邮箱已存在")
            || text.lowercased().contains("email") && text.contains("已") {
            return "该邮箱已注册，请直接登录"
        }
        if text.contains("用户名已存在") || text.contains("用户名已被使用") {
            return "用户名已被使用，请换一个"
        }
        if text.contains("邮箱格式") || text.lowercased().contains("invalid email") {
            return "邮箱格式不正确，请检查后重试"
        }
        if text.contains("400") || text.contains("422") || text.contains("格式") {
            return "注册信息格式有误，请检查后重试"
        }
        if text.isEmpty {
            return "注册失败，请稍后重试"
        }
        return text
    }
}
