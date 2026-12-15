import SwiftUI

struct JoinFamilyView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var code = ""
    @State private var info: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?
    @State private var message: String?
    /// 2026-12-15（第 107 轮）：对齐 Android JoinFamilyActivity 的加入表单。
    /// 后端 redeem 需要 display_name（必填）；iOS 原来不发任何字段。
    @State private var displayName = ""
    @State private var birthDate = ""
    @State private var phone = ""
    @State private var relation = "other"
    @State private var gender = "unknown"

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
                                PrimaryButton(title: loading ? JoinCopy.submitting : JoinCopy.join,
                                          enabled: !loading && !info.isEmpty) {
                                    Task { await redeem() }
                                }
                            }
                            if let familyName = info.str("family_name") ?? info.str("name"), !familyName.isEmpty {
                                Text("家庭：\(familyName)")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.purple)
                            }
                            // 2026-12-15（第 107 轮）：加入表单（对齐 Android）
                            if !info.isEmpty {
                                Divider().opacity(0.3)
                                InputField(placeholder: JoinCopy.nameRequired, text: $displayName)
                                InputField(placeholder: JoinCopy.birthOptional, text: $birthDate)
                                InputField(placeholder: JoinCopy.phoneOptional, text: $phone)
                                Text(JoinCopy.relationTitle)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                                Picker(JoinCopy.relationTitle, selection: $relation) {
                                    ForEach(JoinCopy.relationOptions, id: \.0) { item in
                                        Text(item.1).tag(item.0)
                                    }
                                }
                                .pickerStyle(.segmented)
                                Text(JoinCopy.relationHint)
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.muted)
                                    .fixedSize(horizontal: false, vertical: true)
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
        let name = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            errorText = JoinCopy.needName
            return
        }
        loading = true
        defer { loading = false }
        do {
            _ = try await APIClient.payload(
                "/api/v1/invites/\(value)/redeem",
                method: "POST",
                body: redeemPayload(name: name),
                token: session.token,
                language: session.language
            )
            await session.refreshMember()
            message = JoinCopy.submitted
        } catch {
            errorText = error.localizedDescription
        }
    }

    /// 对齐 Android 的 redeem payload。
    private func redeemPayload(name: String) -> [String: Any] {
        var body: [String: Any] = [
            "display_name": name,
            "relation": relation,
            "gender": gender,
        ]
        let birth = birthDate.trimmingCharacters(in: .whitespacesAndNewlines)
        if !birth.isEmpty { body["birth_date"] = birth }
        let tel = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        if !tel.isEmpty { body["phone"] = tel }
        return body
    }
}

// MARK: - 加入家庭文案（对齐 Android `JoinFamilyActivity`）

enum JoinCopy {
    static let eyebrow = "FAMILY INVITE"
    static let nameRequired = "姓名（必填）"
    static let birthOptional = "生日（可选，如 1990-01-01）"
    static let phoneOptional = "手机号（可选）"
    static let relationTitle = "与邀请家庭的关系"
    static let relationHint = "审核通过后你会收到通知，并自动出现在家庭档案中。"
    static let submitting = "正在提交申请…"
    static let submitted = "申请已提交"
    static let needName = "请填写姓名"
    static let join = "加入"
    static let validationFailed = "邀请码无效或已过期"
    static let readingInvite = "正在读取邀请信息…"

    /// (值, 中文标签)，顺序与 Android 一致。
    static let relationOptions: [(String, String)] = [
        ("self", "本人"),
        ("spouse", "配偶"),
        ("child", "子女"),
        ("parent", "父母"),
        ("other", "其他"),
    ]
}
