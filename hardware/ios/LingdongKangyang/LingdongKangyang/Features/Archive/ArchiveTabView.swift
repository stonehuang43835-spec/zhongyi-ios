import SwiftUI
import AVFoundation

/// 对照 Android `CareFragment`（1.5.17x）：
/// 健康档案头（姓名/本人·年龄·体质/完整度）→ 档案/体检/家人/设备 四段
/// → 档案：三项指标、最近体检、家庭空间、设备卡；其余段为对应列表与入口。
struct ArchiveTabView: View {
    @EnvironmentObject private var session: SessionStore

    enum Section: String, CaseIterable { case archive = "档案", checkups = "体检", family = "家人", devices = "设备" }

    @State private var section: Section = .archive
    @State private var dossier: [String: Any] = [:]
    @State private var summary: [String: Any] = [:]
    @State private var checkups: [[String: Any]] = []
    @State private var devices: [[String: Any]] = []
    @State private var loading = false
    @State private var overview: [String: Any] = [:]
    @State private var overviewLoading = false
    private let overviewSpeaker = AVSpeechSynthesizer()
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        header
                        profileCard
                        archiveSection
                        SectionTitle(title: "体检记录").padding(.top, 6)
                        checkupsSection
                        familySection
                        SectionTitle(title: "设备").padding(.top, 6)
                        devicesSection
                        archiveMoreCard
                        if let errorText { Banner(text: errorText) }
                        Text("档案数据与安卓、鸿蒙共用同一份；AI 解读仅作康养参考，不替代医生诊断。")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                    .padding(16)
                    .padding(.bottom, 96)
                }
                .refreshable { await reload() }
            }
            .navigationTitle(L10n.t("archive.title", session.language))
            .navigationBarTitleDisplayMode(.inline)
            .task { await reload() }
        }
    }

    // MARK: - 头部

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("MY CARE ARCHIVE")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(Tokens.purple)
                Text("健康档案")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Tokens.ink)
            }
            Spacer()
            NavigationLink { AvatarView() } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 15))
                    .foregroundStyle(Tokens.ink)
                    .frame(width: 38, height: 38)
                    .background(Tokens.card)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Tokens.border, lineWidth: 1))
            }
        }
    }

    private var profileCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 14) {
                    Text(String(memberName.prefix(1)))
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(Tokens.purple)
                        .frame(width: 68, height: 68)
                        .background(Tokens.purpleSoft.opacity(0.6))
                        .clipShape(Circle())
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(memberName)的康养档案")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Tokens.ink)
                        Text(profileMeta)
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                    }
                    Spacer()
                }
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Tokens.border)
                        Capsule().fill(Tokens.purple)
                            .frame(width: proxy.size.width * CGFloat(completeness) / 100)
                    }
                }
                .frame(height: 6)
                HStack {
                    Text("档案完整度")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                    Spacer()
                    Text("\(completeness)%")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                }
            }
        }
    }

    private var segmentRow: some View {
        SegmentPills(items: Section.allCases.map { ($0, sectionTitle($0)) }, selection: $section)
    }

    // MARK: - 档案段

    private func sectionTitle(_ item: Section) -> String {
        switch item {
        case .archive: return L10n.t("archive.tab.archive", session.language)
        case .checkups: return L10n.t("archive.tab.checkups", session.language)
        case .family: return L10n.t("archive.tab.family", session.language)
        case .devices: return L10n.t("archive.tab.devices", session.language)
        }
    }

    private var archiveSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            overviewCard
            metricTiles
        }
    }

    private var metricTiles: some View {
        HStack(spacing: 10) {
            NavigationLink { MetricDetailView(metric: .bloodPressure) } label: {
                metricTile("血压", bloodPressureText, "mmHg", "heart.text.square.fill")
            }
            .buttonStyle(.plain)
            NavigationLink { MetricDetailView(metric: .sleep) } label: {
                metricTile("睡眠", sleepText, "h", "moon.zzz.fill")
            }
            .buttonStyle(.plain)
            NavigationLink { MetricDetailView(metric: .steps) } label: {
                metricTile("步数", stepsText, "步", "figure.walk")
            }
            .buttonStyle(.plain)
        }
    }

    private func metricTile(_ title: String, _ value: String, _ unit: String, _ icon: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundStyle(Tokens.purple)
            Text(value)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Tokens.ink)
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(Tokens.sub)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Tokens.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Tokens.border, lineWidth: 1))
    }

    private var overviewCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center) {
                    SectionTitle(title: "健康概览")
                    Spacer()
                    Button { speakOverview() } label: {
                        Text("语音").font(.system(size: 10)).foregroundStyle(Tokens.purple)
                    }
                    .buttonStyle(.plain)
                    Button {
                        Task { await loadOverview(memberId: session.memberId ?? "") }
                    } label: {
                        Text("刷新").font(.system(size: 10)).foregroundStyle(Tokens.purple)
                    }
                    .buttonStyle(.plain)
                }
                if overviewLoading && overview.isEmpty { LoadingBar() }
                let summaryText = overviewText("summary")
                if !summaryText.isEmpty {
                    Text(summaryText)
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(overviewText("score").isEmpty ? "--" : overviewText("score"))
                        .font(.system(size: 30, weight: .medium))
                        .foregroundStyle(Tokens.purpleDeep)
                    Text("分")
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                    let label = overviewText("score_label").isEmpty ? overviewText("label") : overviewText("score_label")
                    if !label.isEmpty {
                        Text(label).font(.system(size: 10)).foregroundStyle(Tokens.sub)
                    }
                }
                let dimensions = overviewList("dimensions")
                if !dimensions.isEmpty {
                    Text(dimensions.joined(separator: "　"))
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                let strengths = overviewList("strengths")
                if !strengths.isEmpty {
                    Text("健康优势\n" + strengths.joined(separator: "\n"))
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.green)
                        .fixedSize(horizontal: false, vertical: true)
                }
                let weaknesses = overviewList("weaknesses")
                if !weaknesses.isEmpty {
                    Text("需要留意\n" + weaknesses.joined(separator: "\n"))
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.hermes)
                        .fixedSize(horizontal: false, vertical: true)
                }
                let recommendations = overviewList("recommendations")
                if !recommendations.isEmpty {
                    Text("建议\n" + recommendations.joined(separator: "\n"))
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.purpleDeep)
                        .fixedSize(horizontal: false, vertical: true)
                }
                let disclaimer = overviewText("disclaimer")
                if !disclaimer.isEmpty {
                    Text(disclaimer)
                        .font(.system(size: 8))
                        .foregroundStyle(Tokens.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                NavigationLink { HealthStatusLoaderView() } label: {
                    Text("查看健康分与 AI 解读")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purpleDeep)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 40)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func overviewText(_ key: String) -> String {
        if let value = overview[key] as? String { return value }
        if let value = overview[key] as? Int { return String(value) }
        if let value = overview[key] as? Double { return String(Int(value)) }
        if let value = overview[key] as? NSNumber { return value.stringValue }
        return ""
    }

    private func overviewList(_ key: String) -> [String] {
        guard let rows = overview[key] as? [Any] else { return [] }
        return rows.compactMap { row -> String? in
            if let text = row as? String { return text }
            if let dict = row as? [String: Any] {
                let name = (dict["name"] as? String) ?? (dict["title"] as? String) ?? ""
                let score = dict["score"].map { "\($0)" } ?? ""
                if name.isEmpty { return score.isEmpty ? nil : score }
                return score.isEmpty ? name : "\(name) · \(score)"
            }
            return nil
        }
    }

    @MainActor
    private func loadOverview(memberId: String) async {
        guard !memberId.isEmpty else { return }
        overviewLoading = true
        defer { overviewLoading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/records/members/\(memberId)/health-overview?refresh=true",
                token: session.token,
                language: session.language
            ))
            if !data.isEmpty { overview = data }
        } catch {
            // 概览失败不阻断档案页；保留占位，用户可点「刷新」重试
        }
    }

    private func speakOverview() {
        let score = overviewText("score")
        let summary = overviewText("summary")
        let parts = [score.isEmpty ? "" : "健康分 \(score) 分", summary].filter { !$0.isEmpty }
        guard !parts.isEmpty else { return }
        if overviewSpeaker.isSpeaking {
            overviewSpeaker.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: parts.joined(separator: "，"))
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        overviewSpeaker.speak(utterance)
    }

    private var latestCheckupCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionTitle(title: "最近体检")
                    Spacer()
                    NavigationLink { FamilyRecordsView() } label: {
                        Text("+ 添加")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Tokens.purple)
                    }
                }
                if let latest = checkups.first {
                    HStack(spacing: 10) {
                        IconCircle(systemName: "doc.text.fill", tint: Tokens.green, size: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(latest.str("title") ?? "体检记录")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Tokens.ink)
                            Text([latest.str("date")?.prefix(10).description, latest.str("institution") ?? latest.str("hospital")]
                                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                        }
                        Spacer()
                        Text("已归档")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                } else {
                    Text("还没有体检记录，点右上「+ 添加」上传。")
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                }
            }
        }
    }

    private var familyCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "家庭空间")
                Text("家庭成员共用一份档案体系，可管理家人档案与权限。")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                NavigationLink { FamilyView() } label: {
                    Text("管理家人档案")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(Tokens.purpleSoft.opacity(0.45))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var deviceCard: some View {
        HeroCard {
            NavigationLink { DevicesView() } label: {
                HStack(spacing: 10) {
                    IconCircle(systemName: "applewatch", tint: Tokens.purple, size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(devices.first?.str("display_name") ?? "康养设备")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Tokens.ink)
                        Text(deviceStatusText)
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                    Spacer()
                    Text("管理")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 其他段

    private var checkupsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if checkups.isEmpty {
                HeroCard { EmptyState(icon: "list.bullet.rectangle", title: "还没有体检记录", message: "在记录中心上传报告后会出现在这里。") }
            } else {
                ForEach(Array(checkups.enumerated()), id: \.offset) { _, item in
                    NavigationLink {
                        CheckupDetailView(checkup: item)
                    } label: {
                        HeroCard {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.str("title") ?? "体检记录")
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(Tokens.ink)
                                    Text(item.str("date")?.prefix(10).description ?? "")
                                        .font(.system(size: 11))
                                        .foregroundStyle(Tokens.sub)
                                }
                                Spacer()
                                Chip(text: item.str("doc_type") == "report" ? "检查报告" : "体检", tint: Tokens.purple)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var familySection: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "家人")
                Text("邀请家人加入、审批加入申请，与安卓/鸿蒙同源。")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                NavigationLink { FamilyView() } label: {
                    Text("进入家庭空间")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(Tokens.purpleSoft.opacity(0.45))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var devicesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if devices.isEmpty {
                HeroCard { EmptyState(icon: "externaldrive", title: "还没有绑定设备", message: "在「设备与数据」里生成配对码或查看同步状态。") }
            } else {
                ForEach(Array(devices.enumerated()), id: \.offset) { _, device in
                    HeroCard {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(device.str("display_name") ?? "穿戴设备")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(Tokens.ink)
                                Text(device.str("status") == "revoked" ? "已解绑" : "已连接")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                            }
                            Spacer()
                            NavigationLink { DevicesView() } label: {
                                Text("管理").font(.system(size: 12)).foregroundStyle(Tokens.purple)
                            }
                        }
                    }
                }
            }
        }
    }

    private var archiveMoreCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "更多档案视图")
                HStack(spacing: 10) {
                    NavigationLink { HealthArchiveView() } label: {
                        archiveMoreLink(icon: "clock.arrow.circlepath", title: "历史记录", subtitle: "每日 / 时间线")
                    }
                    .buttonStyle(.plain)
                    NavigationLink { FollowUpPlanView() } label: {
                        archiveMoreLink(icon: "chart.line.uptrend.xyaxis", title: "趋势与复查", subtitle: "指标变化 / 下次复查")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func archiveMoreLink(icon: String, title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundStyle(Tokens.purple)
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Tokens.ink)
            Text(subtitle)
                .font(.system(size: 10))
                .foregroundStyle(Tokens.sub)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Tokens.lavender)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - 取值

    private var memberName: String {
        dossier.str("name") ?? dossier.obj("member").str("name") ?? "家庭成员"
    }

    private var profileMeta: String {
        let profile = dossier.obj("profile")
        let basic = profile.obj("basic_info")
        var parts = ["本人"]
        if let age = basic.integer("age") ?? dossier.integer("age") { parts.append("\(age) 岁") }
        if let constitution = profile.str("constitution"), !constitution.isEmpty { parts.append(constitution) }
        return parts.joined(separator: " · ")
    }

    private var completeness: Int {
        let profile = dossier.obj("profile")
        var filled = 0
        let checks: [Bool] = [
            profile.str("basic_info") != nil || dossier.integer("age") != nil,
            !(profile.str("allergies") ?? "").isEmpty,
            !(profile.str("medications") ?? "").isEmpty,
            !(profile.str("past_history") ?? "").isEmpty,
            !(profile.str("lifestyle") ?? "").isEmpty,
            !checkups.isEmpty
        ]
        for ok in checks where ok { filled += 1 }
        return Int((Double(filled) / Double(checks.count) * 100).rounded())
    }

    private var bloodPressureText: String {
        summary.obj("types").obj("blood_pressure").wearableLatestText ?? "--"
    }

    private var sleepText: String {
        let node = summary.obj("types").obj("sleep")
        if let night = node.num("sleep_night_hours"), night > 0 {
            return night == night.rounded() ? String(Int(night)) : String(format: "%.1f", night)
        }
        return valueText(node)
    }

    private var stepsText: String {
        valueText(summary.obj("types").obj("steps"))
    }

    private func valueText(_ node: [String: Any]) -> String {
        node.wearableLatestText ?? "--"
    }

    private var deviceStatusText: String {
        guard let first = devices.first else { return "未绑定设备" }
        let status = first.str("status") ?? ""
        return status == "revoked" ? "已解绑" : "已连接 · 数据随同步更新"
    }

    @MainActor
    private func reload() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            async let dossierData = session.api.dossier(memberId: memberId)
            async let summaryData = session.api.wearableSummary(memberId: memberId, days: 7)
            async let checkupData = session.api.checkups(memberId: memberId)
            async let deviceData = session.api.devices(memberId: memberId)
            dossier = (try? await dossierData) ?? [:]
            summary = (try? await summaryData) ?? [:]
            checkups = (try? await checkupData) ?? []
            devices = (try? await deviceData) ?? []
            await loadOverview(memberId: memberId)
            errorText = nil
        }
    }
}
