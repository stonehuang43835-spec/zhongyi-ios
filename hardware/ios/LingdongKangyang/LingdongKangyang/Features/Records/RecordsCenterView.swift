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
    // 2026-12-15：补 Android 编辑成员的身份证 / 国籍 / 常驻地（IDENT-003）。
    @State private var memberIdNo = ""
    @State private var memberIdMasked = ""
    @State private var memberIdBound = false
    @State private var memberNationality = "CN"
    @State private var memberCity = ""
    // 2026-12-15：记录中心的功能缺口（Android 有、iOS 原缺）
    /// 正在解析的文档 ID（对齐 Android `parsingDocumentId`）
    @State private var parsingDocumentId = ""
    @State private var parsePercent = 5
    /// 正在加载原文的文档 ID
    @State private var loadingDocId: String?
    /// 报告原文弹窗（对齐 Android `showReportTextDialog`）
    @State private var reportTextView: ReportTextPayload?
    /// 解析失败弹窗（对齐 Android `showFailedDocumentDialog`）
    @State private var failedDocument: [String: Any]?

    /// 关系选项（逐字对齐 Android `RELATION_LABELS` / `RELATION_VALUES`）。
    private let relationOptions: [(String, String)] = [
        ("本人", "self"), ("配偶", "spouse"), ("子女", "child"),
        ("父母", "parent"), ("其他", "other"),
    ]
    /// 性别选项（逐字对齐 Android `GENDER_LABELS` / `GENDER_VALUES`）。
    private let genderOptions: [(String, String)] = [
        ("男", "male"), ("女", "female"), ("其他", "other"), ("未知", "unknown"),
    ]
    /// 国籍选项（逐字对齐 Android `NATIONALITY_LABELS` / `NATIONALITY_VALUES`）。
    private let nationalityOptions: [(String, String)] = [
        ("中国", "CN"), ("港澳台", "CN-HMT"), ("其他", "OTHER"),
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
                        if hasMember { shareArchiveButton }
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
                            // 2026-12-15：体检记录 / 检查报告改用 Android 的分类卡片
                            // （`buildCheckupCategoryCard`：标题 + "N 条" + 每条带 risk chip），
                            // 文档与时间线仍用原列表（Android 对应 `buildDocumentsCard`）。
                            if tab == .exams || tab == .reports {
                                checkupCategoryCard(
                                    title: tab.rawValue,
                                    items: currentItems,
                                    emptyText: tab == .exams
                                        ? RecordsCopy.noExamReports
                                        : "还没有检查报告；上传时选择「检查报告」会自动归档到这里。")
                            } else if tab == .documents {
                                // 2026-12-15：健康文档改用 Android `buildDocumentsCard`
                                // （标题 + "N 个" + 状态 chip 四态）
                                documentsCard(currentItems)
                            } else {
                                ForEach(Array(currentItems.enumerated()), id: \.offset) { _, item in
                                    itemCard(item)
                                }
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
        // 2026-12-15：报告原文（对齐 Android `showReportTextDialog`）
        .sheet(item: $reportTextView) { payload in
            ReportTextSheet(title: payload.title, text: payload.text)
        }
        // 2026-12-15：解析失败（对齐 Android `showFailedDocumentDialog`）
        .confirmationDialog(
            (failedDocument?.str("title").flatMap { $0.isEmpty ? nil : $0 }) ?? "文档解析失败",
            isPresented: Binding(
                get: { failedDocument != nil },
                set: { if !$0 { failedDocument = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("仍然归档") {
                if let id = failedDocument?.str("id") { Task { await reparseDoc(id, force: true) } }
                failedDocument = nil
            }
            Button("重新解析") {
                if let id = failedDocument?.str("id") { Task { await reparseDoc(id, force: false) } }
                failedDocument = nil
            }
            Button("取消", role: .cancel) { failedDocument = nil }
        } message: {
            let reason = (failedDocument?.str("error") ?? "")
                .trimmingCharacters(in: .whitespaces)
            Text((reason.isEmpty ? "解析失败，未说明原因" : reason)
                 + "\n\n若确认这份报告属于该成员，可选择「仍然归档」跳过姓名校验；"
                 + "否则请重新上传清晰版本。")
        }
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
                    // 逐字对齐 Android：「检查记录」（成员列表上方的小标题）
                    Text("检查记录")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Tokens.muted)
                    ForEach(Array(members.enumerated()), id: \.offset) { _, m in
                        memberRow(m)
                    }
                }

                if remainingSlots <= 0 {
                    // 逐字对齐 Android：「家庭名额已满，可先调整家庭人数」
                    Text("家庭名额已满，可先调整家庭人数")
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

                    // 身份证号（IDENT-003）：身份唯一主键，用户强制要求必须能填且校验字数。
                    Text("身份证号（身份唯一标识）")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                    if memberIdBound {
                        // 已绑定：只显示脱敏值，不允许再编辑（避免任何人拿到可识别片段）
                        TextField("", text: .constant(memberIdMasked))
                            .disabled(true)
                            .padding(10)
                            .background(Tokens.background)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        Button {
                            memberIdBound = false
                            memberIdNo = ""
                            message = "请输入新的 18 位身份证号"
                        } label: {
                            Text("修改身份证号")
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.purple)
                        }
                        .buttonStyle(.plain)
                    } else {
                        TextField("18 位身份证号（最后一位可为 X）", text: $memberIdNo)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .padding(10)
                            .background(Tokens.background)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    Text("提示：身份证号只用于身份识别，服务端加密存储脱敏值，不保存明文。")
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.muted)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("国籍")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                    chipRows(nationalityOptions, selected: memberNationality) { v in
                        memberNationality = v
                    }

                    Text("常驻地城市")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                    TextField("常驻地城市（可留空）", text: $memberCity)
                        .padding(10)
                        .background(Tokens.background)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    if let message {
                        Text(message)
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                    // 逐字对齐 Android：档案同步未带出记录时的提示
                    if editingMember != nil && dossier.isEmpty {
                        Text("没带出记录")
                            .font(.system(size: 10))
                            .foregroundStyle(Tokens.muted)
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
        // 身份证（IDENT-003）：已绑定时只显示脱敏值
        memberIdMasked = member?.str("id_no_masked") ?? ""
        // flag 返回非可选 Bool（字典扩展的实现），不能用 ?? ——
        // 字段缺失时 flag 本身返回 false。
        memberIdBound = (member?.flag("id_no_bound") == true) || !memberIdMasked.isEmpty
        memberIdNo = ""
        memberNationality = member?.str("nationality") ?? "CN"
        if memberNationality.isEmpty { memberNationality = "CN" }
        memberCity = member?.str("city") ?? ""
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
        // 身份证号：用户强制要求必须验证字数（IDENT-003）。
        // 18 位，最后一位可为 X/x。已绑定的不重新提交明文。
        let idNo = memberIdNo.trimmingCharacters(in: .whitespaces).uppercased()
        if !memberIdBound && !idNo.isEmpty {
            guard idNo.count == 18 else {
                message = "身份证号需为 18 位（最后一位可为 X）"
                return
            }
            let body18 = idNo.prefix(17)
            let last = idNo.suffix(1)
            let digitsOk = body18.allSatisfy { $0.isNumber }
            let lastOk = last.allSatisfy { $0.isNumber || $0 == "X" }
            guard digitsOk && lastOk else {
                message = "身份证号格式不正确（前 17 位为数字，最后一位为数字或 X）"
                return
            }
        }
        memberSaving = true
        defer { memberSaving = false }
        var body: [String: Any] = ["name": name, "relation": memberRelation,
                                   "gender": memberGender,
                                   "nationality": memberNationality]
        if !memberBirth.isEmpty { body["birth_date"] = memberBirth }
        if !memberPhone.isEmpty { body["phone"] = memberPhone }
        if !memberCity.isEmpty { body["city"] = memberCity }
        // 只有用户主动改过（未绑定）才提交明文身份证
        if !memberIdBound && !idNo.isEmpty { body["id_no"] = idNo }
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
            // 逐字对齐 Android：「成员已添加」/「成员信息已更新」
            message = editingMember == nil ? "成员已添加" : "成员信息已更新"
            await load()
        } catch {
            // 逐字对齐 Android：「成员信息已更新，档案同步失败：」+ 原因
            message = editingMember == nil
                ? error.localizedDescription
                : "成员信息已更新，档案同步失败：" + error.localizedDescription
        }
    }

    /// 是否有可分享的成员档案（有 memberId 且有 dossier 内容）。
    private var hasMember: Bool {
        guard let mid = session.memberId, !mid.isEmpty else { return false }
        return !dossier.isEmpty
    }

    // MARK: - 影像/元数据判定（对齐 Android hasImagingItems / isMetadataReportName）

    /// 该报告的 items 是否全是影像检查类。
    /// Android：名称含「检查项目/影像诊断/影像所见」→ 显示「影像描述」chip。
    private func hasImagingItems(_ items: [[String: Any]]) -> Bool {
        if items.isEmpty { return false }
        let names = [RecordsCopy.imagingExam, RecordsCopy.imagingDiagnosis,
                     RecordsCopy.imagingFindings]
        return items.allSatisfy { it in
            let name = it.str("name") ?? it.str("item") ?? ""
            return names.contains { name.contains($0) }
        }
    }

    /// 是否为元数据字段名（不是检查指标）。
    /// Android：采集时间/接收时间/报告时间/采样时间/检验时间/审核时间/
    ///          打印时间/送检时间/标本类型/标本状态 → 过滤掉。
    private func isMetadataReportName(_ name: String) -> Bool {
        let t = name.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return true }
        let words = [RecordsCopy.collectedAt, RecordsCopy.receivedAt,
                     RecordsCopy.reportedAt, RecordsCopy.sampledAt,
                     "检验时间", "审核时间", "打印时间", "送检时间",
                     "标本类型", "标本状态"]
        return words.contains { t.contains($0) }
    }

    // MARK: - 分享健康档案（对齐 Android `shareMemberArchive`）

    /// 组装分享文本（逐字对齐 Android 的 sb 拼接顺序）。
    private var shareArchiveText: String {
        var sb = "灵动康养云 · 健康档案摘要\n"

        let member = dossier.obj("member")
        let profile = dossier.obj("profile")
        let basic = profile.obj("basic_info")
        let name = member.str("name") ?? basic.str("name") ?? ""
        sb += "成员：" + (name.isEmpty ? "未命名" : name)

        let relationLabels = ["self": "本人", "spouse": "配偶", "child": "子女",
                              "parent": "父母", "other": "其他"]
        if let rel = member.str("relation"), let label = relationLabels[rel] {
            sb += "（" + label + "）"
        }
        let genderLabels = ["male": "男", "female": "女", "other": "其他", "unknown": "未知"]
        if let g = member.str("gender"), let label = genderLabels[g] {
            sb += " · " + label
        }
        if let birth = member.str("birth_date") ?? basic.str("birth_date"), !birth.isEmpty {
            sb += " · " + birth
        }
        sb += "\n"

        if let fam = families.first?.str("name"), !fam.isEmpty {
            sb += "家庭：" + fam + "\n"
        }
        sb += "体检记录：" + String(checkups.filter { isExam($0) }.count) + " 份"
        sb += " · 健康文档：" + String(documents.count) + " 份\n"

        // 健康概览（若已加载）
        let overview = dossier.obj("health_overview")
        if let score = overview.integer("score"), score > 0 {
            let label = overview.str("score_label") ?? overview.str("label") ?? ""
            sb += "\n综合健康分：" + String(score) + " 分（" + label + "）"
            if let summary = overview.str("summary"), !summary.isEmpty {
                sb += "\n" + summary
            }
            let weakness = (overview["weaknesses"] as? [Any] ?? [])
                .compactMap { APIClient.string($0) }.filter { !$0.isEmpty }
            if !weakness.isEmpty {
                sb += "\n关注：" + weakness.prefix(3).joined(separator: "；")
            }
            sb += "\n"
        }

        sb += "\n" + RecordsCopy.shareDisclaimer + "\n"
        sb += "—— 灵动康养云"
        return sb
    }

    /// 分享入口（Android 在成员档案视图里放一个 ghostButton）。
    private var shareArchiveButton: some View {
        ShareLink(item: shareArchiveText,
                  preview: SharePreview(RecordsCopy.shareArchive)) {
            HStack(spacing: 6) {
                Image(systemName: "square.and.arrow.up")
                Text(RecordsCopy.shareArchive)
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Tokens.purpleDeep)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background(Tokens.lavender)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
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
                    // 逐字对齐 Android：「档案已完善，继续保持。」
                    Text("档案已完善，继续保持。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                } else {
                    // 逐字对齐 Android：「还差 N 项，点击查看怎么补：」
                    Text("还差 \(missingItems.count) 项，点击查看怎么补：")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                        .padding(.bottom, 2)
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
                    // 逐字对齐 Android：「可点下方按钮进入资料完善。」
                    NavigationLink { OnboardingView() } label: {
                        Text("可点下方按钮进入资料完善。")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.purple)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 2)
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

    /// 体检分类卡（对齐 Android `buildCheckupCategoryCard`，149 行）。
    ///
    /// Android 的三态 risk chip：
    /// - 影像类（有项目但都是影像描述）→「影像描述」绿色
    /// - 无项目且风险未知 →「无量化指标」灰色
    /// - 否则 → 风险 chip（高风险/中风险/低风险…）
    @ViewBuilder
    private func checkupCategoryCard(title: String, items: [[String: Any]],
                                     emptyText: String) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    Text("\(items.count) 条")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Tokens.purpleDeep)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                }
                if items.isEmpty {
                    Text(emptyText)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                } else {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, c in
                        Divider().background(Tokens.border)
                        checkupItemRow(c, categoryTitle: title)
                    }
                }
            }
        }
    }

    /// 单条体检（对齐 Android `buildCheckupCategoryCard` 内层的 item 渲染）。
    @ViewBuilder
    private func checkupItemRow(_ c: [String: Any], categoryTitle: String) -> some View {
        let date = formattedDate(c.str("checkup_date") ?? "")
        let inst = c.str("institution") ?? ""
        let titleText: String = {
            if !date.isEmpty && !inst.isEmpty { return date + " · " + inst }
            if !date.isEmpty { return date }
            if !inst.isEmpty { return inst }
            return "未标注日期的" + categoryTitle
        }()
        let analysis = c.obj("analysis")
        let rawItems = c.listOfDicts("items")
        let noItems = rawItems.isEmpty && (c.integer("item_count") ?? 0) == 0
        let listRisk = analysis.str("risk_level") ?? c.str("risk_level") ?? ""
        let listRiskLabel = analysis.str("risk_label") ?? c.str("risk_label") ?? ""
        let imagingOnly = !noItems && hasImagingItems(rawItems)
        let unknownRisk = listRisk.isEmpty || listRisk == "unknown" || listRiskLabel.isEmpty
            || listRiskLabel == "待解读" || listRiskLabel == "待复核"

        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(titleText)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                    .lineLimit(2)
                Spacer()
                if imagingOnly {
                    categoryChip("影像描述", tint: Tokens.green)
                } else if noItems && unknownRisk {
                    categoryChip("无量化指标", tint: Tokens.sub)
                } else if !unknownRisk {
                    categoryChip(listRiskLabel.isEmpty ? listRisk : listRiskLabel,
                                 tint: Tokens.purpleDeep)
                }
            }

            // 摘要（Android 只在 !noItems 时显示）
            if !noItems, let summary = c.str("summary"), !summary.isEmpty {
                Text(summary)
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if noItems {
                Text("这份报告没有可量化的数值指标（影像/超声类通常以描述为主）。"
                     + "可查看完整报告原文，或点「重新解析」再试一次。")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let docId = c.str("document_id"), !docId.isEmpty {
                    reparseButton(docId, title: RecordsCopy.reparsing)
                }
                // 逐字对齐 Android：「查看完整报告原文（已随档案保存）」
                NavigationLink {
                    CheckupDetailView(checkup: c)
                } label: {
                    Text("查看完整报告原文（已随档案保存）")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.purple)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            } else if !analysis.isEmpty {
                // 风险描述 + 最多 2 条建议
                let riskSummary = firstNonEmpty([analysis.str("risk_detail"),
                                                 analysis.str("risk_summary"),
                                                 c.str("risk_summary")])
                if !riskSummary.isEmpty {
                    Text(riskSummary)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(Array((analysis["care_advice"] as? [Any] ?? [])
                    .compactMap { APIClient.string($0) }
                    .prefix(2).enumerated()), id: \.offset) { _, line in
                    Text("· " + line)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.purpleDeep)
                        .fixedSize(horizontal: false, vertical: true)
                }
                NavigationLink {
                    CheckupAnalysisDetailView(checkup: c, analysis: analysis,
                                              title: titleText)
                } label: {
                    Text("查看完整医学解读与康养建议")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.purple)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            } else {
                let abnormal = abnormalSummaryFor(c)
                Text(abnormal.isEmpty
                     ? "医学解读暂不可用，请点击重新解析或查看报告原文"
                     : abnormal)
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.hermes)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // 指标明细直接展示（Android 2026-12-11 要求，不给摘要糊弄）
            if !noItems {
                checkupItemsView(rawItems)
            }
        }
        .padding(.vertical, 4)
    }

    /// 指标明细（对齐 Android `buildCheckupItemsView`）。
    @ViewBuilder
    private func checkupItemsView(_ rawItems: [[String: Any]]) -> some View {
        // 2026-12-15：过滤元数据字段（采集时间/接收时间等），
        // 对齐 Android `isMetadataReportName` —— 它们不是检查指标。
        let items = rawItems.filter {
            !isMetadataReportName($0.str("name") ?? $0.str("item") ?? "")
        }
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(Array(items.prefix(12).enumerated()), id: \.offset) { _, it in
                    HStack(spacing: 4) {
                        Text(it.str("name") ?? it.str("item") ?? "")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.ink)
                        if let v = it.str("value"), !v.isEmpty {
                            Text(v)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Tokens.purpleDeep)
                        }
                        if let u = it.str("unit"), !u.isEmpty {
                            Text(u).font(.system(size: 10)).foregroundStyle(Tokens.muted)
                        }
                        Spacer()
                    }
                }
                if items.count > 12 {
                    Text("另有 \(items.count - 12) 项…")
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.muted)
                }
            }
            .padding(.top, 2)
        }
    }

    private func categoryChip(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Tokens.lavender)
            .clipShape(Capsule())
    }

    private func reparseButton(_ docId: String, title: String) -> some View {
        Button {
            Task { await reparse(["id": docId]) }
        } label: {
            Text(reparseId == docId ? "解析中…" : title)
                .font(.system(size: 11))
                .foregroundStyle(Tokens.purple)
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .background(Tokens.lavender)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(reparseId == docId)
    }

    private func firstNonEmpty(_ values: [String?]) -> String {
        for v in values {
            if let s = v, !s.isEmpty { return s }
        }
        return ""
    }

    /// 异常项摘要（Android `abnormalSummary`）。
    private func abnormalSummaryFor(_ c: [String: Any]) -> String {
        let list = c.listOfDicts("items").filter {
            let risk = ($0.str("risk") ?? $0.str("risk_level") ?? "").lowercased()
            return risk == "high" || risk == "medium"
        }
        if list.isEmpty { return "" }
        return list.prefix(3).compactMap { $0.str("name") ?? $0.str("item") }
            .joined(separator: "、")
    }

    private func formattedDate(_ raw: String) -> String {
        raw.isEmpty ? "" : String(raw.prefix(10))
    }

    /// 健康文档卡（对齐 Android `buildDocumentsCard`，95 行）。
    ///
    /// Android：标题 + `N 个` chip + 解析进度 + 每行（图标/文件名/元信息/状态 chip）。
    /// 四种状态 chip：已解析 / 解析失败 / 解析中 / 待解析。
    @ViewBuilder
    private func documentsCard(_ docs: [[String: Any]]) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("健康文档")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    Text("\(docs.count) 个")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Tokens.purpleDeep)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                }

                if docs.isEmpty {
                    Text("这里放就诊记录、处方、用药记录等其他健康文档；"
                         + "体检/检查报告已按类型归档到上方栏目。"
                         + "支持 PDF、Word、Excel、PPT、HTML、图片和文本，单个不超过 20MB。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                    // 逐字对齐 Android：「上传报告 / 病历」
                    NavigationLink { FamilyRecordsView() } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.up.doc")
                            Text("上传报告 / 病历")
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purpleDeep)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                } else {
                    // 2026-12-15：解析进度（对齐 Android `parsingDocumentId` 那段）
                    if !parsingDocumentId.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("正在解析文档…")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.purpleDeep)
                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Tokens.border)
                                    Capsule().fill(Tokens.purple)
                                        .frame(width: proxy.size.width * CGFloat(parsePercent) / 100)
                                }
                            }
                            .frame(height: 6)
                        }
                        .padding(.top, 4)
                    }
                    ForEach(Array(docs.enumerated()), id: \.offset) { _, doc in
                        Divider().background(Tokens.border)
                        documentRow(doc)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func documentRow(_ doc: [String: Any]) -> some View {
        let rawTitle = doc.str("title") ?? doc.str("file_name") ?? ""
        let title = rawTitle.isEmpty ? "未命名文件" : rawTitle
        let status = (doc.str("status") ?? "").lowercased()
        let sizeBytes = doc.num("size_bytes") ?? 0
        let meta = [docTypeLabel(doc.str("doc_type") ?? ""),
                    formatDateTime(doc.str("created_at") ?? ""),
                    sizeText(sizeBytes)].filter { !$0.isEmpty }.joined(separator: " · ")
        HStack(spacing: 8) {
            IconCircle(systemName: "doc", tint: Tokens.purple)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                    .lineLimit(2)
                if !meta.isEmpty {
                    Text(meta)
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                }
                // 逐字对齐 Android：解析中显示「正在上传…」
                if status == "parsing" {
                    Text("正在上传…")
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.hermes)
                }
            }
            Spacer()
            documentStatusChip(status)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            // 逐字对齐 Android：失败 → 失败弹窗；成功 → 查看报告原文；无 ID → 提示
            let docId = doc.str("id") ?? ""
            if status == "failed" {
                failedDocument = doc
                return
            }
            if !docId.isEmpty {
                loadingDocId = docId
                Task { await loadReportText(docId) }
            } else {
                message = "点了没反应"
            }
        }
        .padding(.vertical, 4)
    }

    /// 文档状态 chip（对齐 Android `statusChip`）。
    ///
    /// 2026-12-15（CI 报错修正）：原写法在 `@ViewBuilder` 里先声明
    /// `let label: String` / `let tint: Color` 再 `switch` 赋值 ——
    /// ViewBuilder 只接受表达式，语句块会报
    /// `type '()' cannot conform to 'View'`。
    /// 改为先算出 (label, tint) 元组，再渲染。
    private func documentStatusChip(_ status: String) -> some View {
        let pair = documentStatusStyle(status)
        return Text(pair.label)
            .font(.system(size: 9, weight: .medium))
            .foregroundStyle(pair.tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Tokens.lavender)
            .clipShape(Capsule())
    }

    /// 状态 → (文案, 颜色)。
    private func documentStatusStyle(_ status: String) -> (label: String, tint: Color) {
        switch status {
        case "parsed", "confirmed": return ("已解析", Tokens.green)
        case "failed": return ("解析失败", Tokens.hermes)
        case "parsing": return ("解析中…", Tokens.hermes)
        default: return ("待解析", Tokens.sub)
        }
    }

    /// 文档类型中文名（对齐 Android `docTypeLabel`）。
    private func docTypeLabel(_ raw: String) -> String {
        switch raw.lowercased() {
        case "exam": return "体检报告"
        case "report": return "检查报告"
        case "prescription": return "处方"
        case "visit": return "就诊记录"
        case "medication": return "用药记录"
        case "other", "": return "健康文档"
        default: return raw
        }
    }

    private func sizeText(_ bytes: Double) -> String {
        guard bytes > 0 else { return "" }
        if bytes >= 1024 * 1024 {
            return String(format: "%.1f MB", bytes / 1024 / 1024)
        }
        if bytes >= 1024 {
            return String(format: "%.0f KB", bytes / 1024)
        }
        return String(format: "%.0f B", bytes)
    }

    private func formatDateTime(_ raw: String) -> String {
        let t = raw.trimmingCharacters(in: .whitespaces)
        return t.count >= 16 ? String(t.prefix(16)) : t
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
                // 2026-12-15（第 106 轮）：对齐 Android 的 cohort 五段。
                // 后端 `service/cohort_advice.py` 逐项生成，字段缺失整段不显示。
                if let disclaimerTop = item.str("cohort_disclaimer"),
                   !disclaimerTop.isEmpty {
                    Text(RecordsCopy.cohortDisclaimer + "：" + disclaimerTop)
                        .font(.system(size: 9))
                        .foregroundStyle(Tokens.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                cohortBlock(items)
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

    /// 逐项渲染「同类案例对比 / 趋势参考 / 如何控制 / 参考声明」。
    /// 对齐 Android `addCohortBlock`：字段缺失跳过，不显示空标题。
    @ViewBuilder
    private func cohortBlock(_ items: [[String: Any]]) -> some View {
        ForEach(Array(items.prefix(8).enumerated()), id: \.offset) { _, item in
            let name = item.str("name") ?? item.str("label") ?? item.str("item") ?? ""
            let comparison = item.str("population_comparison") ?? ""
            let trend = item.str("trend_outlook") ?? ""
            let control = item.str("control_guidance") ?? ""
            let disclaimer = item.str("cohort_disclaimer") ?? ""
            let evidence = item.str("cohort_evidence") ?? ""
            if !(comparison.isEmpty && trend.isEmpty && control.isEmpty
                 && disclaimer.isEmpty && evidence.isEmpty) {
                VStack(alignment: .leading, spacing: 3) {
                    if !name.isEmpty {
                        Text(name)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Tokens.purpleDeep)
                    }
                    cohortLine(RecordsCopy.cohortComparison, comparison)
                    cohortLine(RecordsCopy.cohortTrend, trend)
                    cohortLine(RecordsCopy.cohortControl, control)
                    cohortLine(RecordsCopy.cohortEvidence, evidence)
                    if !disclaimer.isEmpty {
                        Text(RecordsCopy.cohortDisclaimer + "：" + disclaimer)
                            .font(.system(size: 9))
                            .foregroundStyle(Tokens.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 2)
            }
        }
    }

    @ViewBuilder
    private func cohortLine(_ label: String, _ body: String) -> some View {
        if !body.isEmpty {
            Text(label + "：" + body)
                .font(.system(size: 11))
                .foregroundStyle(Tokens.ink)
                .fixedSize(horizontal: false, vertical: true)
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

    /// 拉取文档原文（对齐 Android：`GET /api/v1/records/documents/{id}` 取 `raw_text`）。
    @MainActor
    private func loadReportText(_ docId: String) async {
        defer { loadingDocId = nil }
        do {
            let data = try await APIClient.payload(
                "/api/v1/records/documents/\(docId)",
                token: session.token, language: session.language)
            let dict = APIClient.dict(data)
            let title = dict.str("title") ?? dict.str("file_name") ?? "报告原文"
            let text = dict.str("raw_text") ?? dict.str("text") ?? ""
            reportTextView = ReportTextPayload(title: title, text: text)
        } catch {
            errorText = error.localizedDescription
        }
    }

    /// 重新解析文档（对齐 Android `reparseDocument(id, force)`）。
    /// `force = true` 表示用户选择「仍然归档」，跳过姓名校验。
    @MainActor
    private func reparseDoc(_ docId: String, force: Bool) async {
        parsingDocumentId = docId
        parsePercent = 5
        defer { parsingDocumentId = "" }
        do {
            _ = try await APIClient.payload(
                // 2026-12-15（第 166 轮）：后端没有 /reparse；
                // 对齐 Android `reparseCheckup`（RecordsCenterActivity:1910）用 /parse。
                "/api/v1/records/documents/\(docId)/parse",
                method: "POST",
                body: [:],
                token: session.token, language: session.language)
            message = "已提交重新解析，正在后台处理"
            await load()
        } catch {
            errorText = RecordsCopy.operationFailed + error.localizedDescription
        }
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

// MARK: - 报告原文（对齐 Android showReportTextDialog）

/// `sheet(item:)` 需要 Identifiable，用一个简单包装承载 (title, text)。
struct ReportTextPayload: Identifiable {
    let id = UUID()
    let title: String
    let text: String
}

struct ReportTextSheet: View {
    let title: String
    let text: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(text.isEmpty ? "暂无原文" : text)
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.ink)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
            }
            .navigationTitle(title.isEmpty ? "报告原文" : title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}

// MARK: - records 文案常量（逐字对齐 Android RecordsCenterActivity）
//
// 2026-12-15：补齐 48 条缺口中的高价值项。其余是城市名（成都/武汉）、
// 拼接片段（`\n\n最近指标：`）与调试串，不属于用户主流程文案。
enum RecordsCopy {
    // 加载失败
    static let operationFailed = "操作失败："

    // 空态
    static let noExamReports =
        "还没有体检报告；上传时选择「体检报告」会自动归档到这里。"

    // 分享
    static let shareArchive = "分享这份健康档案"
    /// 分享摘要的免责声明（Android 原文含前后换行，这里用独立行呈现）
    static let shareDisclaimer =
        "本摘要由灵动康养云自动生成，用于家庭健康管理与就医沟通参考，"
        + "不构成医疗诊断，不替代医生判断。"

    // 解析 / 归档
    static let reparsing = "正在重新解析，请稍候…"

    // 影像检查字段（Android 在体检分类卡里用到）
    static let imagingExam = "影像检查"
    static let imagingDiagnosis = "影像诊断"
    static let imagingFindings = "影像所见"
    static let collectedAt = "采集时间"
    static let receivedAt = "接收时间"
    static let reportedAt = "报告时间"
    static let sampledAt = "采样时间"
    // 2026-12-15（第 106 轮）：对齐 Android cohort_advice 五段 + 档案常用文案
    static let cohortComparison = "同类案例对比"
    static let cohortTrend = "趋势参考"
    static let cohortControl = "如何控制"
    static let cohortDisclaimer = "参考声明"
    static let cohortEvidence = "报告证据"
    static let medicalMeaning = "医学含义"
    static let keyRisks = "关键风险项"
    static let abnormalItems = "异常项："
    static let overallPrefix = "整体评估："
    static let pendingReview = "待核对"
    static let archiveFiles = "档案文件"
    static let dischargeSummary = "出院小结"
    static let labReport = "检验报告"
    static let creator = "创建者"
    static let refreshArchive = "刷新档案"
    static let reload = "重新加载"
    static let retry = "重试"
    static let gotIt = "知道了"
    static let archiving = "正在归档，请稍候…"
    static let uploadOk = "上传完成：成功"
    static let uploadFailed = "上传失败："
    static let fileTooLarge = "文件超过 20MB，请压缩后再上传"
    static let completeProfile = "去完善资料"
    static let careAdvice = "康养与复查建议"
    static let careConstitution = "康养体质"
}
