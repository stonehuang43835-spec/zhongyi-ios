import SwiftUI

/// 对照 Android `RecordsCenterActivity`：
/// 档案完整度卡（百分比 + 进度条 + 缺失项）→ 按 doc_type 分栏（体检记录 / 检查报告 / 健康文档 / 时间线）
/// → 报告卡（风险徽标 / 同类案例摘要 / 未识别指标 + 重新解析）。
struct RecordsCenterView: View {
    @EnvironmentObject private var session: SessionStore

    enum Tab: String, CaseIterable {
        case exams = "体检记录"
        case reports = "检查报告"
        case documents = "健康文档"
        case timeline = "时间线"
    }

    @State private var tab: Tab
    @State private var checkups: [[String: Any]] = []
    @State private var documents: [[String: Any]] = []
    @State private var timeline: [[String: Any]] = []
    @State private var dossier: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?
    @State private var reparseId: String?
    @State private var message: String?

    // 2026-12-15：补 Android `buildFamilyCard` / `buildMemberRow` /
    // `showAddMemberDialog` / `showEditMemberDialog`（合计约 426 行）——
    // iOS 原来**完全没有**家庭与成员管理。
    @State private var families: [[String: Any]] = []
    @State private var members: [[String: Any]] = []
    @State private var showMemberDialog = false
    @State private var editingMember: [String: Any]?
    @State private var memberName = ""
    @State private var memberRelation = "other"
    @State private var memberGender = "unknown"
    @State private var memberBirth = ""
    @State private var memberPhone = ""
    @State private var memberSaving = false
    @State private var remainingSlots = 0

    /// 关系选项（逐字对齐 Android `RELATION_LABELS` / `RELATION_VALUES`）。
    private let relationOptions: [(String, String)] = [
        ("本人", "self"), ("配偶", "spouse"), ("子女", "child"),
        ("父母", "parent"), ("其他", "other"),
    ]
    /// 性别选项（逐字对齐 Android `GENDER_LABELS` / `GENDER_VALUES`）。
    private let genderOptions: [(String, String)] = [
        ("男", "male"), ("女", "female"), ("其他", "other"), ("未知", "unknown"),
    ]

    init(initialTab: Tab = .exams) {
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            VStack(spacing: 10) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        // 2026-12-15：家庭与成员卡（对齐 Android `buildFamilyCard`）
                        familyCard
                        completenessCard
                        Picker("类型", selection: $tab) {
                            ForEach(Tab.allCases, id: \.self) { item in
                                Text(tabTitle(item)).tag(item)
                            }
                        }
                        .pickerStyle(.segmented)
                        if loading && currentItems.isEmpty {
                            LoadingBar()
                        } else if currentItems.isEmpty {
                            VStack(spacing: 10) {
                                HeroCard { EmptyState(icon: emptyIcon, title: "暂无\(tab.rawValue)") }
                                if tab != .timeline {
                                    NavigationLink { FamilyRecordsView() } label: {
                                        Text("上传报告/文档")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(Tokens.purpleDeep)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 46)
                                            .background(Tokens.lavender)
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        } else {
                            ForEach(Array(currentItems.enumerated()), id: \.offset) { _, item in
                                itemCard(item)
                            }
                        }
                        if let message { Banner(text: message, tone: Tokens.green) }
                        if let errorText { Banner(text: errorText) }
                    }
                    .padding(16)
                    .padding(.bottom, 24)
                }
                .refreshable { await load() }
            }
        }
        .navigationTitle(L10n.t("records.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    // MARK: - 档案完整度

    // MARK: - 家庭与成员（对齐 Android `buildFamilyCard` / `buildMemberRow`）

    /// 家庭卡：成员列表 + 添加按钮 + 名额提示。
    private var familyCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "家庭成员")

                if members.isEmpty {
                    Text("还没有成员记录。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(members.enumerated()), id: \.offset) { _, m in
                        memberRow(m)
                    }
                }

                if remainingSlots <= 0 {
                    Text("家庭名额已满")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.muted)
                } else {
                    Button {
                        openMemberDialog(nil)
                    } label: {
                        Text("＋ 添加家庭成员")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Tokens.purpleDeep)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(Tokens.lavender)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sheet(isPresented: $showMemberDialog) {
            memberDialog
        }
    }

    /// 成员行（对齐 Android `buildMemberRow`）。
    private func memberRow(_ m: [String: Any]) -> some View {
        let name = m.str("name") ?? ""
        let phone = m.str("phone") ?? ""
        return Button {
            openMemberDialog(m)
        } label: {
            HStack(spacing: 8) {
                IconCircle(systemName: "person",
                           tint: m.str("id") == session.memberId
                               ? Tokens.green : Tokens.purple)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name.isEmpty ? "未命名成员" : name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                    if !phone.isEmpty {
                        Text("手机号 " + phone)
                            .font(.system(size: 10))
                            .foregroundStyle(Tokens.sub)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.muted)
            }
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
    }

    /// 添加 / 编辑成员表单（对齐 Android `showAddMemberDialog` + `showEditMemberDialog`）。
    private var memberDialog: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    TextField("成员姓名（必填）", text: $memberName)
                        .padding(10)
                        .background(Tokens.background)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Text("与我的关系")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                    chipRows(relationOptions, selected: memberRelation) { v in
                        memberRelation = v
                    }

                    Text("性别")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                    chipRows(genderOptions, selected: memberGender) { v in
                        memberGender = v
                    }

                    TextField("生日（点击选择，可留空）", text: $memberBirth)
                        .padding(10)
                        .background(Tokens.background)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    TextField("手机号（可留空）", text: $memberPhone)
                        .keyboardType(.phonePad)
                        .padding(10)
                        .background(Tokens.background)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    if let message {
                        Text(message)
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }

                    PrimaryButton(title: memberSaving ? "保存中…" : "保存",
                                  enabled: !memberSaving) {
                        Task { await saveMember() }
                    }
                }
                .padding(16)
            }
            .navigationTitle(editingMember == nil ? "添加家庭成员" : "编辑成员")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showMemberDialog = false }
                }
            }
        }
    }

    /// 按关系/性别的 chip 分行（Android `addChipRow` 的 SwiftUI 等价物）。
    private func chipRows(_ options: [(String, String)], selected: String,
                          action: @escaping (String) -> Void) -> some View {
        let rows = stride(from: 0, to: options.count, by: 3).map {
            Array(options[$0..<min($0 + 3, options.count)])
        }
        return VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 6) {
                    ForEach(row, id: \.1) { label, value in
                        Button {
                            action(value)
                        } label: {
                            Text(label)
                                .font(.system(size: 12,
                                              weight: selected == value ? .semibold : .regular))
                                .foregroundStyle(selected == value ? .white : Tokens.purple)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(selected == value ? Tokens.purple : Tokens.lavender)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func openMemberDialog(_ member: [String: Any]?) {
        editingMember = member
        memberName = member?.str("name") ?? ""
        memberRelation = member?.str("relation") ?? "other"
        memberGender = member?.str("gender") ?? "unknown"
        memberBirth = member?.str("birth_date") ?? ""
        memberPhone = member?.str("phone") ?? ""
        message = nil
        showMemberDialog = true
    }

    /// 保存成员（新增走 `POST /api/v1/records/families/{id}/members`，
    /// 编辑走 `PATCH /api/v1/records/members/{id}`，与 Android 一致）。
    @MainActor
    private func saveMember() async {
        let name = memberName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else {
            message = "请填写成员姓名"
            return
        }
        memberSaving = true
        defer { memberSaving = false }
        var body: [String: Any] = ["name": name, "relation": memberRelation,
                                   "gender": memberGender]
        if !memberBirth.isEmpty { body["birth_date"] = memberBirth }
        if !memberPhone.isEmpty { body["phone"] = memberPhone }
        do {
            if let editing = editingMember, let mid = editing.str("id"), !mid.isEmpty {
                _ = try await APIClient.payload(
                    "/api/v1/records/members/\(mid)",
                    method: "PATCH", body: body,
                    token: session.token, language: session.language)
            } else {
                let famId = families.first?.str("id") ?? ""
                guard !famId.isEmpty else {
                    message = "还没有家庭，请先创建"
                    return
                }
                _ = try await APIClient.payload(
                    "/api/v1/records/families/\(famId)/members",
                    method: "POST", body: body,
                    token: session.token, language: session.language)
            }
            showMemberDialog = false
            await load()
        } catch {
            message = error.localizedDescription
        }
    }

    private var completenessCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(L10n.t("records.completeness", session.language))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    Text("\(completenessPercent)%")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(completenessPercent >= 80 ? Tokens.green : Tokens.hermes)
                }
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Tokens.border)
                        Capsule()
                            .fill(completenessPercent >= 80 ? Tokens.green : Tokens.hermes)
                            .frame(width: proxy.size.width * CGFloat(completenessPercent) / 100)
                    }
                }
                .frame(height: 8)
                if missingItems.isEmpty {
                    Text("档案较完整，暂无短板提示。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(missingItems.enumerated()), id: \.offset) { _, item in
                        HStack(alignment: .top, spacing: 6) {
                            Circle().fill(Tokens.hermes).frame(width: 5, height: 5).padding(.top, 5)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.label)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Tokens.ink)
                                Text(item.hint)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
        }
    }

    private var missingItems: [(label: String, hint: String)] {
        var missing: [(String, String)] = []
        let profile = dossier.obj("profile")
        let basic = profile.obj("basic_info")
        let hasBirth = !(basic.str("birth_date") ?? basic.str("birthday") ?? "").isEmpty
            || basic.integer("age") != nil || dossier.integer("age") != nil
        if !hasBirth { missing.append(("出生信息", "补充年龄后，评分与建议更准确")) }
        let allergy = profile.str("allergies") ?? profile.obj("basic_info").str("allergies")
        if (allergy ?? "").isEmpty { missing.append(("过敏史", "影响用药与饮食建议的安全性")) }
        let meds = profile.str("medications") ?? profile.str("medication")
        if (meds ?? "").isEmpty { missing.append(("用药清单", "影响药物-食物相互作用提示")) }
        let history = profile.str("past_history") ?? profile.str("medical_history")
        if (history ?? "").isEmpty { missing.append(("既往病史", "影响慢病策略与复查计划")) }
        let lifestyle = profile.str("lifestyle") ?? profile.str("habits")
        if (lifestyle ?? "").isEmpty { missing.append(("生活方式", "睡眠/饮酒/吸烟会影响解读口径")) }
        if checkups.isEmpty { missing.append(("体检报告", "至少 2 份才能做趋势判断")) }
        return missing
    }

    private var completenessPercent: Int {
        let total = 6
        return max(0, min(100, Int((Double(total - missingItems.count) / Double(total) * 100).rounded())))
    }

    // MARK: - 列表

    private func tabTitle(_ item: Tab) -> String {
        switch item {
        case .exams: return L10n.t("records.exams", session.language)
        case .reports: return L10n.t("records.reports", session.language)
        case .documents: return L10n.t("records.documents", session.language)
        case .timeline: return L10n.t("records.timeline", session.language)
        }
    }

    private var currentItems: [[String: Any]] {
        switch tab {
        case .exams: return checkups.filter { isExam($0) }
        case .reports: return checkups.filter { isReport($0) }
        case .documents: return documents
        case .timeline: return timeline
        }
    }

    private func isExam(_ item: [String: Any]) -> Bool {
        let type = (item.str("doc_type") ?? "").lowercased()
        if !type.isEmpty { return type == "exam" }
        let checkupType = (item.str("checkup_type") ?? "").lowercased()
        return checkupType.contains("exam") || checkupType.contains("体检")
    }

    private func isReport(_ item: [String: Any]) -> Bool {
        let type = (item.str("doc_type") ?? "").lowercased()
        if !type.isEmpty { return type == "report" }
        let checkupType = (item.str("checkup_type") ?? "").lowercased()
        return checkupType.contains("report") || checkupType.contains("检查")
    }

    private var emptyIcon: String {
        switch tab {
        case .exams: return "list.bullet.rectangle"
        case .reports: return "doc.text.magnifyingglass"
        case .documents: return "folder"
        case .timeline: return "clock.arrow.circlepath"
        }
    }

    private func itemCard(_ item: [String: Any]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            cardBody(item)
            if tab != .timeline {
                NavigationLink {
                    detailView(item)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: tab == .documents ? "doc.text.magnifyingglass" : "list.bullet.rectangle")
                        Text(tab == .documents ? "查看文档详情" : "查看报告详情")
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tokens.purpleDeep)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(Tokens.lavender)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func detailView(_ item: [String: Any]) -> some View {
        if tab == .documents {
            DocumentDetailView(document: item)
        } else {
            CheckupDetailView(checkup: item)
        }
    }

    @ViewBuilder
    private func cardBody(_ item: [String: Any]) -> some View {
        let title = item.str("title") ?? item.str("name") ?? item.str("institution") ?? item.str("event_type") ?? "记录"
        let subtitle = item.str("summary") ?? item.str("content") ?? item.str("description") ?? ""
        let date = item.str("date") ?? item.str("created_at") ?? item.str("occurred_at") ?? ""
        let risk = (item.str("risk_level") ?? item.str("level") ?? "").lowercased()
        let items = item.listOfDicts("item_analyses")
        let hasNumeric = item.integer("item_count").map { $0 > 0 } ?? !items.isEmpty
        let cohort = item.str("cohort_summary")
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    Text(title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                        .lineLimit(2)
                    Spacer()
                    if !date.isEmpty {
                        Text(String(date.prefix(10)))
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                }
                HStack(spacing: 6) {
                    if !risk.isEmpty { Chip(text: riskLabel(risk), tint: riskTint(risk)) }
                    if !hasNumeric { Chip(text: "未识别指标", tint: Tokens.sub) }
                }
                if !subtitle.isEmpty {
                    Text(String(subtitle.prefix(160)))
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let cohort, !cohort.isEmpty {
                    Text("同类情况：\(cohort)")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !hasNumeric && (isReport(item) || isExam(item)) {
                    HStack(spacing: 10) {
                        Text("这份报告没有提取到可解读的数值指标，可重新解析或查看原文。")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    GhostButton(title: reparseId == documentId(item) ? "解析中…" : "重新解析这份报告", icon: "arrow.clockwise") {
                        Task { await reparse(item) }
                    }
                }
            }
        }
    }

    private func documentId(_ item: [String: Any]) -> String {
        item.str("document_id") ?? item.str("id") ?? ""
    }

    private func riskLabel(_ raw: String) -> String {
        switch raw {
        case "high", "高风险": return "高风险"
        case "medium", "中风险": return "中风险"
        case "low", "低风险": return "低风险"
        default: return raw
        }
    }

    private func riskTint(_ raw: String) -> Color {
        switch raw {
        case "high", "高风险": return Tokens.hermes
        case "medium", "中风险": return Tokens.hermes.opacity(0.8)
        default: return Tokens.green
        }
    }

    // MARK: - 数据

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            async let dossierData = session.api.dossier(memberId: memberId)
            async let checkupData = session.api.checkups(memberId: memberId)
            async let documentData = session.api.documents(memberId: memberId)
            async let timelineData = session.api.timeline(memberId: memberId)
            dossier = (try? await dossierData) ?? [:]
            checkups = (try? await checkupData) ?? []
            documents = (try? await documentData) ?? []
            timeline = (try? await timelineData) ?? []
            errorText = nil
            // 2026-12-15：家庭成员（对齐 Android `loadFamilies` / `loadMembers`）
            await loadFamily()
        } catch {
            errorText = error.localizedDescription
        }
    }

    /// 加载家庭与成员列表（`GET /api/v1/records/families`）。
    @MainActor
    private func loadFamily() async {
        guard let data = try? await APIClient.payload(
            "/api/v1/records/families",
            token: session.token, language: session.language) else { return }
        let dict = APIClient.dict(data)
        var list = dict.listOfDicts("families")
        if list.isEmpty { list = dict.listOfDicts("items") }
        families = list
        guard let fam = list.first else { return }
        members = fam.listOfDicts("members")
        if members.isEmpty { members = dict.listOfDicts("members") }
        // Android `remainingSlots`：家庭人数上限 - 现有成员数
        let limit = fam.integer("member_limit") ?? fam.integer("max_members") ?? 0
        remainingSlots = limit > 0 ? max(0, limit - members.count) : members.count
    }

    @MainActor
    private func reparse(_ item: [String: Any]) async {
        let id = documentId(item)
        guard !id.isEmpty else { return }
        reparseId = id
        defer { reparseId = nil }
        do {
            _ = try await session.api.reparseDocument(id: id)
            message = "报告已重新解析，正在刷新"
            await load()
        } catch {
            errorText = "重新解析失败：\(error.localizedDescription)"
        }
    }
}
