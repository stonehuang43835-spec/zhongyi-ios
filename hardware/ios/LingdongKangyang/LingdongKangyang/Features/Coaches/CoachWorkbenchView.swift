import SwiftUI

/// 康养师工作台（iOS）——逐段对齐 Android `CoachMainActivity`（608 行）。
///
/// 结构（Android 用底部四 Tab + 概览页）：
/// ① 头部：头像首字 + 姓名 + 认证徽标 + 在线点 + 退出按钮
/// ② 同步卡：加载中 / 成功时间 / 失败 + 重试
/// ③ 工作台概览：待接咨询、进行中、待处理工单、逾期工单（四个统计卡）
/// ④ 空态提示「暂无待办，新的咨询或升级工单会出现在这里。」
/// ⑤ 工单概况卡（可点进工单页）
/// ⑥ 快捷入口：咨询工作台 / 升级工单 / 我的资料
/// ⑦ 退出登录 + 页脚免责
/// ⑧ 底部四 Tab：概览 / 咨询 / 工单 / 我的
///
/// 数据源（与 Android 完全一致，全部真实请求）：
/// - `GET /api/v1/professional/profile`
/// - `GET /api/v1/professional/consultations?limit=50`
/// - `GET /api/v1/clinical/escalations/stats?scope=all`
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct CoachWorkbenchView: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var model = CoachWorkbenchModel()

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        header
                        Text(L10n.t("coach.welcome", session.language))
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                            .padding(.top, 10)
                            .padding(.bottom, 12)
                            .fixedSize(horizontal: false, vertical: true)
                        syncCard
                        overviewSection
                        if model.showEmptyHint {
                            Text(L10n.t("coach.emptyHint", session.language))
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.muted)
                                .padding(.top, 10)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        escalationSummaryCard
                        SectionTitle(title: L10n.t("coach.shortcuts", session.language))
                            .padding(.top, 18)
                        quickEntries
                        logoutButton
                        footer
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 14)
                    .padding(.bottom, 24)
                }
                bottomBar
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { await model.load(session: session) }
    }

    // MARK: ① 头部

    private var header: some View {
        HStack(spacing: 12) {
            // 头像首字（对齐 Android bg_avatar + 姓名首字）
            Text(model.avatarLetter)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Tokens.purpleDeep)
                .frame(width: 52, height: 52)
                .background(Tokens.lavender)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 5) {
                Text(model.name)
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)

                HStack(spacing: 6) {
                    Text(model.certLabel(language: session.language))
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(model.certTone)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(model.certTone.opacity(0.14))
                        .clipShape(Capsule())

                    Circle()
                        .fill(model.online ? Tokens.green : Tokens.muted)
                        .frame(width: 7, height: 7)
                        .padding(.leading, 4)

                    Text(model.online
                         ? L10n.t("coach.online", session.language)
                         : L10n.t("coach.offline", session.language))
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                }
            }
            Spacer()

            Button {
                model.showLogoutConfirm = true
            } label: {
                Image(systemName: "rectangle.portrait.and.arrow.right")
                    .font(.system(size: 15))
                    .foregroundStyle(Tokens.hermes)
                    .frame(width: 42, height: 42)
                    .background(Tokens.card)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.t("coach.logout", session.language))
        }
        .confirmationDialog(L10n.t("coach.logout.title", session.language),
                            isPresented: $model.showLogoutConfirm,
                            titleVisibility: .visible) {
            Button(L10n.t("coach.logout.confirm", session.language), role: .destructive) {
                session.logout()
                model.didLogout = true
            }
            Button(L10n.t("common.cancel", session.language), role: .cancel) {}
        } message: {
            Text(L10n.t("coach.logout.message", session.language))
        }
    }

    // MARK: ② 同步卡

    private var syncCard: some View {
        HeroCard {
            HStack(spacing: 8) {
                if model.loading {
                    ProgressView().tint(Tokens.purple).scaleEffect(0.8)
                }
                Text(model.syncText(language: session.language))
                    .font(.system(size: 10))
                    .foregroundStyle(model.syncFailed ? Tokens.hermes : Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 6)
                if model.syncFailed {
                    Button {
                        Task { await model.load(session: session) }
                    } label: {
                        Text(L10n.t("coach.retry", session.language))
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Tokens.purpleDeep)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(Tokens.lavender)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: ③ 工作台概览

    private var overviewSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(title: L10n.t("coach.overview", session.language))
                .padding(.top, 18)
            HStack(spacing: 6) {
                statCard(L10n.t("coach.stat.pending", session.language),
                         L10n.t("coach.stat.pending.hint", session.language),
                         value: model.pendingConsultations, tint: Tokens.purple)
                statCard(L10n.t("coach.stat.active", session.language),
                         L10n.t("coach.stat.active.hint", session.language),
                         value: model.activeConsultations, tint: Tokens.green)
            }
            HStack(spacing: 6) {
                statCard(L10n.t("coach.stat.escOpen", session.language),
                         L10n.t("coach.stat.escOpen.hint", session.language),
                         value: model.escalationsOpen, tint: Tokens.hermes)
                statCard(L10n.t("coach.stat.escOverdue", session.language),
                         L10n.t("coach.stat.escOverdue.hint", session.language),
                         value: model.escalationsOverdue, tint: Tokens.hermes)
            }
        }
    }

    private func statCard(_ label: String, _ hint: String,
                          value: Int?, tint: Color) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 3) {
                Text(value.map(String.init) ?? "—")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(tint)
                Text(label)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                Text(hint)
                    .font(.system(size: 9))
                    .foregroundStyle(Tokens.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
        }
    }

    // MARK: ⑤ 工单概况卡

    private var escalationSummaryCard: some View {
        NavigationLink {
            CoachEscalationsManageView()
        } label: {
            HeroCard {
                HStack(spacing: 12) {
                    IconCircle(systemName: "sparkles", tint: Tokens.hermes)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.t("coach.escSummary", session.language))
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Tokens.ink)
                        Text(model.escalationSummary(language: session.language))
                            .font(.system(size: 10))
                            .foregroundStyle(Tokens.sub)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.muted)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("coach.escSummary.card")
        .padding(.top, 8)
    }

    // MARK: ⑥ 快捷入口

    private var quickEntries: some View {
        VStack(spacing: 8) {
            // 2026-12-14：给三个入口加 accessibilityIdentifier。
            // 原因：XCUITest 里这些卡片能查到（label 含标题+描述），
            // 但 isHittable 恒为 false，`tap()` 会抛 "Failed to not hittable"。
            // 加 identifier 后可精确定位到 NavigationLink 本身而非外层容器。
            NavigationLink { CoachConsultationsWorkbenchView() } label: {
                entryLabel(icon: "bubble.left.and.bubble.right.fill", tint: Tokens.purple,
                           title: L10n.t("coach.entry.consultations", session.language),
                           desc: L10n.t("coach.entry.consultations.desc", session.language))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("coach.entry.consultations")

            NavigationLink { CoachEscalationsManageView() } label: {
                entryLabel(icon: "sparkles", tint: Tokens.hermes,
                           title: L10n.t("coach.entry.escalations", session.language),
                           desc: L10n.t("coach.entry.escalations.desc", session.language))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("coach.entry.escalations")

            NavigationLink { CoachProfileEditView() } label: {
                entryLabel(icon: "person.fill", tint: Tokens.green,
                           title: L10n.t("coach.entry.profile", session.language),
                           desc: L10n.t("coach.entry.profile.desc", session.language))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("coach.entry.profile")
        }
    }

    private func entryLabel(icon: String, tint: Color,
                            title: String, desc: String) -> some View {
        HeroCard {
            HStack(spacing: 12) {
                IconCircle(systemName: icon, tint: tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                    Text(desc)
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.muted)
            }
        }
    }

    // MARK: ⑦ 退出 + 页脚

    private var logoutButton: some View {
        Button {
            model.showLogoutConfirm = true
        } label: {
            Text(L10n.t("coach.logout", session.language))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Tokens.hermes)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 42)
                .background(Tokens.hermes.opacity(0.12))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .padding(.top, 18)
    }

    private var footer: some View {
        Text(L10n.t("coach.footer", session.language))
            .font(.system(size: 9))
            .foregroundStyle(Tokens.muted)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 14)
            .padding(.bottom, 8)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: ⑧ 底部四 Tab

    private var bottomBar: some View {
        HStack(spacing: 0) {
            tabItem(icon: "house.fill", label: L10n.t("coach.tab.overview", session.language),
                    selected: true) {}
            tabItem(icon: "bubble.left.and.bubble.right.fill",
                    label: L10n.t("coach.tab.consultations", session.language),
                    selected: false) { model.activeTab = 1 }
            tabItem(icon: "sparkles", label: L10n.t("coach.tab.escalations", session.language),
                    selected: false) { model.activeTab = 2 }
            tabItem(icon: "person.fill", label: L10n.t("coach.tab.profile", session.language),
                    selected: false) { model.activeTab = 3 }
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .background(Tokens.card)
        .navigationDestination(isPresented: Binding(
            get: { model.activeTab != 0 },
            set: { if !$0 { model.activeTab = 0 } })) {
            switch model.activeTab {
            case 1: CoachConsultationsWorkbenchView()
            case 2: CoachEscalationsManageView()
            default: CoachProfileEditView()
            }
        }
    }

    private func tabItem(icon: String, label: String, selected: Bool,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 17))
                    .foregroundStyle(selected ? Tokens.purple : Tokens.muted)
                    .frame(width: 34, height: 30)
                    .background(selected ? Tokens.lavender : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                Text(label)
                    .font(.system(size: 10, weight: selected ? .bold : .regular))
                    .foregroundStyle(selected ? Tokens.purple : Tokens.muted)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 模型

@MainActor
final class CoachWorkbenchModel: ObservableObject {
    @Published var name = ""
    @Published var certStatus = "draft"
    @Published var certReason = ""
    @Published var online = false
    @Published var loading = false
    @Published var syncFailed = false
    @Published var lastSyncText = ""
    @Published var firstError = ""
    @Published var pendingConsultations: Int?
    @Published var activeConsultations: Int?
    @Published var escalationsOpen: Int?
    @Published var escalationsOverdue: Int?
    @Published var escalationTotal = 0
    @Published var escalationInProgress = 0
    @Published var escalationClosed = 0
    @Published var showLogoutConfirm = false
    @Published var activeTab = 0
    @Published var didLogout = false

    private var consultationTotal = -1
    private var escalationTotalForHint = -1

    var avatarLetter: String {
        let first = name.trimmingCharacters(in: .whitespaces).first
        return first.map(String.init) ?? "康"
    }

    var showEmptyHint: Bool {
        consultationTotal == 0 && escalationTotalForHint == 0 && !syncFailed && !loading
    }

    var certTone: Color {
        switch certStatus {
        case "approved": return Tokens.green
        case "pending": return Tokens.hermes
        case "rejected": return Tokens.hermes
        default: return Tokens.sub
        }
    }

    func certLabel(language: String) -> String {
        switch certStatus {
        case "approved": return L10n.t("coach.cert.approved", language)
        case "pending": return L10n.t("coach.cert.pending", language)
        case "rejected": return L10n.t("coach.cert.rejected", language)
        default: return L10n.t("coach.cert.draft", language)
        }
    }

    func syncText(language: String) -> String {
        if loading { return L10n.t("coach.syncing", language) }
        if syncFailed {
            let detail = firstError.isEmpty
                ? L10n.t("coach.networkFailed", language) : firstError
            return L10n.t("coach.syncFailed", language) + "：" + detail
        }
        if lastSyncText.isEmpty { return L10n.t("coach.synced", language) }
        return L10n.t("coach.syncedAt", language) + " " + lastSyncText
    }

    func escalationSummary(language: String) -> String {
        var text = L10n.t("coach.esc.total", language) + " \(escalationTotal) "
            + L10n.t("coach.esc.unit", language)
            + " · " + L10n.t("coach.esc.inProgress", language) + " \(escalationInProgress)"
            + " · " + L10n.t("coach.esc.closed", language) + " \(escalationClosed)"
        if (escalationsOverdue ?? 0) > 0 {
            text += " · " + L10n.t("coach.esc.overdue", language) + " \(escalationsOverdue ?? 0)"
        }
        return text
    }

    /// 三个真实请求并发（对齐 Android `load()`：pendingRequests = 3）。
    func load(session: SessionStore) async {
        guard let token = session.token, !token.isEmpty else { return }
        loading = true
        syncFailed = false
        firstError = ""
        defer { loading = false }

        let language = session.language
        async let profileTask = try? APIClient.payload(
            "/api/v1/professional/profile", token: token, language: language)
        async let consultationsTask = try? APIClient.payload(
            "/api/v1/professional/consultations?limit=50", token: token, language: language)
        async let escalationsTask = try? APIClient.payload(
            "/api/v1/clinical/escalations/stats?scope=all", token: token, language: language)

        let (profileRaw, consultationsRaw, escalationsRaw) =
            await (profileTask, consultationsTask, escalationsTask)

        if let profileRaw {
            applyProfile(APIClient.dict(profileRaw), session: session)
        } else {
            syncFailed = true
            if firstError.isEmpty { firstError = L10n.t("coach.profileFailed", language) }
            name = session.displayName.isEmpty ? L10n.t("coach.role", language) : session.displayName
        }

        if let consultationsRaw {
            applyConsultations(APIClient.dict(consultationsRaw))
        } else {
            syncFailed = true
            pendingConsultations = 0
            activeConsultations = 0
        }

        if let escalationsRaw {
            applyEscalations(APIClient.dict(escalationsRaw))
        } else {
            syncFailed = true
            escalationsOpen = 0
            escalationsOverdue = 0
        }

        if !syncFailed {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "HH:mm"
            lastSyncText = formatter.string(from: Date())
        }
    }

    /// 对齐 Android `applyProfile`：姓名回退顺序 = real_name → displayName → 「康养师」。
    private func applyProfile(_ data: [String: Any], session: SessionStore) {
        let profile = data.obj("profile").isEmpty ? data : data.obj("profile")
        var realName = (profile.str("real_name") ?? "").trimmingCharacters(in: .whitespaces)
        if realName.isEmpty {
            realName = session.displayName.trimmingCharacters(in: .whitespaces)
        }
        if realName.isEmpty || realName == "康养用户" {
            realName = L10n.t("coach.role", session.language)
        }
        name = realName
        certStatus = profile.str("status") ?? "draft"
        certReason = profile.str("rejection_reason") ?? ""
        online = profile.flag("is_online")
    }

    /// 对齐 Android `applyConsultations`：open 计待接，replied/in_progress 计进行中。
    private func applyConsultations(_ data: [String: Any]) {
        let items = data.listOfDicts("items")
        var open = 0
        var active = 0
        for item in items {
            switch item.str("status") ?? "open" {
            case "open": open += 1
            case "replied", "in_progress": active += 1
            default: break
            }
        }
        consultationTotal = items.count
        pendingConsultations = open
        activeConsultations = active
    }

    /// 对齐 Android `applyEscalations`：优先 `by_status`，回退顶层字段。
    private func applyEscalations(_ data: [String: Any]) {
        let byStatus = data.obj("by_status")
        let open = byStatus.isEmpty
            ? (data.integer("open") ?? 0) : (byStatus.integer("open") ?? 0)
        let inProgress = byStatus.isEmpty
            ? (data.integer("in_progress") ?? 0) : (byStatus.integer("in_progress") ?? 0)
        let closed = byStatus.isEmpty
            ? (data.integer("closed") ?? 0) : (byStatus.integer("closed") ?? 0)
        let overdue = data.integer("overdue") ?? 0
        let total = data.integer("total") ?? (open + inProgress + closed)
        escalationTotal = total
        escalationTotalForHint = total
        escalationInProgress = inProgress
        escalationClosed = closed
        escalationsOpen = open
        escalationsOverdue = overdue
    }
}
