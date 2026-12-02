import SwiftUI

struct ProfileTabView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var membership: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?
    @State private var showLanguage = false
    @State private var elderMode = false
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
                        Button("退出登录") { session.logout() }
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
        NavigationLink { FamilyView() } label: {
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
                navRow("会员充值", "crown", membershipSubtitle, MembershipView())
                Divider().background(Tokens.border)
                navRow("健康档案", "doc.text.fill", "概览 / 趋势 / 记录", HealthArchiveView())
                Divider().background(Tokens.border)
                Button { greetingVoice.toggle() } label: {
                    rowContent(L10n.t("profile.greeting", session.language), "sparkles", greetingVoice ? "语音开" : "语音关", tint: Tokens.sub)
                }
                Divider().background(Tokens.border)
                navRow(L10n.t("profile.referral", session.language), "gift.fill", "分享得积分", ReferralView(), trailingTint: Tokens.hermes)
                Divider().background(Tokens.border)
                navRow(L10n.t("profile.consent", session.language), "checkmark.shield.fill", "健康咨询授权", ConsentView())
                Divider().background(Tokens.border)
                navRow(L10n.t("profile.devices", session.language), "externaldrive.fill", "绑定 / 同步 / 能力", DevicesView())
                Divider().background(Tokens.border)
                navRow("玲珑戒指", "circle.hexagongrid.fill", "未连接", DevicesView())
                Divider().background(Tokens.border)
                Button { showLanguage = true } label: {
                    rowContent(L10n.t("profile.language", session.language), "globe", currentLanguageName)
                }
                Divider().background(Tokens.border)
                Button { elderMode.toggle() } label: {
                    rowContent(L10n.t("profile.elder", session.language), "textformat.size.larger", elderMode ? "已开启" : "关闭")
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
