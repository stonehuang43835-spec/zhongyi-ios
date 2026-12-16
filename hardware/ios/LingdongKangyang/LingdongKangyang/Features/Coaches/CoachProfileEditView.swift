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

                    // 2026-12-15：补 Android 的提交说明与提醒（原来完全没有）
                    HeroCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("提交后资料进入认证审核；审核通过后，用户可在康养师列表看到你。")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("改了不生效")
                                .font(.system(size: 10))
                                .foregroundStyle(Tokens.hermes)
                        }
                    }

                    // 表单
                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            // 2026-12-15（第 153 轮）：对齐 Android `onlineSwitch`。
                            // 放在表单最前面，避免切断「标签 + 输入框」的配对。
                            Toggle("在线接单（用户可在康养师列表看到你在线）", isOn: $model.isOnline)
                                .font(.system(size: 12))
                                .tint(Tokens.purple)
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

                            // 2026-12-14 逐页元素比对补漏：
                            // Android `CoachProfileActivity` 有 **9 个**字段，
                            // iOS 原实现只有 5 个，缺 city / experience / awards / cases。
                            // 后三者是「每行一条、字段用 | 分隔」的结构化多行输入
                            // （Android 用 joinExperience/joinAwards/joinCases 序列化）。
                            fieldLabel(L10n.t("coach.profile.city", session.language))
                            InputField(placeholder: L10n.t("coach.profile.city.hint",
                                                           session.language),
                                       text: $model.city)

                            // 注意：Android 的 `field(parent, label, hint, multiline)`
                            // 把 hint 放在输入框 placeholder 里，标签只有标题。
                            // 因此这里同样只用 fieldLabel(标题)，hint 交给 InputField。
                            fieldLabel(L10n.t("coach.profile.experience", session.language))
                            InputField(placeholder: L10n.t("coach.profile.experience.hint",
                                                           session.language),
                                       text: $model.experience)

                            fieldLabel(L10n.t("coach.profile.awards", session.language))
                            InputField(placeholder: L10n.t("coach.profile.awards.hint",
                                                           session.language),
                                       text: $model.awards)

                            fieldLabel(L10n.t("coach.profile.cases", session.language))
                            InputField(placeholder: L10n.t("coach.profile.cases.hint",
                                                           session.language),
                                       text: $model.cases)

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
    // 2026-12-14 补齐 Android `CoachProfileActivity` 的另外 4 个字段
    @Published var city = ""
    /// 从业经历：每行一条，`机构|职位|开始|结束|说明`（对齐 Android `joinExperience`）
    @Published var experience = ""
    /// 荣誉：每行一条，`名称|机构|年份|说明`（对齐 Android `joinAwards`）
    @Published var awards = ""
    /// 服务案例：每行一条，`标题|摘要|结果`（对齐 Android `joinCases`）
    @Published var cases = ""
    // 2026-12-15（第 153 轮）：后端 `upsert_profile` 是逐字段 setattr，
    // 且 payload 里 certifications 默认 []。不传就会把已提交的认证清空。
    /// 已提交的认证材料（不做编辑，原样透传，对齐 Android）
    @Published var certifications: [Any] = []
    /// 在线接单状态（对齐 Android `onlineSwitch`）
    @Published var isOnline = false
    // 2026-12-15（第 154 轮）：后端 setattr 名单里还有这两个字段，
    // 漏传会清空康养师头像、重置性别。
    @Published var avatarURL = ""
    @Published var gender = ""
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
        // 2026-12-14：字段名必须对齐后端 `serialize_profile`
        // （`specialties` 是数组、`years_experience`、`introduction`），
        // 原来读 `specialty`/`years`/`bio` 永远读不到值。
        realName = profile.str("real_name") ?? ""
        // 后端 `specialties` 是 [String]，用 「，」拼回单行文本供编辑
        let specArray = (profile["specialties"] as? [String]) ?? []
        specialty = specArray.joined(separator: "，")
        if let value = profile.integer("years_experience") { years = String(value) }
        phone = profile.str("phone") ?? ""
        city = profile.str("city") ?? ""
        bio = profile.str("introduction") ?? ""
        experience = Self.joinRows(profile.listOfDicts("experience"),
                                   keys: ["org", "title", "start", "end", "description"])
        awards = Self.joinRows(profile.listOfDicts("awards"),
                               keys: ["name", "org", "year", "description"])
        cases = Self.joinRows(profile.listOfDicts("cases"),
                              keys: ["title", "summary", "outcome"])
        status = profile.str("status") ?? "draft"
        rejectionReason = profile.str("rejection_reason") ?? ""
        // 2026-12-15（第 153 轮）：回填认证与在线状态，避免保存时被清空/重置
        certifications = (profile["certifications"] as? [Any]) ?? []
        isOnline = profile.flag("is_online")
        avatarURL = profile.str("avatar_url") ?? ""
        gender = profile.str("gender") ?? ""
    }

    /// 把结构化数组还原成「每行一条、| 分隔」的多行文本（对齐 Android `joinLine`）。
    static func joinRows(_ items: [[String: Any]], keys: [String]) -> String {
        items.map { item in
            keys.map { item.str($0) ?? "" }.joined(separator: "|")
        }.joined(separator: "\n")
    }

    /// 把多行文本解析回结构化数组（对齐 Android `parseExperience/Awards/Cases`）。
    ///
    /// <p>每行按 `|` 切分；空行跳过；不足的字段补空串。</p>
    static func parseRows(_ text: String, keys: [String]) -> [[String: Any]] {
        text.split(whereSeparator: { $0 == "\n" }).compactMap { rawLine in
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { return nil }
            let parts = line.split(separator: "|", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }
            var dict: [String: Any] = [:]
            for (i, key) in keys.enumerated() {
                dict[key] = i < parts.count ? parts[i] : ""
            }
            return dict
        }
    }

    /// 保存资料（对齐 Android「保存资料」）。
    func save(session: SessionStore) async {
        guard let token = session.token else { return }
        // 2026-12-15：补 Android `validateForSave` 的本地校验（逐字对齐 11 条文案）。
        // 原实现直接 PUT，非法数据要等服务端报错；Android 是本地先拦。
        if let msg = validateForSave() {
            notice = msg
            noticeIsError = true
            return
        }
        saving = true
        notice = ""
        defer { saving = false }
        // 字段名必须与后端 `CoachProfilePayload`（coach_service.py）逐字一致：
        // `years_experience` / `specialties`（数组）/ `introduction`。
        // 之前写成 years / specialty / bio 全部会被 pydantic 当未知字段忽略，
        // 表现为「保存成功但资料没变」。
        do {
            _ = try await APIClient.payload(
                "/api/v1/professional/profile", method: "PUT",
                body: Self.profileBody(model: self),
                token: token, language: session.language)
            notice = L10n.t("coach.profile.saved", session.language)
            noticeIsError = false
        } catch {
            notice = APIClient.clean(error.localizedDescription)
            noticeIsError = true
        }
    }

    /// 保存前校验（逐字对齐 Android `validateForSave`）。
    /// 返回 nil 表示通过，否则返回提示文案。
    func validateForSave() -> String? {
        let name = realName.trimmingCharacters(in: .whitespaces)
        if name.count < 2 { return "请填写康养师姓名（至少 2 个字符）" }
        if name.count > 50 { return "姓名不能超过 50 个字符" }
        let phoneTrimmed = phone.trimmingCharacters(in: .whitespaces)
        if !phoneTrimmed.isEmpty {
            let digits = phoneTrimmed.filter { $0.isNumber }
            if digits.count != 11 { return "手机号格式不正确，请填写 11 位手机号" }
        }
        let yearsTrimmed = years.trimmingCharacters(in: .whitespaces)
        if !yearsTrimmed.isEmpty {
            guard let y = Int(yearsTrimmed) else { return "从业年限需填写整数" }
            if y < 0 || y > 80 { return "从业年限需为 0–80 之间的整数" }
        }
        return nil
    }

    /// 提交认证前校验（逐字对齐 Android `validateForSubmit`，比 save 更严格）。
    func validateForSubmit() -> String? {
        if let base = validateForSave() { return base }
        if phone.trimmingCharacters(in: .whitespaces).isEmpty { return "提交认证前请填写手机号" }
        let yearsTrimmed = years.trimmingCharacters(in: .whitespaces)
        if yearsTrimmed.isEmpty || (Int(yearsTrimmed) ?? 0) < 1 {
            return "提交认证前请填写从业年限（至少 1 年）"
        }
        if specialty.trimmingCharacters(in: .whitespaces).isEmpty {
            return "提交认证前请填写擅长领域"
        }
        if bio.trimmingCharacters(in: .whitespaces).isEmpty {
            return "提交认证前请填写个人简介"
        }
        // 三类认证材料：至少各一条（过滤空白行）
        func nonEmptyLines(_ text: String) -> Int {
            text.split(separator: "\n").filter {
                !$0.trimmingCharacters(in: .whitespaces).isEmpty
            }.count
        }
        if nonEmptyLines(experience) == 0 { return "提交认证前请至少填写一条从业经历" }
        if nonEmptyLines(awards) == 0 { return "提交认证前请至少填写一条荣誉" }
        if nonEmptyLines(cases) == 0 { return "提交认证前请至少填写一个服务案例" }
        return nil
    }

    /// 组装 `PUT /professional/profile` 的 body（字段名对齐后端 `CoachProfilePayload`）。
    ///
    /// <p>**不传 `status`** —— 后端注释明确「status 由 submit 控制，前端不可直接改」，
    /// 提交审核必须走 `POST /professional/profile/submit`。</p>
    static func profileBody(model: CoachProfileEditModel) -> [String: Any] {
        let specialties = model.specialty
            .split(whereSeparator: { $0 == "," || $0 == "，" || $0 == "、" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return [
            "real_name": model.realName.trimmingCharacters(in: .whitespaces),
            "specialties": specialties,
            "phone": model.phone.trimmingCharacters(in: .whitespaces),
            "city": model.city.trimmingCharacters(in: .whitespaces),
            "introduction": model.bio.trimmingCharacters(in: .whitespaces),
            "years_experience": Int(model.years.trimmingCharacters(in: .whitespaces)) ?? 0,
            // 三个结构化字段：按行解析成对象数组（对齐 Android parseExperience/Awards/Cases）
            "experience": parseRows(model.experience,
                                    keys: ["org", "title", "start", "end", "description"]),
            "awards": parseRows(model.awards,
                                keys: ["name", "org", "year", "description"]),
            "cases": parseRows(model.cases,
                               keys: ["title", "summary", "outcome"]),
            // 2026-12-15（第 153 轮）：必须原样带上，否则后端 setattr 会清空认证、重置在线状态
            "certifications": model.certifications,
            "is_online": model.isOnline,
            // 同上：头像与性别也在后端 setattr 名单里，必须透传
            "avatar_url": model.avatarURL.isEmpty ? NSNull() : model.avatarURL,
            "gender": model.gender.isEmpty ? NSNull() : model.gender,
        ]
    }

    /// 提交认证审核（对齐 Android「提交认证审核」，含五项必填校验）。
    ///
    /// 后端真实契约（`coach_controller.py`）：
    /// ① `PUT  /api/v1/professional/profile`        保存资料
    /// ② `POST /api/v1/professional/profile/submit` 提交审核
    ///
    /// 注意：**没有** `/professional/apply` 路由；也不能在 PUT 里带 `status`
    /// （后端 `CoachProfilePayload` 的注释明确「status 由 submit 控制，前端不可直接改」）。
    func apply(session: SessionStore) async {
        guard let token = session.token else { return }

        // 2026-12-15：统一走 `validateForSubmit()`，逐字对齐 Android `validateForSubmit`
        // 的 11 条文案。原实现只有 5 个 guard 且措辞不同，还漏了三类认证材料。
        if let msg = validateForSubmit() {
            notice = msg
            noticeIsError = true
            return
        }
        let name = realName.trimmingCharacters(in: .whitespaces)
        let spec = specialty.trimmingCharacters(in: .whitespaces)
        let phoneValue = phone.trimmingCharacters(in: .whitespaces)
        let bioValue = bio.trimmingCharacters(in: .whitespaces)
        let yearsValue = Int(years.trimmingCharacters(in: .whitespaces)) ?? 0

        do {
            // 两步：① PUT 保存资料（字段名对齐后端）② POST /profile/submit 提交审核。
            // 后端注释明确「status 由 submit 控制，前端不可直接改」，
            // 因此这里**不发 status / submit_review 字段**。
            _ = try await APIClient.payload(
                "/api/v1/professional/profile", method: "PUT",
                body: Self.profileBody(model: self),
                token: token, language: session.language)
            _ = try await APIClient.payload(
                "/api/v1/professional/profile/submit", method: "POST", body: [:],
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
