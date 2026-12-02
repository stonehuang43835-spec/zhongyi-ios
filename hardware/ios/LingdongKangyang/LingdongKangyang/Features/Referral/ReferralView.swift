import SwiftUI

/// 对照 Android `ReferralActivity`：推荐码 + 分享链接、累计积分（1 积分 = 1 元）、
/// 邀请统计与记录、活动规则。
struct ReferralView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var summary: [String: Any] = [:]
    @State private var invitees: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var copied = false

    private static let rules = [
        "邀请新用户注册成功，推荐人获得 10 积分",
        "好友通过推荐码注册可获得 7 天试用",
        "积分可在会员充值时抵扣，1 积分 = 1 元",
        "异常注册、自邀或刷量不计入奖励"
    ]

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    headerCard
                    pointsCard
                    codeCard
                    statsCard
                    recordsCard
                    rulesCard
                    if let errorText { Banner(text: errorText) }
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .refreshable { await load() }
        }
        .navigationTitle("推荐有礼")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("REFERRAL")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Tokens.purple)
            Text("推荐有礼")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tokens.ink)
            Text("分享给好友，好友用推荐码注册成功，你得 10 积分；好友得 7 天试用。")
                .font(.system(size: 13))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var pointsCard: some View {
        HeroCard {
            VStack(spacing: 4) {
                Text("\(points)")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Tokens.purple)
                Text("累计积分（1 积分 = 1 元）")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var codeCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "我的推荐码")
                HStack {
                    Text(code.isEmpty ? "——" : code)
                        .font(.system(size: 22, weight: .bold, design: .monospaced))
                        .foregroundStyle(Tokens.purple)
                    Spacer()
                    if !shareURL.isEmpty {
                        ShareLink(item: shareText) {
                            Text("分享给好友")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(Tokens.purple)
                                .clipShape(Capsule())
                        }
                    }
                }
                if !shareURL.isEmpty {
                    Text(shareURL)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                        .lineLimit(1)
                }
                GhostButton(title: copied ? "已复制推荐码与链接" : "复制推荐码 / 链接", icon: "doc.on.doc") {
                    UIPasteboard.general.string = shareText
                    copied = true
                }
            }
        }
    }

    private var statsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "邀请统计")
                if loading && summary.isEmpty {
                    LoadingBar()
                } else {
                    row("已邀请", "\(invitedCount) 人")
                    row("已奖励", "\(rewardedCount) 人")
                    row("待激活", "\(pendingCount) 人")
                }
            }
        }
    }

    private var recordsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "邀请记录")
                if invitees.isEmpty {
                    Text(loading ? "加载中…" : "还没有邀请记录")
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(invitees.enumerated()), id: \.offset) { _, item in
                        HStack {
                            Text(item.str("name") ?? item.str("phone_masked") ?? "好友")
                                .font(.system(size: 14))
                                .foregroundStyle(Tokens.ink)
                            Spacer()
                            if let status = item.str("status") {
                                Chip(text: statusLabel(status),
                                     tint: status.contains("reward") || status.contains("active") ? Tokens.green : Tokens.sub)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }

    private var rulesCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "活动规则")
                ForEach(Array(Self.rules.enumerated()), id: \.offset) { _, rule in
                    HStack(alignment: .top, spacing: 8) {
                        Circle().fill(Tokens.purple).frame(width: 5, height: 5).padding(.top, 6)
                        Text(rule)
                            .font(.system(size: 13))
                            .foregroundStyle(Tokens.sub)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.system(size: 13)).foregroundStyle(Tokens.sub)
            Spacer()
            Text(value).font(.system(size: 15, weight: .semibold)).foregroundStyle(Tokens.ink)
        }
    }

    private func statusLabel(_ raw: String) -> String {
        switch raw {
        case "pending": return "待激活"
        case "active", "rewarded": return "已奖励"
        case "expired", "invalid": return "无效"
        default: return raw
        }
    }

    private var code: String {
        summary.str("code") ?? summary.str("invite_code") ?? ""
    }

    private var shareURL: String {
        summary.str("share_url") ?? summary.str("invite_link") ?? summary.str("url") ?? ""
    }

    private var shareText: String {
        var parts: [String] = []
        if !code.isEmpty { parts.append("推荐码 \(code)") }
        if !shareURL.isEmpty { parts.append(shareURL) }
        return "灵动康养云 · " + parts.joined(separator: " ")
    }

    private var points: Int {
        summary.integer("points") ?? summary.integer("total_points") ?? summary.integer("rewarded_tokens") ?? 0
    }

    private var invitedCount: Int {
        summary.integer("invited_count") ?? summary.integer("total_invited") ?? invitees.count
    }

    private var rewardedCount: Int {
        if let count = summary.integer("rewarded_count") { return count }
        return invitees.filter { ($0.str("status") ?? "") == "rewarded" }.count
    }

    private var pendingCount: Int {
        summary.integer("pending_count") ?? 0
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            summary = APIClient.dict(try await APIClient.payload(
                "/api/v1/referral/summary", token: session.token, language: session.language))
            let payload = try await APIClient.payload(
                "/api/v1/referral/invitees", token: session.token, language: session.language)
            if let dict = payload as? [String: Any] {
                invitees = dict.listOfDicts("items")
            } else if let list = payload as? [Any] {
                invitees = list.compactMap { $0 as? [String: Any] }
            }
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
