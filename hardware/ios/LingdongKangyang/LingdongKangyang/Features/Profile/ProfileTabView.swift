import SwiftUI

struct ProfileTabView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var membership: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?
    @State private var showLanguage = false
    @State private var elderMode = false

    private let languages: [(String, String)] = [
        ("zh-CN", "简体中文"), ("en", "English"), ("th", "ไทย"), ("vi", "Tiếng Việt"),
        ("id", "Bahasa Indonesia"), ("ms", "Bahasa Melayu"), ("fil", "Filipino"),
        ("km", "ខ្មែរ"), ("lo", "ລາວ"), ("my", "မြန်မာ")
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        accountCard
                        membershipCard
                        menuCard
                        if let errorText { Banner(text: errorText) }
                        Button("退出登录") { session.logout() }
                            .font(.system(size: 15))
                            .foregroundStyle(Tokens.hermes)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .padding(16)
                    .padding(.bottom, 96)
                }
            }
            .navigationTitle(L10n.t("profile.title", session.language))
            .navigationBarTitleDisplayMode(.inline)
            .task { await loadMembership() }
            .sheet(isPresented: $showLanguage) {
                languageSheet
            }
        }
    }

    private var accountCard: some View {
        HeroCard {
            HStack(spacing: 12) {
                IconCircle(systemName: "person.fill", tint: Tokens.purple, size: 52)
                VStack(alignment: .leading, spacing: 4) {
                    Text(session.memberId ?? "未登录")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Text("与安卓、鸿蒙共用同一账号与档案")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                }
                Spacer()
            }
        }
    }

    private var membershipCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "会员与额度", action: "查看") {}
                if loading && membership.isEmpty {
                    LoadingBar()
                } else if membership.isEmpty {
                    Text("暂未获取到会员信息")
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(membershipRows, id: \.0) { row in
                        HStack {
                            Text(row.0).font(.system(size: 13)).foregroundStyle(Tokens.sub)
                            Spacer()
                            Text(row.1).font(.system(size: 14, weight: .medium)).foregroundStyle(Tokens.ink)
                        }
                    }
                }
            }
        }
    }

    private var menuCard: some View {
        HeroCard {
            VStack(spacing: 0) {
                navRow("会员与额度", "crown", "套餐 / 次数", MembershipView())
                Divider().background(Tokens.border)
                navRow("语音记录", "waveform", "一句话上报", VoiceCommandView())
                Divider().background(Tokens.border)
                navRow("家庭", "person.2", "邀请 / 成员 / 审批", FamilyView())
                Divider().background(Tokens.border)
                navRow("预警", "bell", "风险与提醒", AlertsView())
                Divider().background(Tokens.border)
                navRow("分享成果卡", "square.and.arrow.up", "生成健康卡", ShareCardView())
                Divider().background(Tokens.border)
                navRow("康养教练", "stethoscope", "在线指导", CoachesView())
                Divider().background(Tokens.border)
                navRow("我的咨询", "bubble.left.and.bubble.right", "问答记录", CoachConsultationsView())
                Divider().background(Tokens.border)
                navRow("全部服务", "square.grid.2x2", "功能总入口", ServiceHubView())
                Divider().background(Tokens.border)
                navRow("邀请有礼", "gift", "邀请码与奖励", ReferralView())
                Divider().background(Tokens.border)
                navRow("更换头像", "person.crop.circle", "同步到家庭视图", AvatarView())
                Divider().background(Tokens.border)
                navRow("临床工具", "cross.case", "分诊 / 用药 / 量表", ClinicalToolsView())
                Divider().background(Tokens.border)
                navRow("女性健康", "heart.text.square", "筛查建议", WomenHealthView())
                Divider().background(Tokens.border)
                navRow("心电测量", "waveform.path.ecg", "需穿戴 SDK", ECGView())
                Divider().background(Tokens.border)
                navRow("隐私与数据", "lock.shield", "导出 / 删除", PrivacyView())
                Divider().background(Tokens.border)
                navRow("后台监测", "bell.badge", "久坐 / 预警 / 问候", MonitorSettingsView())
                Divider().background(Tokens.border)
                navRow("历史问询", "clock.arrow.circlepath", "过往对话", ConversationHistoryView())
                Divider().background(Tokens.border)
                navRow("智能穿戴", "applewatch", "连接戒指/手环后自动同步", DevicesView())
                Divider().background(Tokens.border)
                navRow("设备与数据", "externaldrive", "绑定、同步、能力矩阵", DevicesView())
                Divider().background(Tokens.border)
                navRow("舌象记录", "camera.macro", "拍摄与历史", TongueView())
                Divider().background(Tokens.border)
                navRow("知情同意", "checkmark.shield", "健康咨询授权", ConsentView())
                Divider().background(Tokens.border)
                Button { showLanguage = true } label: {
                    rowContent("语言", "globe", currentLanguageName)
                }
                Divider().background(Tokens.border)
                Button { elderMode.toggle() } label: {
                    rowContent("长辈模式", "textformat.size.larger", elderMode ? "已开启" : "关闭")
                }
                Divider().background(Tokens.border)
                navRow("关于", "info.circle", "版本与政策", AboutView())
            }
        }
    }

    private func navRow<Destination: View>(
        _ title: String,
        _ icon: String,
        _ trailing: String,
        _ destination: Destination
    ) -> some View {
        NavigationLink { destination } label: {
            rowContent(title, icon, trailing)
        }
        .buttonStyle(.plain)
    }

    private func menuRow(_ title: String, _ icon: String, _ trailing: String) -> some View {
        rowContent(title, icon, trailing)
    }

    private func rowContent(_ title: String, _ icon: String, _ trailing: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15))
                .foregroundStyle(Tokens.purple)
                .frame(width: 24)
            Text(title).font(.system(size: 15)).foregroundStyle(Tokens.ink)
            Spacer()
            Text(trailing).font(.system(size: 12)).foregroundStyle(Tokens.sub)
            Image(systemName: "chevron.right").font(.system(size: 11)).foregroundStyle(Tokens.sub.opacity(0.6))
        }
        .padding(.vertical, 12)
    }

    private var languageSheet: some View {
        NavigationStack {
            List(languages, id: \.0) { item in
                Button {
                    session.setLanguage(item.0)
                    showLanguage = false
                } label: {
                    HStack {
                        Text(item.1).foregroundStyle(Tokens.ink)
                        Spacer()
                        if session.language == item.0 {
                            Image(systemName: "checkmark").foregroundStyle(Tokens.purple)
                        }
                    }
                }
            }
            .navigationTitle("语言")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var currentLanguageName: String {
        languages.first(where: { $0.0 == session.language })?.1 ?? "简体中文"
    }

    private var membershipRows: [(String, String)] {
        var rows: [(String, String)] = []
        if let plan = membership.str("plan_name") ?? membership.str("plan") { rows.append(("套餐", plan)) }
        if let status = membership.str("status") { rows.append(("状态", MembershipText.status(status))) }
        if let expire = membership.str("expires_at") { rows.append(("到期", String(expire.prefix(10)))) }
        if let balance = membership.integer("token_balance") ?? membership.integer("remaining_tokens") {
            rows.append(("剩余次数", "\(balance)"))
        }
        return rows
    }

    @MainActor
    private func loadMembership() async {
        guard session.isLoggedIn else { return }
        loading = true
        defer { loading = false }
        do {
            membership = try await session.api.membershipStatus()
        } catch {
            errorText = error.localizedDescription
        }
    }
}


