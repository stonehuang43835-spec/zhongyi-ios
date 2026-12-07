import SwiftUI

/// 照护话术卡：对照 Android `CaregiverScriptsActivity`（GET /api/v1/care/scripts）。
struct CaregiverScriptsView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var page: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "CAREGIVER", title: "照护话术卡",
                               subtitle: "和家里老人沟通时，可以这样说、别这样说。")
                    if loading && page.isEmpty { HeroCard { LoadingBar() } }
                    if let errorText { Banner(text: errorText) }
                    if let principle = page.str("principle"), !principle.isEmpty {
                        HeroCard {
                            Text(principle)
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    ForEach(Array(scenarios.enumerated()), id: \.offset) { _, item in
                        scenarioCard(item)
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle("照护话术卡")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func scenarioCard(_ item: [String: Any]) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(item.str("title") ?? "场景")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Tokens.purpleDeep)
                if let why = item.str("why"), !why.isEmpty {
                    Text(why)
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                listSection("可以这样说", values: item["say"] as? [String] ?? [], tint: Tokens.purpleDeep)
                listSection("别这样说", values: item["avoid"] as? [String] ?? [], tint: Tokens.hermes)
            }
        }
    }

    @ViewBuilder
    private func listSection(_ title: String, values: [String], tint: Color) -> some View {
        if !values.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(tint)
                ForEach(Array(values.enumerated()), id: \.offset) { _, line in
                    Text("· \(line)")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var scenarios: [[String: Any]] { (page["scenarios"] as? [[String: Any]]) ?? [] }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/care/scripts",
                token: session.token, language: session.language))
            page = data
            errorText = nil
        } catch {
            errorText = "话术卡读取失败：\(error.localizedDescription)"
        }
    }
}
