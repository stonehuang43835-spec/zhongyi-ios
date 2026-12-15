import SwiftUI

struct ProfileTabView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var membership: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?
    @State private var showLanguage = false
    @State private var showSafety = false
    @State private var showLogout = false
    @AppStorage("greeting_voice_enabled") private var greetingVoice = true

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
                    VStack(alignment: .leading, spacing: 14) {
                        header
                        accountHero
                        householdCard
                        sectionLabel(L10n.t("section.services", session.language))
                        menuCard
                        Button("退出登录") { showLogout = true }
                            .font(.system(size: 15))
                            .foregroundStyle(Tokens.hermes)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                        if let errorText { Banner(text: errorText) }
                    }
                    .padding(16)
                    .padding(.bottom, 110)
                }
                .refreshable { await loadMembership() }
            }
            .toolbar(.hidden, for: .navigationBar)
            .task { await loadMembership() }
            .sheet(isPresented: $showLanguage) { languageSheet }
            .alert("安全边界与能力说明", isPresented: $showSafety) {
                Button("知道了", role: .cancel) {}
            } message: {
                Text("AI 康养师能做什么\n看得懂检查报告、判断身体不适的轻重、给居家养护与体质调理建议、陪你说说话。\n\n"
                    + "AI 康养师不做什么\n不开药、不改医嘱、不下诊断结论、不推销保健品；出现急症请立即拨打 120。\n\n"
                    + "隐私与来源\n健康数据默认不共享，授权可随时撤回；关键建议标注参考来源与更新时间。")
            }
            .alert("退出登录", isPresented: $showLogout) {
                Button("取消", role: .cancel) {}
                Button("退出登录", role: .destructive) { session.logout() }
            } message: {
                Text("退出后本机登录状态将清除；云端健康数据不会删除，可重新登录恢复。")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("MY CARE SPACE")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Tokens.purple)
            Text("我的")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tokens.ink)
        }
    }

    private var accountHero: some View {
        HStack(alignment: .center, spacing: 14) {
            Text(initial)
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Tokens.purple)
                .frame(width: 66, height: 66)
                .background(Tokens.purpleSoft.opacity(0.7))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 5) {
                Text(displayName)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                Text(phoneHint)
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                if let chip = membershipChip {
                    Text(chip)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Tokens.purpleSoft.opacity(0.6))
                        .clipShape(Capsule())
                }
            }
            Spacer()
            NavigationLink { AvatarView() } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 15))
                    .foregroundStyle(Tokens.ink)
                    .frame(width: 38, height: 38)
                    .background(Tokens.card)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
            }
        }
        .padding(16)
        .background(
            LinearGradient(colors: [Tokens.purpleSoft.opacity(0.55), Color.white],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var householdCard: some View {
        NavigationLink { FamilyRecordsView() } label: {
            HStack(spacing: 12) {
                IconCircle(systemName: "person.2.fill", tint: Tokens.purple, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text("我的家庭")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                    Text("家庭空间 · 成员与邀请")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub.opacity(0.6))
            }
            .padding(14)
            .background(Tokens.card)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Tokens.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Tokens.sub)
            .padding(.top, 2)
    }

    private var menuCard: some View {
        HeroCard {
            VStack(spacing: 0) {
                NavigationLink { ProfileSearchView() } label: {
                    rowContent(L10n.t("profile.search", session.language), "magnifyingglass",
                               L10n.t("profile.search.hint", session.language))
                }
                .buttonStyle(.plain)
                sectionLabel(L10n.t("profile.group.account", session.language))
                navRow("会员充值", "crown", membershipSubtitle, MembershipView())
                Divider().background(Tokens.border)
                navRow("额度中心", "gauge.with.dots.needle.50percent", "AI 对话 / 解析 / 解读", TokenCenterView())
                Divider().background(Tokens.border)
                navRow(L10n.t("profile.referral", session.language), "gift.fill", "分享得积分", ReferralView(), trailingTint: Tokens.hermes)

                sectionLabel(L10n.t("profile.group.health", session.language)).padding(.top, 14)
                Divider().background(Tokens.border)
                navRow("健康档案", "doc.text.fill", "概览 / 趋势 / 记录", HealthArchiveView())
                Divider().background(Tokens.border)
                navRow("记录中心", "folder.fill", "报告 / 文档 / 时间线", RecordsCenterView())
                Divider().background(Tokens.border)
                navRow("我的慢病策略", "heart.text.square.fill", "指标 / 复查 / 红旗", DiseaseStrategyView())
                Divider().background(Tokens.border)
                navRow("复检计划", "calendar.badge.clock", "复查建议与时间", FollowUpPlanView())
                Divider().background(Tokens.border)
                navRow("用药咨询", "pills.fill", "药名 / 剂量 / 相互作用", MedicineConsultView())
                Divider().background(Tokens.border)
                // 2026-12-13 iOS 一致性：补齐 Android `MedicationRecordActivity`
                // （首页「AI 今日行动 → 用药提醒」同一功能，iOS 侧此前完全没有入口）。
                navRow(L10n.t("medication.title", session.language), "list.bullet.clipboard.fill",
                       L10n.t("medication.entryTrailing", session.language), MedicationRecordView())
                Divider().background(Tokens.border)
                // 2026-12-15 用户要求：提醒设置覆盖全程序所有提醒（14 类，语音/文字可选）
                navRow(L10n.t("reminder.title", session.language), "bell.badge.fill",
                       L10n.t("reminder.safetyNote", session.language), ReminderSettingsView())
                Divider().background(Tokens.border)
                navRow("我的知识库", "tray.full.fill", "私库资料 / 提问", PrivateKbView())
                Divider().background(Tokens.border)
                navRow("本周小结", "chart.bar.doc.horizontal.fill", "本周身体与睡眠回顾", WeeklyStoryView())

                sectionLabel(L10n.t("profile.group.voice", session.language)).padding(.top, 14)
                Divider().background(Tokens.border)
                NavigationLink { MorningGreetingSettingsView() } label: {
                    rowContent(L10n.t("profile.greeting", session.language), "sparkles", greetingVoice ? "语音开" : "语音关", tint: Tokens.sub)
                }
                .buttonStyle(.plain)
                Divider().background(Tokens.border)
                navRow("语音机器人", "waveform.circle.fill", "音色 / 离线包 / 唤醒词", VoiceRobotView())
                Divider().background(Tokens.border)
                // 2026-12-13 iOS 一致性：补齐 Android `WakePhraseActivity`
                // （自定义唤醒词与结束语；唤醒守护锁定常驻）。
                navRow(L10n.t("wake.title", session.language), "mic.badge.plus",
                       L10n.t("wake.end.label", session.language), WakePhraseView())
                Divider().background(Tokens.border)
                navRow("语音记录", "waveform", "识别结果 / 转成提醒", VoiceHistoryView())
                Divider().background(Tokens.border)
                navRow("语音与方言", "globe.asia.australia.fill", "选择更熟悉的说话方式", DialectView())
                Divider().background(Tokens.border)
                navRow(L10n.t("profile.devices", session.language), "externaldrive.fill", "绑定 / 同步 / 能力", DevicesView())
                Divider().background(Tokens.border)
                navRow("语音设备绑定", "dot.radiowaves.left.and.right", "小智设备配对码", XiaozhiBindView())
                Divider().background(Tokens.border)
                navRow("灵动机器人", "hifispeaker.fill", "已绑定设备 / 配对扫描", RobotBindView())

                sectionLabel(L10n.t("profile.group.family", session.language)).padding(.top, 14)
                Divider().background(Tokens.border)
                navRow("紧急求助", "exclamationmark.triangle.fill", "通知家人并拨 120", SosView(), trailingTint: Tokens.hermes)
                Divider().background(Tokens.border)
                navRow("报个平安", "hand.thumbsup.fill", "起床 / 出门 / 回来 / 平安", CheckInView())
                Divider().background(Tokens.border)
                // 2026-12-13 iOS 一致性：对齐 Android `ElderLocationHomeActivity`
                // ——先进入口页，再由用户选「外出设置 / 外出记录」（两个菜单分开）。
                navRow("老人外出定位", "location.fill", "设置 / 记录 / 家庭提醒", ElderLocationHomeView())
                Divider().background(Tokens.border)
                navRow("外出记录", "map.fill", "最近 7 天位置与查询", ElderLocationRecordsView())
                Divider().background(Tokens.border)
                navRow("电子围栏", "circle.dashed", "安全区域与进出提醒", GeofenceView())
                Divider().background(Tokens.border)
                navRow("家人位置", "location.fill", "最近位置 / 实时请求", LiveLocationView())
                Divider().background(Tokens.border)
                navRow("照护者状态", "figure.stand", "几道题看看自己累不累", BurnoutView())
                Divider().background(Tokens.border)
                navRow("照护话术卡", "text.bubble.fill", "可以这样说 / 别这样说", CaregiverScriptsView())

                sectionLabel(L10n.t("profile.group.settings", session.language)).padding(.top, 14)
                Divider().background(Tokens.border)
                Button { showSafety = true } label: {
                    rowContent("安全边界与能力说明", "checkmark.shield.fill", "能力边界")
                }
                Divider().background(Tokens.border)
                navRow(L10n.t("profile.consent", session.language), "checkmark.shield.fill", "健康咨询授权", ConsentView())
                Divider().background(Tokens.border)
                navRow("全部服务", "square.grid.2x2.fill", "工具与入口", ServiceHubView())
                Divider().background(Tokens.border)
                // 2026-12-13 iOS 一致性：补齐 Android `OtherServicesActivity`
                // （「我的 → 其他」二级菜单：照护与家人 / 健康与记录 / 语音与辅助 / 设置与授权）。
                navRow(L10n.t("other.title", session.language), "ellipsis.circle.fill",
                       L10n.t("other.subtitle", session.language), OtherServicesView())
                Divider().background(Tokens.border)
                Button { showLanguage = true } label: {
                    rowContent(L10n.t("profile.language", session.language), "globe", currentLanguageName)
                }
                Divider().background(Tokens.border)
                navRow(L10n.t("profile.about", session.language), "info.circle.fill", "版本与政策", AboutView())
            }
        }
    }

    private func navRow<Destination: View>(
        _ title: String,
        _ icon: String,
        _ trailing: String,
        _ destination: Destination,
        trailingTint: Color = Tokens.sub
    ) -> some View {
        NavigationLink { destination } label: {
            rowContent(title, icon, trailing, tint: trailingTint)
        }
        .buttonStyle(.plain)
    }

    private func rowContent(_ title: String, _ icon: String, _ trailing: String, tint: Color = Tokens.sub) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15))
                .foregroundStyle(Tokens.purple)
                .frame(width: 22)
            Text(title)
                .font(.system(size: 15))
                .foregroundStyle(Tokens.ink)
            Spacer()
            Text(trailing)
                .font(.system(size: 12))
                .foregroundStyle(tint)
                .lineLimit(1)
            Image(systemName: "chevron.right")
                .font(.system(size: 11))
                .foregroundStyle(Tokens.sub.opacity(0.6))
        }
        .padding(.vertical, 13)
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

    // MARK: - 数据

    private var initial: String {
        let name = displayName
        return String(name.prefix(1))
    }

    private var displayName: String {
        membership.str("member_name") ?? session.memberId ?? "家庭成员"
    }

    private var phoneHint: String {
        if let phone = membership.str("phone"), phone.count >= 4 {
            return "手机号 ····\(phone.suffix(4))"
        }
        return "已登录 · 与安卓、鸿蒙同一账号"
    }

    private var membershipChip: String? {
        guard let plan = membership.str("plan_name") ?? membership.str("plan") else { return nil }
        if let expire = membership.str("expires_at") {
            return "\(plan) · 有效期至 \(String(expire.prefix(10)))"
        }
        return plan
    }

    private var membershipSubtitle: String {
        if let balance = membership.integer("token_balance") ?? membership.integer("remaining_tokens") {
            return "剩余 \(balance) 次"
        }
        return "套餐 / 额度"
    }

    private var currentLanguageName: String {
        languages.first(where: { $0.0 == session.language })?.1 ?? "简体中文"
    }

    @MainActor
    private func loadMembership() async {
        guard session.isLoggedIn else { return }
        loading = true
        defer { loading = false }
        do {
            membership = try await session.api.membershipStatus()
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
