import SwiftUI

/// 我的咨询（列表）——对齐 Android `UserConsultationsActivity`。
///
/// 2026-12-13 iOS 一致性改造：点击列表项进入**独立会话页** `ConsultationChatView`，
/// 对齐 Android `ConsultationChatActivity`（此前是 sheet 内嵌简版，
/// 缺 coach 模式 / `final_advice` / `sender_role` / 完整状态标签）。
struct CoachConsultationsView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var items: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    // 2026-12-15（第 121 轮）：对齐 Android UserConsultationsActivity 的页头
                    PageHeader(eyebrow: "MY CONSULTATIONS", title: "我的咨询",
                               subtitle: "与康养师的每次沟通都可以在这里继续。")
                    if loading && items.isEmpty {
                        Text("正在加载咨询记录…")
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                        LoadingBar()
                    } else if items.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("还没有发起过咨询。可以选择一位康养师，写下想了解的情况。")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                                NavigationLink { CoachesView() } label: {
                                    Text("去看康养师")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 38)
                                        .background(Tokens.purple)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    } else {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            NavigationLink {
                                ConsultationChatView(
                                    mode: "user",
                                    consultationId: item.str("id") ?? "",
                                    initialTitle: item.str("coach_name")
                                        ?? item.str("title") ?? "")
                            } label: {
                                row(item)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("coach.consult.row.\(item.str("id") ?? "")")
                        }
                    }
                    if let errorText { Banner(text: errorText) }
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle("我的咨询")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func row(_ item: [String: Any]) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(item.str("coach_name") ?? item.str("title") ?? "咨询")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    if let status = item.str("status") {
                        Chip(text: ConsultationChatModel.statusLabel(
                                 status, language: session.language),
                             tint: status == "answered" || status == "closed"
                                 ? Tokens.green : Tokens.sub)
                    }
                }
                if let question = item.str("question"), !question.isEmpty {
                    Text(question)
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                        .lineLimit(2)
                }
                if let summary = item.str("summary") ?? item.str("final_advice"), !summary.isEmpty {
                    Text("AI 小结：" + String(summary.prefix(120)))
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                        .lineLimit(2)
                }
                HStack(spacing: 8) {
                    if let at = item.str("created_at") {
                        Text("发起于 " + String(at.prefix(16)))
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                    Spacer()
                    Text("查看进展与回复")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Tokens.purpleDeep)
                }
            }
        }
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/coach-consultations", token: session.token, language: session.language)
            if let dict = payload as? [String: Any] {
                items = dict.listOfDicts("items")
            } else if let list = payload as? [Any] {
                items = list.compactMap { $0 as? [String: Any] }
            }
            errorText = nil
        } catch {
            errorText = "这条记录暂时打不开，请刷新后重试：" + error.localizedDescription
        }
    }
}
