import SwiftUI
import UniformTypeIdentifiers

/// iOS 家庭健康档案：对齐 Android `RecordsCenterActivity` 的家庭记录入口。
/// Windows 无 Xcode，未编译验证。
struct FamilyRecordsView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var members: [[String: Any]] = []
    @State private var selectedId = ""
    @State private var selectedName = ""
    @State private var checkups: [[String: Any]] = []
    @State private var documents: [[String: Any]] = []
    @State private var daily: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var checkupFilter = "all"
    @State private var docFilter = "all"
    @State private var expandedDailyKey = ""
    @State private var uploadType = "exam"
    @State private var importing = false
    @State private var uploading = false
    @State private var uploadMessage: String?
    /// 2026-12-13（IDENT-003）编辑成员信息弹窗。
    /// iOS 此前没有成员编辑入口（只能读档案），这里补齐到与 Android/Harmony 一致。
    @State private var showEditMember = false
    /// 2026-12-15：档案明细（用于「档案完整度」13 项判定）。
    /// Android 从 `/records/members/{id}` 的 `profile` 字段逐项判断。
    @State private var memberProfile: [String: Any] = [:]
    @State private var memberGender = ""
    @State private var memberBirth = ""
    /// 2026-12-15：分享相关（对齐 Android 三种分享）。
    @State private var healthOverview: [String: Any] = [:]
    @State private var inviting = false
    @State private var inviteCode = ""
    @State private var familyInviteLink: String?
    @State private var shareMessage: String?
    @State private var familyName = ""
    @State private var familyId = ""

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    if members.isEmpty && !loading {
                        HeroCard {
                            Text("还没有家庭成员，先去家庭管理创建/加入家庭。")
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                        }
                    }
                    if !members.isEmpty {
                        memberPicker
                        // 2026-12-13（IDENT-003）编辑成员信息入口（身份证/国籍/常驻地）。
                        // iOS 之前只有读档案，没有编辑，与 Android/Harmony 不一致。
                        if !selectedId.isEmpty {
                            GhostButton(title: "编辑成员信息", icon: "pencil") {
                                showEditMember = true
                            }
                        }
                    }
                    if loading {
                        HeroCard { LoadingBar() }
                    }
                    if let errorText {
                        Banner(text: errorText)
                        GhostButton(title: "重试", icon: "arrow.clockwise") {
                            Task { await loadMembers() }
                        }
                    }
                    if !selectedId.isEmpty && !loading {
                        // 2026-12-15：补「档案完整度」（对齐 Android `buildCompletenessCard`）。
                        // Android 是 13 项固定清单打分（(13-缺失)/13*100），
                        // 并列出每项缺失与补全提示；iOS 此前完全没有这一块。
                        completenessCard
                        // 2026-12-15：三种分享（对齐 Android shareMemberArchive /
                        // shareFamilyArchive / shareAppDownloadCard）
                        shareCard
                        uploadCard
                        checkupSection
                        documentSection
                        dailySection
                    }
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("家庭健康档案")
        .navigationBarTitleDisplayMode(.inline)
        // 2026-12-15（第 146 轮）：对齐 Android `uploadDocumentsSequentially(uris)`
        // —— 支持多选、逐份上传。改前 `allowsMultipleSelection: false` 只能一个个传，
        // 且允许类型缺 Word/Excel/PPT/HTML（Android 文案：「支持 PDF、Word、Excel、
        // PPT、HTML、图片和文本」）。
        .fileImporter(isPresented: $importing,
                      allowedContentTypes: Self.uploadTypes,
                      allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls):
                if !urls.isEmpty {
                    Task { await uploadAll(urls) }
                }
            case .failure(let error):
                uploadMessage = "选择文件失败：\(error.localizedDescription)"
            }
        }
        .task { await loadMembers() }
        // 2026-12-13（IDENT-003）编辑成员信息：身份证号 / 国籍 / 常驻地城市
        .sheet(isPresented: $showEditMember) {
            if let current = members.first(where: { $0.str("id") == selectedId }) {
                EditMemberView(memberId: selectedId, member: current) {
                    Task { await reloadSelected() }
                }
            }
        }
    }

    /// 编辑保存后刷新当前成员数据（脱敏身份证、国籍、城市都要重新拉）。
    private func reloadSelected() async {
        await loadMembers()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("FAMILY RECORDS")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(Tokens.purple)
                    Text("家庭健康档案")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                }
                Spacer()
                NavigationLink { ElderLocationSettingsView() } label: {
                    Text("老人定位")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.purple)
                }
                .buttonStyle(.plain)
                NavigationLink { FamilyView() } label: {
                    Text("家庭管理")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.purple)
                }
                .buttonStyle(.plain)
            }
            Text("查看家庭成员的健康档案、体检记录与日常汇总。")
                .font(.system(size: 12))
                .foregroundStyle(Tokens.sub)
        }
    }

    private var memberPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(members.enumerated()), id: \.offset) { _, member in
                    let id = member.str("id") ?? ""
                    let name = member.str("name") ?? "家庭成员"
                    Button {
                        Task { await select(member) }
                    } label: {
                        Text(name)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(selectedId == id ? .white : Tokens.purple)
                            .padding(.horizontal, 12)
                            .frame(height: 34)
                            .background(selectedId == id ? Tokens.purple : Tokens.purpleSoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var filteredCheckups: [[String: Any]] {
        if checkupFilter == "risk" {
            return checkups.filter {
                let risk = $0.obj("analysis").str("risk_level") ?? ""
                return risk == "high" || risk == "medium"
            }
        }
        if checkupFilter == "abnormal" {
            return checkups.filter { checkup in
                checkup.listOfDicts("items").contains {
                    $0.flag("abnormal") || $0.str("flag") == "high" || $0.str("flag") == "low"
                }
            }
        }
        return checkups
    }

    private var filteredDocuments: [[String: Any]] {
        switch docFilter {
        case "parsed":
            return documents.filter {
                let status = ($0.str("status") ?? "").lowercased()
                return ["completed", "success", "parsed", "ready"].contains(status)
            }
        case "pending":
            return documents.filter {
                let status = ($0.str("status") ?? "").lowercased()
                return status.isEmpty || ["pending", "uploaded", "parsing"].contains(status)
            }
        case "failed":
            return documents.filter {
                let status = ($0.str("status") ?? "").lowercased()
                return ["failed", "error"].contains(status) || !(($0.str("error") ?? "").isEmpty)
            }
        default:
            return documents
        }
    }

    private var checkupSection: some View {
        let rows = filteredCheckups.map {
            "\($0.str("checkup_date") ?? "日期未知") · \($0.str("institution") ?? "未标注机构")"
        }
        let first = filteredCheckups.first
        return VStack(alignment: .leading, spacing: 8) {
            filterCard(title: "体检记录", rows: rows, empty: "该筛选下暂无体检/检查报告",
                       options: [("all", "全部"), ("risk", "高风险"), ("abnormal", "异常项")],
                       selection: $checkupFilter)
            if let first {
                NavigationLink { CheckupDetailView(checkup: first) } label: {
                    Text("查看最近一次体检详情")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(Tokens.purpleSoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var documentSection: some View {
        let rows = filteredDocuments.map {
            "\($0.str("title") ?? $0.str("file_name") ?? "未命名文档") · \($0.str("status") ?? "")"
        }
        let first = filteredDocuments.first
        return VStack(alignment: .leading, spacing: 8) {
            filterCard(title: "健康文档", rows: rows, empty: "该筛选下暂无健康文档",
                       options: [("all", "全部"), ("parsed", "已解析"), ("pending", "待解析"), ("failed", "失败")],
                       selection: $docFilter)
            if let first {
                NavigationLink { DocumentDetailView(document: first) } label: {
                    Text("查看最近一份文档详情")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(Tokens.purpleSoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func filterCard(title: String, rows: [String], empty: String,
                            options: [(String, String)], selection: Binding<String>) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                SectionTitle(title: "\(selectedName) · \(title)（\(rows.count)）")
                HStack(spacing: 6) {
                    ForEach(Array(options.enumerated()), id: \.offset) { _, item in
                        Button(item.1) { selection.wrappedValue = item.0 }
                            .font(.system(size: 11))
                            .foregroundStyle(selection.wrappedValue == item.0 ? .white : Tokens.purple)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(selection.wrappedValue == item.0 ? Tokens.purple : Tokens.purpleSoft)
                            .clipShape(Capsule())
                            .buttonStyle(.plain)
                    }
                }
                if rows.isEmpty {
                    Text(empty).font(.system(size: 11)).foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(rows.prefix(10).enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private var dailySection: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                SectionTitle(title: "\(selectedName) · 每日健康记录（\(daily.count)）")
                if daily.isEmpty {
                    Text("暂无每日汇总；当天记录会在 23:50 汇总后出现。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(daily.enumerated()), id: \.offset) { _, item in
                        dailyRow(item)
                    }
                }
            }
        }
    }

    private func dailyRow(_ item: [String: Any]) -> some View {
        let key = dailyKey(item)
        return Button {
            expandedDailyKey = expandedDailyKey == key ? "" : key
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text("\(item.str("event_time") ?? "") · \(item.str("title") ?? "每日健康记录")")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.ink)
                if expandedDailyKey == key {
                    Text(item.str("summary") ?? "暂无摘要")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
    }

    private func dailyKey(_ item: [String: Any]) -> String {
        if let id = item.str("id"), !id.isEmpty { return id }
        return "\(item.str("event_time") ?? "")|\(item.str("title") ?? "")"
    }

    private var uploadCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "为 \(selectedName) 上传报告/文档")
                Picker("类型", selection: $uploadType) {
                    Text("体检报告").tag("exam")
                    Text("检查报告").tag("report")
                    Text("健康文档").tag("record")
                }
                .pickerStyle(.segmented)
                Button {
                    importing = true
                } label: {
                    Text(uploading ? "上传中…" : "选择文件上传")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(Tokens.purple)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(uploading)
                if let uploadMessage {
                    Text(uploadMessage)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
            }
        }
    }

    @MainActor
    /// 允许上传的文件类型（对齐 Android：「PDF、Word、Excel、PPT、HTML、图片和文本」）。
    private static var uploadTypes: [UTType] {
        var types: [UTType] = [.pdf, .image, .plainText, .html]
        for ext in ["doc", "docx", "xls", "xlsx", "ppt", "pptx"] {
            if let t = UTType(filenameExtension: ext), !types.contains(t) {
                types.append(t)
            }
        }
        return types
    }

    /// 顺序上传多份文件，最后汇总成功/失败数（对齐 Android 的计数口径）。
    private func uploadAll(_ urls: [URL]) async {
        guard !selectedId.isEmpty else { return }
        uploading = true
        uploadMessage = nil
        var okCount = 0
        var failCount = 0
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                _ = try await APIClient.uploadDocument(
                    memberId: selectedId,
                    fileData: data,
                    fileName: url.lastPathComponent,
                    docType: uploadType,
                    token: session.token,
                    language: session.language
                )
                okCount += 1
            } catch {
                failCount += 1
            }
        }
        uploading = false
        if urls.count == 1 {
            uploadMessage = okCount == 1
                ? "已上传 \(urls[0].lastPathComponent)"
                : "上传失败，请检查文件后重试"
        } else {
            uploadMessage = failCount == 0
                ? "上传完成：成功 \(okCount) 份"
                : "上传完成：成功 \(okCount) 份，失败 \(failCount) 份"
        }
        if okCount > 0 {
            await select(["id": selectedId, "name": selectedName])
        }
    }

    private func upload(_ url: URL) async {
        guard !selectedId.isEmpty else { return }
        uploading = true
        uploadMessage = nil
        defer { uploading = false }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            _ = try await APIClient.uploadDocument(
                memberId: selectedId,
                fileData: data,
                fileName: url.lastPathComponent,
                docType: uploadType,
                token: session.token,
                language: session.language
            )
            uploadMessage = "上传成功，正在刷新…"
            await select(["id": selectedId, "name": selectedName])
            uploadMessage = "已上传 \(url.lastPathComponent)"
        } catch {
            uploadMessage = "上传失败：\(error.localizedDescription)"
        }
    }

    private func section(_ title: String, items: [String], empty: String) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 5) {
                SectionTitle(title: "\(selectedName) · \(title)（\(items.count)）")
                if items.isEmpty {
                    Text(empty).font(.system(size: 11)).foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(items.prefix(10).enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    // MARK: 档案完整度（对齐 Android `buildCompletenessCard` / `completenessPercent`）

    /// Android 的 13 项完整度清单：`(项名, 是否已有, 补全提示)`。
    ///
    /// <p>判定口径与 Android 逐条对应：<br>
    /// ① 基本信息 = 姓名 且 (性别 或 生日) 且 (身高 或 体重 或 地址)<br>
    /// ②-⑪ 都看 `profile` 里对应字段是否非空<br>
    /// ⑫ 体检报告、⑬ 健康文档看列表是否非空</p>
    private var completenessItems: [(String, Bool, String)] {
        let profile = memberProfile
        let basicInfo = profile.obj("basic_info")

        func listHas(_ key: String) -> Bool {
            !profile.listOfDicts(key).isEmpty || !(profile.str(key) ?? "").isEmpty
        }
        func textHas(_ key: String) -> Bool {
            let raw = profile.str(key) ?? ""
            if !raw.isEmpty { return true }
            return !profile.listOfDicts(key).isEmpty
        }

        let nameOK = !selectedName.isEmpty && selectedName != "家庭成员"
        let genderOrBirth = !(memberGender.isEmpty) || !(memberBirth.isEmpty)
        let bodyInfo = !(basicInfo.str("height_cm") ?? "").isEmpty
            || !(basicInfo.str("weight_kg") ?? "").isEmpty
            || !(basicInfo.str("address") ?? "").isEmpty
        let basicOK = nameOK && genderOrBirth && bodyInfo

        return [
            ("基本信息", basicOK, "出生日期、性别、身高体重、地址"),
            ("康养体质", textHas("constitution"), "完成体质评估或填写体质类型"),
            ("过敏史", listHas("allergies"), "填写药物、食物等过敏原；无过敏可填“无”"),
            ("用药情况", listHas("medications"), "填写正在服用的药物和剂量"),
            ("既往史", listHas("past_history"), "填写既往疾病、手术史"),
            ("家族史", listHas("family_history"), "填写直系亲属重大疾病史"),
            ("手术史", listHas("surgeries"), "填写手术名称和时间"),
            ("疫苗接种", listHas("vaccinations"), "填写疫苗名称和接种时间"),
            ("生活方式", !profile.obj("lifestyle").isEmpty, "饮食、睡眠、运动、烟酒等"),
            ("补充剂", listHas("supplements"), "填写保健品、营养补充剂"),
            ("档案备注", textHas("notes"), "补充需要关注的情况"),
            ("体检报告", !checkups.isEmpty, "上传体检报告或手工录入体检"),
            ("健康文档", !documents.isEmpty, "上传病历、检查单、报告等"),
        ]
    }

    private var completenessPercent: Int {
        let items = completenessItems
        guard !items.isEmpty else { return 0 }
        let done = items.filter { $0.1 }.count
        return Int((Double(done) / Double(items.count) * 100).rounded())
    }

    private var completenessCard: some View {
        let items = completenessItems
        let missing = items.filter { !$0.1 }
        let percent = completenessPercent
        let tint = percent >= 80 ? Tokens.green
            : (percent >= 50 ? Tokens.purple : Tokens.hermes)
        return HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "\(selectedName) · 档案完整度")
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(percent)%")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(tint)
                    Text("已完成 \(items.count - missing.count) / \(items.count) 项")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                ProgressView(value: Double(percent), total: 100)
                    .tint(tint)

                if missing.isEmpty {
                    Text("档案已齐全，保持定期更新即可。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.green)
                } else {
                    Text("还差 \(missing.count) 项，补齐后 AI 建议会更准：")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                    ForEach(Array(missing.enumerated()), id: \.offset) { _, item in
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "circle")
                                .font(.system(size: 8))
                                .foregroundStyle(Tokens.hermes)
                                .padding(.top, 4)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.0)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Tokens.ink)
                                Text(item.2)
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 1)
                    }
                }
            }
        }
    }

    // MARK: 分享（对齐 Android 的三种分享）

    /// 成员档案摘要（对齐 Android `shareMemberArchive` 的文本格式）。
    private func memberArchiveText() -> String {
        var sb = "灵动康养云 · 健康档案摘要\n"
        sb += "成员：" + (selectedName.isEmpty ? "未命名" : selectedName)
        if !memberGender.isEmpty { sb += " · " + memberGender }
        if !memberBirth.isEmpty { sb += " · " + memberBirth }
        sb += "\n"
        sb += "体检记录：" + "\(checkups.count)" + " 份"
        sb += " · 健康文档：" + "\(documents.count)" + " 份\n"

        let overview = healthOverview
        let score = overview.integer("score") ?? 0
        if score > 0 {
            let label = overview.str("score_label") ?? overview.str("label") ?? ""
            sb += "\n综合健康分：" + "\(score)" + " 分"
            if !label.isEmpty { sb += "（" + label + "）" }
            let summary = overview.str("summary") ?? ""
            if !summary.isEmpty { sb += "\n" + summary }
            let weakness = overview.list("weaknesses").prefix(3).compactMap { $0 as? String }
            if !weakness.isEmpty { sb += "\n关注：" + weakness.joined(separator: "；") }
            sb += "\n"
        }
        sb += "\n档案完整度：\(completenessPercent)%（\(completenessItems.filter { $0.1 }.count)/13 项）\n"
        sb += "\n本摘要由灵动康养云自动生成，用于家庭健康管理与就医沟通参考，"
        sb += "不构成医疗诊断，不替代医生判断。\n"
        sb += "—— 灵动康养云"
        return sb
    }

    /// App 下载分享（对齐 Android `shareAppDownloadCard`）。
    private func appDownloadText() -> String {
        var sb = "灵动康养云 · 家庭健康档案\n"
        sb += "下载 App：" + serverBase + "/downloads/\n"
        sb += "家庭、成员与体检文件都集中在健康档案中，注册登录后即可查看。\n"
        sb += "\n本摘要用于家庭内部健康管理参考，不构成医疗诊断。"
        return sb
    }

    private var serverBase: String {
        // 与 Android `session.server()` 对齐：去掉末尾多余的 `/`
        var base = APIClient.baseURL.absoluteString
        while base.hasSuffix("/") { base.removeLast() }
        return base
    }

    private var shareCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "分享")
                Text("分享档案摘要给家人或医生；也可分享 App 下载入口。")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)

                ShareLink(item: memberArchiveText()) {
                    shareRow(icon: "doc.text", title: "分享成员档案摘要")
                }
                .buttonStyle(.plain)

                ShareLink(item: appDownloadText()) {
                    shareRow(icon: "arrow.down.app", title: "分享 App 下载入口")
                }
                .buttonStyle(.plain)

                if let inviteLink = familyInviteLink {
                    ShareLink(item: familyInviteText(inviteLink)) {
                        shareRow(icon: "person.badge.plus", title: "分享家庭邀请链接")
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        Task { await createFamilyInvite() }
                    } label: {
                        shareRow(icon: "qrcode", title: inviting ? "正在生成邀请…" : "生成家庭邀请链接")
                    }
                    .buttonStyle(.plain)
                    .disabled(inviting)
                }

                // 邀请生成结果提示（对齐 Android 的 toast）
                if let shareMessage {
                    Text(shareMessage)
                        .font(.system(size: 11))
                        .foregroundStyle(shareMessage.contains("失败") ? Tokens.hermes : Tokens.green)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func shareRow(icon: String, title: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundStyle(Tokens.purple)
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Tokens.ink)
            Spacer()
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 12))
                .foregroundStyle(Tokens.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
    }

    private func familyInviteText(_ link: String) -> String {
        var sb = "邀请你加入灵动康养云家庭「" + familyName + "」\n"
        sb += "邀请码：" + inviteCode + "\n"
        sb += "打开链接会自动匹配你手机该装的版本（鸿蒙 5.0 及以上装鸿蒙版，鸿蒙 4.x 和安卓装安卓版）：\n"
        sb += link + "\n"
        sb += "\n【重要】在微信里点开会拦下载，请点右上角「···」→「在浏览器打开」再下载。\n"
        sb += "\n（家庭健康档案摘要分享，不构成医疗诊断）"
        return sb
    }

    /// 对齐 Android `shareFamilyArchive`：`POST /invites` 拿 code，拼加入链接。
    @MainActor
    private func createFamilyInvite() async {
        inviting = true
        defer { inviting = false }
        var body: [String: Any] = [:]
        body["invite_type"] = "family"
        if !familyId.isEmpty { body["family_id"] = familyId }
        body["role"] = "user"
        body["max_uses"] = 1
        body["expires_days"] = 7
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/invites", method: "POST", body: body,
                token: session.token, language: session.language))
            inviteCode = data.str("code") ?? ""
            if inviteCode.isEmpty {
                shareMessage = "邀请码生成失败，请稍后重试"
            } else {
                familyInviteLink = serverBase + "/downloads/join.html?code=" + inviteCode
                shareMessage = "邀请链接已生成"
            }
        } catch {
            shareMessage = "邀请生成失败：" + error.localizedDescription
        }
    }

    @MainActor
    private func loadMembers() async {
        loading = true
        defer { loading = false }
        do {
            let families = APIClient.array(try await APIClient.payload(
                "/api/v1/records/families",
                token: session.token,
                language: session.language
            ))
            guard let first = families.first as? [String: Any],
                  let fid = first.str("id") else {
                members = []
                return
            }
            let detail = APIClient.dict(try await APIClient.payload(
                "/api/v1/records/families/\(fid)",
                token: session.token,
                language: session.language
            ))
            // 记录家庭名与 id，供分享邀请链接使用
            familyId = fid
            familyName = detail.str("name") ?? first.str("name") ?? ""
            members = detail.listOfDicts("members")
            if members.isEmpty { members = detail.listOfDicts("items") }
            if let member = members.first {
                await select(member)
            }
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func select(_ member: [String: Any]) async {
        guard let id = member.str("id"), !id.isEmpty else { return }
        selectedId = id
        selectedName = member.str("name") ?? "家庭成员"
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            checkups = try await session.api.checkups(memberId: id)
            documents = try await session.api.documents(memberId: id)
            let timeline = try await session.api.timeline(memberId: id)
            daily = timeline.filter { $0.str("event_type") == "daily_summary" }

            // 2026-12-15：拉档案明细，供「档案完整度」13 项判定
            let detail = APIClient.dict(try await APIClient.payload(
                "/api/v1/records/members/\(id)",
                token: session.token, language: session.language))
            memberProfile = detail.obj("profile")
            // 分享摘要需要综合健康分（对齐 Android `shareMemberArchive` 里的 health-overview）
            healthOverview = (try? await session.api.healthOverview(memberId: id)) ?? [:]
            let member = detail.obj("member")
            memberGender = member.str("gender") ?? ""
            memberBirth = member.str("birth_date") ?? ""
        } catch {
            errorText = error.localizedDescription
        }
    }
}
