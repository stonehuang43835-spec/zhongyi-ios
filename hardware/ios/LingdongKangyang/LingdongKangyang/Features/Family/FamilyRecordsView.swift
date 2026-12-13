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
        .fileImporter(isPresented: $importing,
                      allowedContentTypes: [.pdf, .image, .plainText],
                      allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    Task { await upload(url) }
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
            guard let first = families.first as? [String: Any], let familyId = first.str("id") else {
                members = []
                return
            }
            let detail = APIClient.dict(try await APIClient.payload(
                "/api/v1/records/families/\(familyId)",
                token: session.token,
                language: session.language
            ))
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
        } catch {
            errorText = error.localizedDescription
        }
    }
}
