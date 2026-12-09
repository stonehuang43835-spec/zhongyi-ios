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

    init(initialTab: Tab = .exams) {
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            VStack(spacing: 10) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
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
        } catch {
            errorText = error.localizedDescription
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
