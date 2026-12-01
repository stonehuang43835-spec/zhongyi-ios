import SwiftUI

struct ReferralView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var summary: [String: Any] = [:]
    @State private var invitees: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("邀请有礼")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(Tokens.ink)
                            Text("邀请家人朋友一起用灵动康养云，双方可获得额外对话次数。")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                            if let code = summary.str("code") ?? summary.str("invite_code"), !code.isEmpty {
                                HStack {
                                    Text(code)
                                        .font(.system(size: 22, weight: .bold, design: .monospaced))
                                        .foregroundStyle(Tokens.purple)
                                    Spacer()
                                    Button {
                                        UIPasteboard.general.string = code
                                    } label: {
                                        Label("复制", systemImage: "doc.on.doc").font(.system(size: 13))
                                    }
                                }
                            }
                        }
                    }

                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(title: "战绩")
                            if loading && summary.isEmpty {
                                LoadingBar()
                            } else {
                                if let invited = summary.integer("invited_count") ?? summary.integer("total_invited") {
                                    row("已邀请", "\(invited) 人")
                                }
                                if let rewarded = summary.integer("rewarded_tokens") ?? summary.integer("tokens_earned") {
                                    row("已获奖励", "\(rewarded) 次")
                                }
                                if let pending = summary.integer("pending_count") {
                                    row("待激活", "\(pending) 人")
                                }
                            }
                        }
                    }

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
                                            Chip(text: status, tint: status.contains("reward") || status.contains("active") ? Tokens.green : Tokens.sub)
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }
                    }
                    if let errorText { Banner(text: errorText) }
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle("邀请有礼")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.system(size: 13)).foregroundStyle(Tokens.sub)
            Spacer()
            Text(value).font(.system(size: 15, weight: .semibold)).foregroundStyle(Tokens.ink)
        }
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
