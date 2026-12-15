import SwiftUI

/// 对照 Android 注册页：`CREATE YOUR CARE SPACE` + 引导文案 + 五字段表单（用户名/手机号/邮箱/密码/确认密码）
/// + 创建方式（个人/家庭）+ 「注册并完善资料」+ 返回登录。
struct RegisterView: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss

    @State private var username = ""
    @State private var phone = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var loading = false
    @State private var errorText: String?
    @State private var showPassword = false
    @State private var showConfirm = false
    @State private var accountType = "personal"
    /// 2026-12-15（第 108 轮）：推荐码（对齐 Android EXTRA_REFERRAL_CODE）
    @State private var referralCode = ""

    // 2026-12-15（第 132 轮）：补齐 Android RegisterActivity 的邀请码与家庭字段。
    // 改前 iOS 完全不发 creation_mode，选「家庭」后端也不会建家庭。
    @State private var inviteCode = ""
    @State private var familyName = ""
    @State private var familySize = "3"
    /// 邀请码校验结果（family / 其它）
    @State private var inviteType = ""
    @State private var inviteFamilyName = ""
    @State private var validatingInvite = false

    private var canSubmit: Bool {
        username.count >= 1 && phone.count >= 6 && password.count >= 6
            && password == confirmPassword && !loading
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    formCard
                    footer
                }
                .padding(20)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("注册")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("CREATE YOUR CARE SPACE")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Tokens.purple)
            Text("给自己，\n一个被记住的空间。")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tokens.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("注册后完善资料，即可开启 7 天陪伴体验。")
                .font(.system(size: 13))
                .foregroundStyle(Tokens.sub)
        }
    }

    private var formCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 12) {
                InputField(placeholder: "用户名（允许重名）", text: $username)
                InputField(placeholder: "手机号（唯一登录账号）", text: $phone)
                InputField(placeholder: "邮箱（可选）", text: $email)
                    InputField(placeholder: "推荐码（可选）", text: $referralCode)
                    if !referralCode.trimmingCharacters(in: .whitespaces).isEmpty {
                        Text("已识别推荐码 "
                             + referralCode.trimmingCharacters(in: .whitespaces).uppercased()
                             + "：注册成功可得 7 天试用；邀请人获得 10 积分")
                            .font(.system(size: 10))
                            .foregroundStyle(Tokens.green)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                passwordField($password, show: $showPassword, placeholder: "密码（至少 6 位）")
                passwordField($confirmPassword, show: $showConfirm, placeholder: "确认密码")
                if !confirmPassword.isEmpty && password != confirmPassword {
                    Text("两次输入的密码不一致")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.hermes)
                }
                Text("创建方式")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                SegmentPills(items: [("personal", "个人"), ("family", "家庭")], selection: $accountType)

                InputField(placeholder: "家庭邀请码（可选）", text: $inviteCode)
                    .textInputAutocapitalization(.characters)
                    .onChange(of: inviteCode) { _ in
                        Task { await validateInvite() }
                    }
                if !inviteType.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("已识别邀请码 " + inviteCode.trimmingCharacters(in: .whitespaces).uppercased())
                            .font(.system(size: 10))
                            .foregroundStyle(Tokens.green)
                        if inviteType == "family" {
                            Text("将加入家庭："
                                 + (inviteFamilyName.isEmpty ? "我的家庭" : inviteFamilyName))
                                .font(.system(size: 10))
                                .foregroundStyle(Tokens.green)
                            Text("邀请码有效：注册后直接生效，无需审核")
                                .font(.system(size: 10))
                                .foregroundStyle(Tokens.muted)
                            Text("仅能以家庭成员身份加入，注册后等待家庭创建者审核，不可选择个人用户")
                                .font(.system(size: 10))
                                .foregroundStyle(Tokens.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                if accountType == "family" {
                    InputField(placeholder: "家庭名称", text: $familyName)
                    InputField(placeholder: "家庭人数（2–20）", text: $familySize)
                        .keyboardType(.numberPad)
                }
                if let errorText { Banner(text: errorText) }
                PrimaryButton(title: loading ? "注册中…" : "注册并完善资料", enabled: canSubmit) {
                    submit()
                }
            }
        }
    }

    private func passwordField(_ text: Binding<String>, show: Binding<Bool>, placeholder: String) -> some View {
        HStack(spacing: 8) {
            Group {
                if show.wrappedValue {
                    TextField(placeholder, text: text)
                } else {
                    SecureField(placeholder, text: text)
                }
            }
            Button {
                show.wrappedValue.toggle()
            } label: {
                Image(systemName: show.wrappedValue ? "eye.slash" : "eye")
                    .font(.system(size: 15))
                    .foregroundStyle(Tokens.sub)
            }
        }
        .padding(12)
        .background(Tokens.background)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                dismiss()
            } label: {
                Text("已有账号？返回登录")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Tokens.purple)
            }
            .buttonStyle(.plain)
            Text("注册即表示同意《用户协议》与《隐私政策》；健康数据默认仅本人可见，可随时撤回授权。")
                .font(.system(size: 11))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 校验家庭邀请码（Android `GET /api/v1/invites/validate?code=`）。
    @MainActor
    private func validateInvite() async {
        let code = inviteCode.trimmingCharacters(in: .whitespaces).uppercased()
        guard !code.isEmpty else {
            inviteType = ""
            inviteFamilyName = ""
            return
        }
        validatingInvite = true
        defer { validatingInvite = false }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/invites/validate?code=" + code,
                token: session.token,
                language: session.language)
            let data = APIClient.dict(payload)
            inviteType = data.str("invite_type") ?? ""
            inviteFamilyName = data.str("family_name") ?? ""
        } catch {
            inviteType = ""
            inviteFamilyName = ""
        }
    }

    private func submit() {
        let size = Int(familySize) ?? 0
        if accountType == "family" && (size < 2 || size > 20) {
            errorText = "家庭人数需为 2–20 人"
            return
        }
        submitInner()
    }

    private func submitInner() {
        errorText = nil
        loading = true
        Task {
            defer { loading = false }
            do {
                var body: [String: Any] = [
                    "username": username,
                    "phone": phone,
                    "password": password,
                    "role": "patient"
                ]
                if !email.trimmingCharacters(in: .whitespaces).isEmpty {
                    body["email"] = email
                }
                // 对齐 Android：有推荐码时提交 referral_code
                let referral = referralCode.trimmingCharacters(in: .whitespaces).uppercased()
                if !referral.isEmpty { body["referral_code"] = referral }
                // 2026-12-15（第 132 轮）：对齐 Android `RegisterActivity` 行 179-185
                let invite = inviteCode.trimmingCharacters(in: .whitespaces).uppercased()
                if !invite.isEmpty { body["invite_code"] = invite }
                let familyMode = (accountType == "family") || (inviteType == "family")
                body["creation_mode"] = familyMode ? "family" : "personal"
                if familyMode {
                    let size = Int(familySize) ?? 3
                    body["family_name"] = familyName.isEmpty ? "我的家庭" : familyName
                    body["family_size"] = size
                }
                _ = try await APIClient.payload(
                    "/api/v1/users/register",
                    method: "POST",
                    body: body,
                    language: session.language
                )
                // 2026-12-15（第 140 轮）：对齐 Android
                // `if (familyInvite) new SessionStore(this).setFamilyApprovalPending(true);`
                // 只有「用家庭邀请码加入别人家庭」才需要审核；
                // 自己创建家庭（accountType == "family" 且无邀请码）不需要。
                if inviteType == "family" {
                    session.setFamilyApprovalPending(true)
                }
                try await session.login(phone: phone, password: password)
                dismiss()
            } catch {
                errorText = error.localizedDescription
            }
        }
    }
}
