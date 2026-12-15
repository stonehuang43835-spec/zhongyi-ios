import SwiftUI

/// 对照 Android `CoachListActivity`：康养师咨询列表
/// 每张卡展示 名称/职称、擅长、简介、已完成咨询次数，并提供「发起咨询」入口。
struct CoachesView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var coaches: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?
    // 2026-12-15（第 85 轮）：发起咨询表单（对齐 Android CoachListActivity）
    @State private var formCoachId = ""
    @State private var formCoachName = ""
    @State private var formTypeIndex = 0
    @State private var formTitle = ""
    @State private var formQuestion = ""
    @State private var formMember = ""
    @State private var submitting = false
    @State private var formMessage: String?

    /// 咨询方向（与 Android TYPES 一致）
    // 对齐 Android CoachListActivity 的 TYPES
    private let consultTypes = ["睡眠调理", "饮食调养", "运动康复", "情志调节", "体质调理"]

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    consultFormCard
                    if loading && coaches.isEmpty {
                        Text("正在加载康养师…")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                        LoadingBar()
                    } else if coaches.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                EmptyState(icon: "stethoscope",
                                           title: "暂时没有可咨询的康养师，稍后刷新看看。",
                                           message: "选择一位康养师，写下你想了解的情况。")
                                Text("重新加载")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Tokens.purpleDeep)
                            }
                        }
                    } else {
                        ForEach(Array(coaches.enumerated()), id: \.offset) { _, coach in
                            NavigationLink {
                                CoachDetailView(coach: coach)
                            } label: {
                                coachCard(coach)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("coach.list.row.\(coach.str("id") ?? "")")
                        }
                    }
                    if let errorText { Banner(text: errorText) }
                    Text("教练提供康养指导与随访建议，不做诊断、不开处方；急症请直接就医或拨打 120。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .refreshable { await load() }
        }
        .navigationTitle("康养师咨询")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("COACHES")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Tokens.purple)
            Text("康养师咨询")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tokens.ink)
            Text("由专业康养师提供随访问候、生活方式与复查建议；不做诊断与处方。")
                .font(.system(size: 13))
                .foregroundStyle(Tokens.sub)
        }
    }

    /// 康养师卡片元信息（对齐 Android `CoachListActivity` 的 meta 拼接顺序）。
    private func coachMetaText(title: String, count: Int?, rating: Double,
                              online: Bool, years: Int, city: String) -> String {
        var parts: [String] = []
        if !title.isEmpty { parts.append(title) }
        parts.append(String(format: "★ %.1f", rating))
        parts.append(online ? "· 在线" : "· 暂离线")
        if years > 0 { parts.append("\(years) 年经验") }
        if !city.isEmpty { parts.append(city) }
        if let c = count { parts.append("已完成 \(c) 次咨询") }
        return parts.joined(separator: " · ")
    }

    private func coachCard(_ coach: [String: Any]) -> some View {
        let name = coach.str("name") ?? coach.str("display_name") ?? coach.str("username") ?? "教练"
        let title = coach.str("title") ?? coach.str("professional_title") ?? ""
        let specialties = coach.str("specialties") ?? coach.str("specialty") ?? coach.str("tags") ?? ""
        let intro = coach.str("bio") ?? coach.str("intro") ?? coach.str("description") ?? ""
        // 2026-12-15（第 116 轮）：对齐 Android 的评分/在线/年限/城市
        let rating = coach.num("rating") ?? 5
        let online = coach.flag("is_online")
        let years = coach.integer("years_experience") ?? 0
        let city = coach.str("city") ?? ""
        let count = coach.integer("consultation_count") ?? coach.integer("consultations") ?? coach.integer("done_count")
        return HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 12) {
                    IconCircle(systemName: "person.crop.circle.fill", tint: Tokens.purple, size: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(name)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Tokens.ink)
                        // 2026-12-15（第 116 轮）：meta 行始终有内容（至少含评分与在线状态）
                        Text(coachMetaText(title: title, count: count, rating: rating,
                                           online: online, years: years, city: city))
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                    }
                    Spacer()
                }
                if !specialties.isEmpty {
                    Text("擅长：\(specialties)")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.purple)
                        .lineLimit(2)
                }
                if !intro.isEmpty {
                    Text(String(intro.prefix(90)))
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                        .lineLimit(2)
                }
                HStack {
                    Spacer()
                    // 2026-12-15（第 85 轮）：点击后展开发起咨询表单
                    Button {
                        formCoachId = coach.str("account_id") ?? coach.str("id") ?? ""
                        formCoachName = name
                        formTypeIndex = 0
                        formTitle = ""
                        formQuestion = ""
                        formMember = ""
                        formMessage = nil
                    } label: {
                        Text(L10n.t("coach.consult", session.language))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Tokens.purple)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Tokens.purpleSoft.opacity(0.5))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @MainActor
    // MARK: - 发起咨询（对齐 Android `submitConsultation`）

    @ViewBuilder
    private var consultFormCard: some View {
        if !formCoachId.isEmpty {
            HeroCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("NEW CONSULTATION")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(Tokens.purple)
                    Text("向 \(formCoachName) 发起咨询")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tokens.ink)

                    Text("咨询方向")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                    HStack(spacing: 6) {
                        ForEach(Array(consultTypes.enumerated()), id: \.offset) { idx, t in
                            Button {
                                formTypeIndex = idx
                                if formTitle.isEmpty { formTitle = t }
                            } label: {
                                Text(t)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(formTypeIndex == idx ? .white : Tokens.purpleDeep)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(formTypeIndex == idx ? Tokens.purple : Tokens.lavender)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text("标题").font(.system(size: 11)).foregroundStyle(Tokens.sub)
                    TextField("例如：最近睡眠浅、容易醒", text: $formTitle)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .padding(8)
                        .background(Tokens.lavender)
                        .clipShape(RoundedRectangle(cornerRadius: 10))

                    Text("想了解的情况").font(.system(size: 11)).foregroundStyle(Tokens.sub)
                    TextField("可以写下最近的状态、作息和希望得到的建议",
                              text: $formQuestion, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .padding(8)
                        .background(Tokens.lavender)
                        .clipShape(RoundedRectangle(cornerRadius: 10))

                    Text("关联成员（选填）").font(.system(size: 11)).foregroundStyle(Tokens.sub)
                    TextField("留空表示记录到本人档案", text: $formMember)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .padding(8)
                        .background(Tokens.lavender)
                        .clipShape(RoundedRectangle(cornerRadius: 10))

                    if let formMessage {
                        Text(formMessage)
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }

                    HStack(spacing: 8) {
                        Button {
                            formCoachId = ""
                            formCoachName = ""
                            formMessage = nil
                        } label: {
                            Text("取消")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Tokens.purpleDeep)
                                .frame(maxWidth: .infinity)
                                .frame(height: 40)
                                .background(Tokens.lavender)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            Task { await submitConsultation() }
                        } label: {
                            Text(submitting ? "正在提交…" : "提交并开始沟通")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 40)
                                .background(Tokens.purple)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(submitting)
                    }
                }
            }
        }
    }

    /// 提交咨询（POST /api/v1/coach-consultations）。
    private func submitConsultation() async {
        guard !formCoachId.isEmpty else {
            formMessage = "请先选择一位康养师"
            return
        }
        let question = formQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else {
            formMessage = "请先写下想了解的情况"
            return
        }
        var title = formTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if title.isEmpty {
            title = formTypeIndex < consultTypes.count ? consultTypes[formTypeIndex] : ""
        }

        var body: [String: Any] = [
            "coach_account_id": formCoachId,
            "title": title,
            "question": question,
        ]
        let member = formMember.trimmingCharacters(in: .whitespacesAndNewlines)
        if !member.isEmpty { body["member_id"] = member }

        submitting = true
        defer { submitting = false }
        do {
            _ = try await APIClient.payload(
                "/api/v1/coach-consultations",
                method: "POST",
                body: body,
                token: session.token,
                language: session.language)
            formMessage = "已发起咨询，可继续留言"
            formCoachId = ""
            formCoachName = ""
            formQuestion = ""
            formMember = ""
            await load()
        } catch {
            formMessage = "提交内容未通过校验，请检查成员 ID 是否有效后重试"
        }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/coaches",
                token: session.token,
                language: session.language
            )
            if let dict = payload as? [String: Any] {
                coaches = dict.listOfDicts("items")
                if coaches.isEmpty { coaches = dict.listOfDicts("coaches") }
            } else if let list = payload as? [Any] {
                coaches = list.compactMap { $0 as? [String: Any] }
            }
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
