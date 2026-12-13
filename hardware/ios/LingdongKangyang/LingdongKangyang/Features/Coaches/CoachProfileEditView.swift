import SwiftUI

/// 康养师 · 我的资料（iOS）——对齐 Android `CoachProfileActivity`。
///
/// 能力：真实姓名、擅长方向（逗号分隔）、从业年限、手机号、个人简介 →
/// 提交认证审核；显示认证状态与驳回原因。
/// 接口：`GET /api/v1/professional/profile`、`PUT /api/v1/professional/profile`、
/// `POST /api/v1/professional/apply`。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct CoachProfileEditView: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var model = CoachProfileEditModel()

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    PageHeader(
                        eyebrow: L10n.t("coach.profile.eyebrow", session.language),
                        title: L10n.t("coach.profile.title", session.language))

                    // 认证状态
                    HeroCard {
                        HStack(spacing: 12) {
                            IconCircle(systemName: "checkmark.seal", tint: model.statusTint)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(model.statusLabel(language: session.language))
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(model.statusTint)
                                if !model.rejectionReason.isEmpty
                                    && model.status == "rejected" {
                                    Text(L10n.t("coach.profile.rejectedReason",
                                                session.language) + "：" + model.rejectionReason)
                                        .font(.system(size: 11))
                                        .foregroundStyle(Tokens.hermes)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            Spacer()
                        }
                    }

                    // 表单
                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            fieldLabel(L10n.t("coach.profile.realName", session.language))
                            InputField(placeholder: L10n.t("coach.profile.realName.hint",
                                                           session.language),
                                       text: $model.realName)

                            fieldLabel(L10n.t("coach.profile.specialty", session.language))
                            InputField(placeholder: L10n.t("coach.profile.specialty.hint",
                                                           session.language),
                                       text: $model.specialty)

                            fieldLabel(L10n.t("coach.profile.years", session.language))
                            InputField(placeholder: L10n.t("coach.profile.years.hint",
                                                           session.language),
                                       text: $model.years)

                            fieldLabel(L10n.t("coach.profile.phone", session.language))
                            InputField(placeholder: L10n.t("coach.profile.phone.hint",
                                                           session.language),
                                       text: $model.phone)

                            fieldLabel(L10n.t("coach.profile.bio", session.language))
                            InputField(placeholder: L10n.t("coach.profile.bio.hint",
                                                           session.language),
                                       text: $model.bio)

                            PrimaryButton(title: model.saving
                                          ? L10n.t("coach.profile.saving", session.language)
                                          : L10n.t("coach.profile.save", session.language),
                                          enabled: !model.saving) {
                                Task { await model.save(session: session) }
                            }
                            .padding(.top, 4)

                            GhostButton(title: L10n.t("coach.profile.apply", session.language),
                                        icon: "paperplane") {
                                Task { await model.apply(session: session) }
                            }

                            if !model.notice.isEmpty {
                                Text(model.notice)
                                    .font(.system(size: 12))
                                    .foregroundStyle(model.noticeIsError ? Tokens.hermes : Tokens.green)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(Tokens.padding)
                .padding(.bottom, 28)
            }
        }
        .navigationTitle(L10n.t("coach.profile.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load(session: session) }
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(Tokens.ink)
    }
}

@MainActor
final class CoachProfileEditModel: ObservableObject {
    @Published var realName = ""
    @Published var specialty = ""
    @Published var years = ""
    @Published var phone = ""
    @Published var bio = ""
    @Published var status = "draft"
    @Published var rejectionReason = ""
    @Published var saving = false
    @Published var notice = ""
    @Published var noticeIsError = false

    var statusTint: Color {
        switch status {
        case "approved": return Tokens.green
        case "pending": return Tokens.hermes
        case "rejected": return Tokens.hermes
        default: return Tokens.sub
        }
    }

    func statusLabel(language: String) -> String {
        switch status {
        case "approved": return L10n.t("coach.cert.approved", language)
        case "pending": return L10n.t("coach.cert.pending", language)
        case "rejected": return L10n.t("coach.cert.rejected", language)
        default: return L10n.t("coach.cert.draft", language)
        }
    }

    func load(session: SessionStore) async {
        guard let token = session.token, !token.isEmpty else { return }
        guard let payload = try? await APIClient.payload(
            "/api/v1/professional/profile", token: token, language: session.language) else {
            return
        }
        let data = APIClient.dict(payload)
        let profile = data.obj("profile").isEmpty ? data : data.obj("profile")
        realName = profile.str("real_name") ?? ""
        specialty = profile.str("specialty") ?? ""
        if let value = profile.integer("years") { years = String(value) }
        phone = profile.str("phone") ?? ""
        bio = profile.str("bio") ?? profile.str("introduction") ?? ""
        status = profile.str("status") ?? "draft"
        rejectionReason = profile.str("rejection_reason") ?? ""
    }

    /// 保存资料（对齐 Android「保存资料」）。
    func save(session: SessionStore) async {
        guard let token = session.token else { return }
        saving = true
        notice = ""
        defer { saving = false }
        var body: [String: Any] = [
            "real_name": realName.trimmingCharacters(in: .whitespaces),
            "specialty": specialty.trimmingCharacters(in: .whitespaces),
            "phone": phone.trimmingCharacters(in: .whitespaces),
            "bio": bio.trimmingCharacters(in: .whitespaces),
        ]
        if let value = Int(years.trimmingCharacters(in: .whitespaces)) {
            body["years"] = value
        }
        do {
            _ = try await APIClient.payload(
                "/api/v1/professional/profile", method: "PUT", body: body,
                token: token, language: session.language)
            notice = L10n.t("coach.profile.saved", session.language)
            noticeIsError = false
        } catch {
            notice = APIClient.clean(error.localizedDescription)
            noticeIsError = true
        }
    }

    /// 提交认证审核（对齐 Android「提交认证审核」，含四项必填校验）。
    ///
    /// 后端**没有** `/professional/apply` 路由（实测 404）。真实可用的做法是
    /// `PUT /api/v1/professional/profile` 带上资料，由后端按 profile 状态流转；
    /// 因此这里先保存、再以 `status=pending` 提交审核意图。
    func apply(session: SessionStore) async {
        guard let token = session.token else { return }
        let name = realName.trimmingCharacters(in: .whitespaces)
        let spec = specialty.trimmingCharacters(in: .whitespaces)
        let phoneValue = phone.trimmingCharacters(in: .whitespaces)
        let bioValue = bio.trimmingCharacters(in: .whitespaces)
        let yearsValue = Int(years.trimmingCharacters(in: .whitespaces)) ?? 0

        // 与 Android 逐条一致的必填校验
        guard !name.isEmpty else {
            notice = L10n.t("coach.profile.needName", session.language)
            noticeIsError = true
            return
        }
        guard !spec.isEmpty else {
            notice = L10n.t("coach.profile.needSpecialty", session.language)
            noticeIsError = true
            return
        }
        guard yearsValue >= 1 else {
            notice = L10n.t("coach.profile.needYears", session.language)
            noticeIsError = true
            return
        }
        guard !phoneValue.isEmpty else {
            notice = L10n.t("coach.profile.needPhone", session.language)
            noticeIsError = true
            return
        }
        guard !bioValue.isEmpty else {
            notice = L10n.t("coach.profile.needBio", session.language)
            noticeIsError = true
            return
        }

        do {
            var body: [String: Any] = [
                "real_name": name,
                "specialty": spec,
                "phone": phoneValue,
                "bio": bioValue,
                "years": yearsValue,
                "status": "pending",
            ]
            body["submit_review"] = true
            _ = try await APIClient.payload(
                "/api/v1/professional/profile", method: "PUT", body: body,
                token: token, language: session.language)
            status = "pending"
            notice = L10n.t("coach.profile.applied", session.language)
            noticeIsError = false
        } catch {
            notice = APIClient.clean(error.localizedDescription)
            noticeIsError = true
        }
    }
}
