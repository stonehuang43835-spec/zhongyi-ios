import SwiftUI

enum MembershipText {
    static func status(_ raw: String) -> String {
        switch raw.lowercased() {
        case "active": return "生效中"
        case "expired": return "已过期"
        case "pending": return "待生效"
        case "cancelled", "canceled": return "已取消"
        case "": return "未开通"
        default: return raw
        }
    }
}

/// 对照 Android `android-membership-tiers-1.5.160.png`：
/// 当前权益（套餐/状态/剩余天数/有效期/档案提示/档位/成本预算）→ 本年度 AI 额度（已用/剩余/共）
/// → 刷新权益 → 会员套餐（个人/家庭）→ 档位与售价 → 内购说明。
struct MembershipView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var status: [String: Any] = [:]
    @State private var plans: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var audience = "personal"
    @StateObject private var store = StoreKitService.shared

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    rightsCard
                    plansCard
                    subscriptionCard
                    if let errorText { Banner(text: errorText) }
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionTitle(title: "说明")
                            Text("iOS 端数字内容必须走 Apple 内购（IAP）。当前版本先展示套餐与额度，购买通道接入 IAP 后开放。")
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle(L10n.t("membership.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var subscriptionCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "App Store 订阅")
                Text("会员与 AI 额度按 Apple 内购规则购买；订阅由 App Store 验证后生效。")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Text(store.product?.displayName ?? "灵动康养年度会员")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    Text(store.priceText)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.purpleDeep)
                }
                Text(store.purchased ? "订阅状态：已订阅" : "订阅状态：未订阅")
                    .font(.system(size: 11))
                    .foregroundStyle(store.purchased ? Tokens.green : Tokens.sub)
                if !store.statusText.isEmpty {
                    Text(store.statusText)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                if let error = store.errorText {
                    Banner(text: error)
                }
                HStack(spacing: 10) {
                    Button {
                        Task { await store.purchase() }
                    } label: {
                        Text(store.loading ? "请稍候…" : "通过 App Store 订阅")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 46)
                            .background(store.product == nil ? Tokens.purple.opacity(0.4) : Tokens.purple)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(store.product == nil || store.loading)
                    Button {
                        Task { await store.restore() }
                    } label: {
                        Text("恢复购买")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Tokens.purpleDeep)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 46)
                            .background(Tokens.lavender)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(store.loading)
                }
            }
        }
        .task { await store.load() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("MEMBERSHIP")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Tokens.purple)
            Text(L10n.t("membership.title", session.language))
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tokens.ink)
        }
    }

    private var rightsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text(planName)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    Chip(text: MembershipText.status(status.str("status") ?? ""), tint: isActive ? Tokens.green : Tokens.hermes)
                }
                if loading && status.isEmpty {
                    LoadingBar()
                } else {
                    statRow(L10n.t("membership.days_left", session.language), daysLeftText)
                    statRow(L10n.t("membership.expires_at", session.language), expireText)
                    if !planName.isEmpty {
                        Text("补全个人档案后，可解锁全部个性化服务。")
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.purple)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Tokens.purpleSoft.opacity(0.45))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    statRow(L10n.t("membership.tier", session.language), tierText)
                    statRow("年度 AI 成本预算", budgetText)

                    Text("本年度 AI 额度（已用 / 剩余）")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                        .padding(.top, 4)
                    quotaRow("AI 健康对话", quota("ai_chat"))
                    quotaRow("AI 报告/档案解析", quota("ai_report"))
                    quotaRow("AI 健康分析解读", quota("ai_analysis"))
                    Text("额度按自然年重置；家庭套餐由家庭共享同一额度池。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)

                    GhostButton(title: L10n.t("membership.refresh", session.language), icon: "arrow.clockwise") {
                        Task { await load() }
                    }
                }
            }
        }
    }

    private var plansCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.t("membership.plans", session.language))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                SegmentPills(items: [("personal", "个人"), ("family", "家庭")], selection: $audience)
                if visiblePlans.isEmpty {
                    Text("暂无可选档位")
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(visiblePlans.enumerated()), id: \.offset) { _, plan in
                        planRow(plan)
                    }
                }
                Text("价格只在选中档位后显示；额度按年刷新，当年未用完不结转。")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
            }
        }
    }



    private func planRow(_ plan: [String: Any]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(plan.str("name") ?? plan.str("title") ?? "会员档位")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Tokens.ink)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(priceText(plan))
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Tokens.purple)
                Text(periodText(plan))
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.sub)
            }
            if let budget = plan.num("ai_cost_budget") ?? plan.num("budget") {
                HStack {
                    Text("年度 AI 成本预算")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                    Spacer()
                    Text(String(format: "¥%.2f（不超过售价 70%%）", budget))
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.ink)
                }
            }
            if let tokens = plan.integer("tokens") ?? plan.integer("total_tokens") {
                Text("含 \(tokens) 次 AI 额度")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
            }
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(Rectangle().fill(Tokens.border).frame(height: 1), alignment: .bottom)
    }

    private func statRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.system(size: 13)).foregroundStyle(Tokens.sub)
            Spacer()
            Text(value).font(.system(size: 14, weight: .medium)).foregroundStyle(Tokens.ink)
        }
    }

    private func quotaRow(_ title: String, _ data: (used: Int?, remaining: Int?, total: Int?)) -> some View {
        HStack(alignment: .top) {
            Text(title).font(.system(size: 13)).foregroundStyle(Tokens.sub)
            Spacer()
            Text("已用 \(data.used ?? 0) 次 / 剩余 \(data.remaining ?? 0) 次（共 \(data.total ?? 0) 次）")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Tokens.ink)
                .multilineTextAlignment(.trailing)
        }
    }

    // MARK: - 取值

    private var isActive: Bool {
        (status.str("status") ?? "").lowercased() == "active"
    }

    private var planName: String {
        status.str("plan_name") ?? status.str("plan") ?? (status.isEmpty ? "未开通" : "会员")
    }

    private var daysLeftText: String {
        if let days = status.integer("days_left") { return "\(days) 天" }
        if let expire = status.str("expires_at"), expire.count >= 10 {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd"
            if let date = formatter.date(from: String(expire.prefix(10))) {
                let days = Calendar.current.dateComponents([.day], from: Date(), to: date).day ?? 0
                return "\(max(days, 0)) 天"
            }
        }
        return "--"
    }

    private var expireText: String {
        guard let expire = status.str("expires_at") else { return "未开通" }
        return String(expire.prefix(10))
    }

    private var tierText: String {
        if let price = status.num("plan_price") ?? status.num("price") {
            return String(format: "¥%.0f/年", price)
        }
        return "--"
    }

    private var budgetText: String {
        if let budget = status.num("ai_cost_budget") ?? status.num("budget") {
            return String(format: "¥%.2f", budget)
        }
        return "--"
    }

    private var visiblePlans: [[String: Any]] {
        plans.filter { plan in
            let type = (plan.str("audience") ?? plan.str("plan_type") ?? "personal").lowercased()
            return type == audience
        }
    }

    private func priceText(_ plan: [String: Any]) -> String {
        let price = plan.num("price") ?? plan.num("amount") ?? 0
        return String(format: "¥%.0f", price)
    }

    private func periodText(_ plan: [String: Any]) -> String {
        let unit = (plan.str("period") ?? plan.str("cycle") ?? "year").lowercased()
        return unit.contains("month") ? "/ 月" : "/ 年"
    }

    private func quota(_ key: String) -> (used: Int?, remaining: Int?, total: Int?) {
        let quotas = status["quotas"] as? [String: Any] ?? [:]
        let node = quotas[key] as? [String: Any] ?? [:]
        return (
            node.integer("used"),
            node.integer("remaining"),
            node.integer("total") ?? node.integer("quota")
        )
    }

    @MainActor
    private func load() async {
        guard session.isLoggedIn else { return }
        loading = true
        defer { loading = false }
        do {
            async let statusData = session.api.membershipStatus()
            async let plansData = session.api.membershipPlans()
            status = try await statusData
            let payload = try await plansData
            plans = payload.listOfDicts("items")
            if plans.isEmpty { plans = payload.listOfDicts("plans") }
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
