import SwiftUI

/// 本周小结：对照 Android `WeeklyStoryActivity`（GET /api/v1/care/weekly-story?days=7）。
struct WeeklyStoryView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var page: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "WEEKLY STORY", title: "本周小结",
                               subtitle: "这一周的身体、睡眠与问询，整理成一段可以回看的小结。")
                    if loading && page.isEmpty { HeroCard { LoadingBar() } }
                    if let errorText { Banner(text: errorText) }
                    if !page.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(page.str("headline") ?? "本周小结")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundStyle(Tokens.ink)
                                if let one = page.str("one_line"), !one.isEmpty {
                                    Text(one)
                                        .font(.system(size: 13))
                                        .foregroundStyle(Tokens.sub)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            HeroCard {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.str("title") ?? item.str("label") ?? "记录")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(Tokens.ink)
                                    if let text = item.str("text") ?? item.str("summary"), !text.isEmpty {
                                        Text(text)
                                            .font(.system(size: 12))
                                            .foregroundStyle(Tokens.sub)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                        }
                        if let suggestion = page.str("suggestion"), !suggestion.isEmpty {
                            HeroCard {
                                VStack(alignment: .leading, spacing: 6) {
                                    SectionTitle(title: "下周一条建议")
                                    Text(suggestion)
                                        .font(.system(size: 13))
                                        .foregroundStyle(Tokens.purpleDeep)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle("本周小结")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var items: [[String: Any]] { (page["items"] as? [[String: Any]]) ?? [] }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/care/weekly-story?days=7",
                token: session.token, language: session.language))
            page = data
            errorText = nil
        } catch {
            errorText = "本周小结读取失败：\(error.localizedDescription)"
        }
    }
}
