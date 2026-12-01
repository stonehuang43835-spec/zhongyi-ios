import SwiftUI

struct ArchiveTabView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var dossier: [String: Any] = [:]
    @State private var overview: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?

    private let sections: [(title: String, icon: String, subtitle: String, done: Bool)] = [
        ("完整档案", "archivebox", "日/周/月/年归档", true),
        ("基本信息", "person.text.rectangle", "年龄/性别/身高体重/紧急联系人", true),
        ("今日上报", "square.and.pencil", "三餐、症状、用药、活动", false),
        ("人物画像", "wand.and.stars", "AI 画像与偏好", false),
        ("目标任务", "target", "健康目标与随访任务", true),
        ("检验趋势", "chart.xyaxis.line", "历次指标对比与复查计划", false),
        ("设备与数据", "externaldrive", "穿戴设备、同步与能力", true),
        ("舌象记录", "camera.macro", "舌象拍摄与历史", true),
        ("体检记录", "list.bullet.rectangle", "体检与检查报告", true),
        ("健康文档", "folder", "处方、病历、疫苗等", true),
        ("时间线", "clock.arrow.circlepath", "档案变更与就诊事件", true),
        ("待确认", "checkmark.seal", "AI 从对话中提取的档案更新", false)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        heroCard
                        overviewCard
                        sectionsCard
                        if let errorText { Banner(text: errorText) }
                        Text("档案数据与安卓、鸿蒙共用同一份；AI 解读仅作康养参考，不替代医生诊断。")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                    .padding(16)
                    .padding(.bottom, 96)
                }
                .refreshable { await reload(force: true) }
            }
            .navigationTitle(L10n.t("archive.title", session.language))
            .navigationBarTitleDisplayMode(.inline)
            .task { await reload(force: false) }
        }
    }

    private var heroCard: some View {
        HeroCard {
            HStack(spacing: 12) {
                IconCircle(systemName: "person.crop.circle.fill", tint: Tokens.purple, size: 54)
                VStack(alignment: .leading, spacing: 4) {
                    Text(memberName)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Text(roleLabel)
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                }
                Spacer()
            }
        }
    }

    private var overviewCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(title: L10n.t("archive.overview", session.language))
                if loading && overview.isEmpty {
                    LoadingBar()
                } else {
                    HStack(alignment: .center, spacing: 14) {
                        VStack(spacing: 2) {
                            Text(overview.integer("score").map(String.init) ?? "--")
                                .font(.system(size: 34, weight: .bold))
                                .foregroundStyle(scoreTone)
                            Text(overview.str("score_label") ?? "暂无评分")
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                        }
                        .frame(width: 92)
                        VStack(alignment: .leading, spacing: 6) {
                            if let cap = overview.str("risk_cap"), !cap.isEmpty {
                                Chip(text: "风险封顶 \(cap)", tint: Tokens.hermes)
                            }
                            Text(overview.str("score_delta_note") ?? "按风险优先口径计算，数据不足不虚高。")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    NavigationLink {
                        HealthStatusView(overview: overview)
                    } label: {
                        HStack {
                            Text(L10n.t("archive.viewHealth", session.language))
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Tokens.purple)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.purple.opacity(0.7))
                        }
                    }
                }
            }
        }
    }

    private var sectionsCard: some View {
        HeroCard {
            VStack(spacing: 0) {
                ForEach(Array(sections.enumerated()), id: \.offset) { index, item in
                    NavigationLink {
                        destination(for: item.0, subtitle: item.2)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: item.1)
                                .font(.system(size: 15))
                                .foregroundStyle(Tokens.purple)
                                .frame(width: 26)
                            Text(item.0)
                                .font(.system(size: 15))
                                .foregroundStyle(Tokens.ink)
                            Spacer()
                            Text(item.3 ? L10n.t("status.done", session.language) : L10n.t("status.pending", session.language))
                                .font(.system(size: 11))
                                .foregroundStyle(item.3 ? Tokens.green : Tokens.sub)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub.opacity(0.6))
                        }
                        .padding(.vertical, 11)
                    }
                    if index < sections.count - 1 {
                        Divider().background(Tokens.border)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func destination(for title: String, subtitle: String) -> some View {
        switch title {
        case "完整档案":
            HealthArchiveView()
        case "基本信息":
            OnboardingView()
        case "目标任务":
            GoalsTasksView()
        case "设备与数据":
            DevicesView()
        case "舌象记录":
            TongueView()
        case "体检记录":
            RecordsCenterView(initialTab: .checkups)
        case "健康文档":
            RecordsCenterView(initialTab: .documents)
        case "时间线":
            RecordsCenterView(initialTab: .timeline)
        default:
            ArchiveSectionView(title: title, subtitle: subtitle)
        }
    }

    private var memberName: String {
        dossier.str("name") ?? dossier.obj("member").str("name") ?? session.memberId ?? "家庭成员"
    }

    private var roleLabel: String {
        dossier.str("role_label") ?? (dossier.flag("is_creator") ? "创建者" : "家庭成员")
    }

    private var scoreTone: Color {
        guard let score = overview.integer("score") else { return Tokens.ink }
        if score >= 80 { return Tokens.green }
        if score >= 60 { return Tokens.purple }
        return Tokens.hermes
    }

    @MainActor
    private func reload(force: Bool) async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        let api = session.api
        do {
            async let dossierData = api.dossier(memberId: memberId)
            async let overviewData = api.healthOverview(memberId: memberId, refresh: force)
            dossier = try await dossierData
            overview = try await overviewData
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}

struct ArchiveSectionView: View {
    let title: String
    let subtitle: String

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            VStack(spacing: 10) {
                EmptyState(icon: "hammer", title: "\(title)待接入", message: subtitle)
                Text("该分栏按 docs/android-full-page-inventory.md 在后续提交实现。")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
            }
            .padding(24)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}


