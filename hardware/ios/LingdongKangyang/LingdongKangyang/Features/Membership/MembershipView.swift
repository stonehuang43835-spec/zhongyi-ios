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

struct MembershipView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var status: [String: Any] = [:]
    @State private var plans: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    statusCard
                    plansCard
                    Banner(text: "iOS 端数字内容必须走 Apple 内购（IAP）。当前版本先展示套餐与额度，购买通道接入 IAP 后开放。", tone: Tokens.hermes)
                    if let errorText { Banner(text: errorText) }
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle("会员与额度")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var statusCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "当前权益")
                if loading && status.isEmpty {
                    LoadingBar()
                } else if status.isEmpty {
                    Text("暂无会员信息")
                        .font(.system(size: 14))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(rows, id: \.0) { row in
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

    private var plansCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "可选套餐")
                if plans.isEmpty {
                    Text(loading ? "加载中…" : "暂无可用套餐")
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(plans.enumerated()), id: \.offset) { _, plan in
                        HStack(alignment: .top, spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(plan.str("name") ?? "套餐")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(Tokens.ink)
                                if let desc = plan.str("description"), !desc.isEmpty {
                                    Text(desc)
                                        .font(.system(size: 12))
                                        .foregroundStyle(Tokens.sub)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 3) {
                                Text(priceText(plan))
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Tokens.purple)
                                if let points = plan.integer("points") ?? plan.integer("token_count") {
                                    Text("\(points) 次")
                                        .font(.system(size: 11))
                                        .foregroundStyle(Tokens.sub)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }

    private func priceText(_ plan: [String: Any]) -> String {
        if let price = plan.num("price") { return "¥\(price == price.rounded() ? String(Int(price)) : String(format: "%.2f", price))" }
        return plan.str("price_text") ?? "--"
    }

    private var rows: [(String, String)] {
        var result: [(String, String)] = []
        if let plan = status.str("plan_name") ?? status.str("plan") { result.append(("套餐", plan)) }
        if let state = status.str("status") { result.append(("状态", MembershipText.status(state))) }
        if let expire = status.str("expires_at") { result.append(("到期", String(expire.prefix(10)))) }
        let balance = status.integer("token_balance") ?? status.integer("remaining_tokens")
        if let balance { result.append(("剩余次数", "\(balance)")) }
        if let used = status.integer("used_tokens") { result.append(("已用", "\(used)")) }
        return result.isEmpty ? [("权益", "未开通")] : result
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            async let statusData = session.api.membershipStatus()
            status = try await statusData
            if let raw = try? await APIClient.payload("/api/v1/membership/plans", token: session.token, language: session.language) {
                let dict = APIClient.dict(raw)
                plans = dict.listOfDicts("plans")
            }
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
