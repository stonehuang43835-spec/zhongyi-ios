import SwiftUI

struct CoachesView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var coaches: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if loading && coaches.isEmpty {
                        LoadingBar()
                    } else if coaches.isEmpty {
                        HeroCard { EmptyState(icon: "stethoscope", title: "暂无可用教练") }
                    } else {
                        ForEach(Array(coaches.enumerated()), id: \.offset) { _, coach in
                            NavigationLink {
                                CoachDetailView(coach: coach)
                            } label: {
                                coachCard(coach)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    if let errorText { Banner(text: errorText) }
                    Text("教练提供康养指导与随访建议，不做诊断、不开处方。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle("康养教练")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func coachCard(_ coach: [String: Any]) -> some View {
        let name = coach.str("name") ?? coach.str("display_name") ?? coach.str("username") ?? "教练"
        let title = coach.str("title") ?? coach.str("professional_title") ?? ""
        let specialties = coach.str("specialties") ?? coach.str("specialty") ?? coach.str("tags") ?? ""
        return HeroCard {
            HStack(alignment: .top, spacing: 12) {
                IconCircle(systemName: "person.crop.circle.fill", tint: Tokens.purple, size: 46)
                VStack(alignment: .leading, spacing: 4) {
                    Text(name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    if !title.isEmpty {
                        Text(title)
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                    }
                    if !specialties.isEmpty {
                        Text(specialties)
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.purple)
                            .lineLimit(2)
                    }
                }
                Spacer()
            }
        }
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/coaches",
                token: session.token,
                language: session.language
            )
            if let dict = payload as? [String: Any] {
                coaches = dict.listOfDicts("items")
                if coaches.isEmpty { coaches = dict.listOfDicts("coaches") }
            } else if let list = payload as? [Any] {
                coaches = list.compactMap { $0 as? [String: Any] }
            }
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
