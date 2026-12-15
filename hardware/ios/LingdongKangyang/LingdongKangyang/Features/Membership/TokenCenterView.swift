import SwiftUI

/// 额度中心：对照 Android `TokenCenterActivity`，展示三类 AI 额度与会员入口。
/// 数据与会员页同源（`/membership/status` 的 quotas），不另造数字。
struct TokenCenterView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var status: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?
    // 2026-12-15（第 80 轮）：TOKEN 点数/加油包/流水/订单（对齐 Android TokenPacks）
    @StateObject private var tokenStore: TokenStore

    init() {
        _tokenStore = StateObject(wrappedValue: TokenStore(session: SessionStore.shared))
    }

    private let items: [(String, String)] = [
        ("ai_chat", "AI 健康对话"),
        ("ai_report", "AI 报告/档案解析"),
        ("ai_analysis", "AI 健康分析解读")
    ]

    // MARK: - TOKEN 点数区块（对齐 Android `TokenCenterActivity`）

    @ViewBuilder
    private var tokenBlocks: some View {
        if let st = tokenStore.status {
            HeroCard {
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(title: "TOKEN 余额")
                    Text("TOKEN 余额：\(st.balance) 点")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                    row("今日已用", "\(st.dailyUsed) 点")
                    if st.dailyLimit > 0 {
                        row("单账号每日上限", "\(st.dailyLimit) 点")
                    }
                    row("累计使用", "\(st.monthUsed) 点")
                    row("累计购买", "\(st.monthPurchased) 点")
                    row("本年度套餐额度（已用 / 剩余）",
                        "\(st.planUsed) / \(st.planRemaining)")
                }
            }
        }

        if !tokenStore.packs.isEmpty {
            HeroCard {
                VStack(alignment: .leading, spacing: 8) {
                    SectionTitle(title: "TOKEN 加油包（\(tokenStore.packs.count) 档）")
                    ForEach(tokenStore.packs) { pack in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(pack.tokens) 点 · ¥\(pack.yuanText)")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Tokens.ink)
                                Text("有效期 \(pack.validDays) 天 · 单点约 ¥\(String(format: "%.3f", pack.perPoint))")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.sub)
                            }
                            Spacer()
                            Text(TokenCopy.buy)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(Tokens.purple)
                                .clipShape(Capsule())
                        }
                    }
                }
            }
        }

        if !tokenStore.usage.isEmpty {
            HeroCard {
                VStack(alignment: .leading, spacing: 5) {
                    SectionTitle(title: TokenCopy.planSection)
                    ForEach(tokenStore.usage.prefix(8)) { u in
                        HStack {
                            Text(u.kindLabel)
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                            Spacer()
                            Text("\(u.tokens) 点")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Tokens.ink)
                        }
                    }
                }
            }
        }

        if !tokenStore.orders.isEmpty {
            HeroCard {
                VStack(alignment: .leading, spacing: 5) {
                    SectionTitle(title: "套餐与 TOKEN 订单")
                    ForEach(tokenStore.orders.prefix(8)) { o in
                        HStack {
                            Text(o.orderNo.isEmpty ? o.id : o.orderNo)
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                            Spacer()
                            Text("\(o.tokens) 点 · \(o.statusLabel)")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.ink)
                        }
                    }
                }
            }
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.system(size: 11)).foregroundStyle(Tokens.sub)
            Spacer()
            Text(value).font(.system(size: 11, weight: .medium)).foregroundStyle(Tokens.ink)
        }
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: TokenCopy.eyebrow, title: TokenCopy.title,
                               subtitle: "额度按自然年重置；家庭套餐共享同一额度池。")
                    tokenBlocks
                    if loading && status.isEmpty {
                        HeroCard { LoadingBar() }
                    } else {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 10) {
                                SectionTitle(title: "本年度额度")
                                ForEach(items, id: \.0) { item in
                                    quotaRow(item.1, quota(item.0))
                                }
                                Text("额度仅用于 AI 对话与解析；本地知识库直答不扣次数。")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        if let errorText { Banner(text: errorText) }
                        NavigationLink { MembershipView() } label: {
                            Text("查看会员套餐与订阅")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 46)
                                .background(Tokens.purple)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle("额度中心")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await load()
            // 2026-12-15（第 80 轮）：TOKEN 点数/加油包/流水/订单
            await tokenStore.loadAll()
        }
    }

    private func quotaRow(_ title: String, _ data: (used: Int?, remaining: Int?, total: Int?)) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                Spacer()
                Text("剩余 \(data.remaining ?? 0) 次")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tokens.purpleDeep)
            }
            Text("已用 \(data.used ?? 0) 次 / 共 \(data.total ?? 0) 次")
                .font(.system(size: 11))
                .foregroundStyle(Tokens.sub)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.tileFill)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Tokens.tileBorder, lineWidth: 1))
    }

    private func quota(_ key: String) -> (used: Int?, remaining: Int?, total: Int?) {
        let quotas = status["quotas"] as? [String: Any] ?? [:]
        let node = quotas[key] as? [String: Any] ?? [:]
        return (node.integer("used"), node.integer("remaining"), node.integer("total"))
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            status = try await session.api.membershipStatus()
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }

    }
}

// MARK: - TOKEN 文案（逐字对齐 Android `R.string.token_*`）

enum TokenCopy {
    static let eyebrow = "MEMBERSHIP · TOKEN"
    static let title = "会员额度与 TOKEN 加油包"
    static let planSection = "套餐额度使用情况"
    static let dailyLimitHint = "单账号每日最多消耗"
    static let privacyNote = "数据仅用于本次账号的额度与订单查询，不会向他人共享。"
    static let noUsage = "暂无消耗记录"
    static let noOrders = "暂无订单"
    static let noPlanDetail = "暂未获取到套餐额度明细"
    static let loading = "正在加载额度信息…"
    static let reload = "重新加载"
    static let close = "关闭"
    static let currentAccount = "当前账号："
    static let loadFailed = "额度信息加载失败，请稍后重试"
    static let buy = "立即购买"
    static let purchasing = "购买中…"
    static let buyFailed = "购买失败，请稍后重试"
}
