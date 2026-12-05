import SwiftUI

/// 额度中心：对照 Android `TokenCenterActivity`，展示三类 AI 额度与会员入口。
/// 数据与会员页同源（`/membership/status` 的 quotas），不另造数字。
struct TokenCenterView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var status: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?

    private let items: [(String, String)] = [
        ("ai_chat", "AI 健康对话"),
        ("ai_report", "AI 报告/档案解析"),
        ("ai_analysis", "AI 健康分析解读")
    ]

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "TOKEN CENTER", title: "额度中心",
                               subtitle: "额度按自然年重置；家庭套餐共享同一额度池。")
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
        .task { await load() }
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
