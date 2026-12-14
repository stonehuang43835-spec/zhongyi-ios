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
                    if loading && items.isEmpty {
                        LoadingBar()
                    } else if items.isEmpty {
                        HeroCard { EmptyState(icon: "bubble.left.and.bubble.right", title: "还没有咨询") }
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
                if let at = item.str("created_at") {
                    Text(String(at.prefix(16)))
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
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
            errorText = error.localizedDescription
        }
    }
}
