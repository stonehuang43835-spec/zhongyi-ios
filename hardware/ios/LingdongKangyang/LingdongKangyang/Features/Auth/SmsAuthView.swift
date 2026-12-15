import SwiftUI

/// 短信验证码认证 —— 对齐 Android `SmsAuthActivity`（487 行）。
///
/// 2026-12-15（第 129 轮）：iOS 此前**完全没有**短信验证码登录。
/// 第 128 轮的 84 页功能判定把它标为 3 个真实缺口之一。
///
/// ## Android 原始接口（已核实源码）
///
/// ```
/// POST /api/v1/users/sms/send      { phone, purpose }
/// POST /api/v1/users/sms/login     { phone, code }
/// POST /api/v1/users/sms/register  { phone, code, password }
/// POST /api/v1/users/sms/reset     { phone, code, new_password }
/// ```
///
/// `purpose` 取值：`login` / `register` / `reset_password`（见 Android `purpose()`）。
///
/// 响应：`data.access_token` / `data.refresh_token` / `data.user_id` / `data.email`
/// （短信账号的 email 形如 `<phone>@phone.local`，展示用手机号）。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct SmsAuthView: View {
    enum Mode: String, CaseIterable {
        case login
        case register
        case reset

        var purpose: String {
            switch self {
            case .register: return "register"
            case .reset: return "reset_password"
            case .login: return "login"
            }
        }

        var title: String {
            switch self {
            case .login: return "验证码登录"
            case .register: return "手机号注册"
            case .reset: return "找回密码"
            }
        }

        var subtitle: String {
            switch self {
            case .login: return "不记密码也没关系，用手机验证码直接登录。"
            case .register: return "输入手机号获取验证码，验证后即完成注册。"
            case .reset: return "验证手机号后可以设置新密码。"
            }
        }

        var submitTitle: String {
            switch self {
            case .login: return "登录"
            case .register: return "注册"
            case .reset: return "重置密码"
            }
        }
    }

    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss

    @State private var mode: Mode = .login
    @State private var phone = ""
    @State private var code = ""
    @State private var password = ""
    @State private var errorText: String?
    @State private var infoText: String?
    @State private var sending = false
    @State private var submitting = false
    @State private var countdown = 0

    private var canSubmit: Bool {
        !submitting && !sending && phone.count == 11 && code.count == 6
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "SMS SIGN IN",
                               title: mode.title,
                               subtitle: mode.subtitle)

                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            TextField("手机号", text: $phone)
                                .keyboardType(.phonePad)
                                .textContentType(.telephoneNumber)
                                .padding(12)
                                .background(Tokens.background)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            Text("11 位手机号")
                                .font(.system(size: 10))
                                .foregroundStyle(Tokens.muted)

                            HStack(spacing: 8) {
                                TextField("验证码", text: $code)
                                    .keyboardType(.numberPad)
                                    .textContentType(.oneTimeCode)
                                Button {
                                    Task { await sendCode() }
                                } label: {
                                    Text(sendButtonTitle)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(canSend ? Tokens.purpleDeep : Tokens.muted)
                                }
                                .buttonStyle(.plain)
                                .disabled(!canSend)
                            }
                            .padding(12)
                            .background(Tokens.background)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            Text("6 位数字")
                                .font(.system(size: 10))
                                .foregroundStyle(Tokens.muted)

                            if mode != .login {
                                Group {
                                    if mode == .reset {
                                        TextField("新密码", text: $password)
                                    } else {
                                        TextField("设置密码（可选）", text: $password)
                                    }
                                }
                                .textContentType(.newPassword)
                                .padding(12)
                                .background(Tokens.background)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                Text("至少 6 位")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.muted)
                            }

                            if let infoText {
                                Text(infoText)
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

                            PrimaryButton(title: submitting ? "处理中…" : mode.submitTitle,
                                          enabled: canSubmit) {
                                Task { await submit() }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        modeSwitch("已有账号？用验证码登录 ›", to: .login)
                        modeSwitch("没有账号？立即注册 ›", to: .register)
                        modeSwitch("忘记密码？", to: .reset)
                    }
                    .padding(.top, 2)
                }
                .padding(16)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private var canSend: Bool {
        !sending && countdown == 0 && phone.count == 11
    }

    private var sendButtonTitle: String {
        if sending { return "发送中…" }
        if countdown > 0 { return "\(countdown) 秒后重发" }
        return "获取验证码"
    }

    @ViewBuilder
    private func modeSwitch(_ title: String, to target: Mode) -> some View {
        if mode != target {
            Button {
                mode = target
                code = ""
                password = ""
                errorText = nil
                infoText = nil
            } label: {
                Text(title)
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.purpleDeep)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 网络

    @MainActor
    private func sendCode() async {
        guard phone.count == 11 else {
            errorText = "请输入 11 位手机号"
            return
        }
        sending = true
        defer { sending = false }
        do {
            _ = try await APIClient.payload(
                "/api/v1/users/sms/send",
                method: "POST",
                body: ["phone": phone, "purpose": mode.purpose],
                language: session.language)
            errorText = nil
            infoText = "验证码已发送，请查收短信。"
            startCountdown()
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func startCountdown() {
        countdown = 60
        Task {
            while countdown > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                countdown -= 1
            }
        }
    }

    @MainActor
    private func submit() async {
        guard phone.count == 11 else {
            errorText = "请输入 11 位手机号"
            return
        }
        guard code.count == 6 else {
            errorText = "请输入收到的验证码"
            return
        }
        if mode == .reset && password.count < 6 {
            errorText = "新密码至少 6 位"
            return
        }
        submitting = true
        defer { submitting = false }
        do {
            switch mode {
            case .login:
                let payload = try await APIClient.payload(
                    "/api/v1/users/sms/login",
                    method: "POST",
                    body: ["phone": phone, "code": code],
                    language: session.language)
                let data = APIClient.dict(payload)
                guard let access = data.str("access_token"), !access.isEmpty else {
                    throw APIClient.Failure.payload(
                        data.str("message") ?? "登录返回异常，请重试")
                }
                try await session.adoptToken(access)
                errorText = nil
                infoText = "登录成功"
                dismiss()
            case .register:
                var body: [String: Any] = ["phone": phone, "code": code]
                if password.count >= 6 { body["password"] = password }
                _ = try await APIClient.payload(
                    "/api/v1/users/sms/register",
                    method: "POST",
                    body: body,
                    language: session.language)
                errorText = nil
                infoText = "注册成功，请登录"
                mode = .login
                code = ""
                password = ""
            case .reset:
                _ = try await APIClient.payload(
                    "/api/v1/users/sms/reset",
                    method: "POST",
                    body: ["phone": phone, "code": code, "new_password": password],
                    language: session.language)
                errorText = nil
                infoText = "密码已重置，请用新密码登录"
                mode = .login
                code = ""
                password = ""
            }
        } catch {
            errorText = error.localizedDescription
        }
    }
}
