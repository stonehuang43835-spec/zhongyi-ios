import SwiftUI

/// 对照 Android `CoachListActivity`：康养师咨询列表
/// 每张卡展示 名称/职称、擅长、简介、已完成咨询次数，并提供「发起咨询」入口。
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
                    header
                    if loading && coaches.isEmpty {
                        LoadingBar()
                    } else if coaches.isEmpty {
                        HeroCard {
                            EmptyState(icon: "stethoscope", title: "暂时没有可咨询的康养师",
                                       message: "稍后刷新看看，或先在问询页描述你的情况。")
                        }
                    } else {
                        ForEach(Array(coaches.enumerated()), id: \.offset) { _, coach in
                            NavigationLink {
                                CoachDetailView(coach: coach)
                            } label: {
                                coachCard(coach)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("coach.list.row.\(coach.str("id") ?? "")")
                        }
                    }
                    if let errorText { Banner(text: errorText) }
                    Text("教练提供康养指导与随访建议，不做诊断、不开处方；急症请直接就医或拨打 120。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .refreshable { await load() }
        }
        .navigationTitle("康养师咨询")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("COACHES")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Tokens.purple)
            Text("康养师咨询")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tokens.ink)
            Text("由专业康养师提供随访问候、生活方式与复查建议；不做诊断与处方。")
                .font(.system(size: 13))
                .foregroundStyle(Tokens.sub)
        }
    }

    private func coachCard(_ coach: [String: Any]) -> some View {
        let name = coach.str("name") ?? coach.str("display_name") ?? coach.str("username") ?? "教练"
        let title = coach.str("title") ?? coach.str("professional_title") ?? ""
        let specialties = coach.str("specialties") ?? coach.str("specialty") ?? coach.str("tags") ?? ""
        let intro = coach.str("bio") ?? coach.str("intro") ?? coach.str("description") ?? ""
        let count = coach.integer("consultation_count") ?? coach.integer("consultations") ?? coach.integer("done_count")
        return HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 12) {
                    IconCircle(systemName: "person.crop.circle.fill", tint: Tokens.purple, size: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(name)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Tokens.ink)
                        if !title.isEmpty || count != nil {
                            Text([title, count.map { "已完成 \($0) 次咨询" }].compactMap { $0 }
                                .filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                        }
                    }
                    Spacer()
                }
                if !specialties.isEmpty {
                    Text("擅长：\(specialties)")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.purple)
                        .lineLimit(2)
                }
                if !intro.isEmpty {
                    Text(String(intro.prefix(90)))
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                        .lineLimit(2)
                }
                HStack {
                    Spacer()
                    Text(L10n.t("coach.consult", session.language))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Tokens.purpleSoft.opacity(0.5))
                        .clipShape(Capsule())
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
