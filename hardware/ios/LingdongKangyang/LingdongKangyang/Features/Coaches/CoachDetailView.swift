import SwiftUI

struct CoachDetailView: View {
    @EnvironmentObject private var session: SessionStore
    let coach: [String: Any]

    @State private var detail: [String: Any] = [:]
    @State private var question = ""
    @State private var loading = false
    @State private var errorText: String?
    @State private var message: String?
    @State private var direction = "体质调理"

    private static let types = ["体质调理", "睡眠改善", "饮食营养", "情志调节"]

    private var coachId: String {
        detail.str("id") ?? detail.str("account_id") ?? coach.str("id") ?? coach.str("account_id") ?? ""
    }

    private var name: String {
        detail.str("name") ?? coach.str("name") ?? coach.str("display_name") ?? "教练"
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HeroCard {
                        HStack(alignment: .top, spacing: 12) {
                            IconCircle(systemName: "person.crop.circle.fill", tint: Tokens.purple, size: 56)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(name)
                                    .font(.system(size: 19, weight: .semibold))
                                    .foregroundStyle(Tokens.ink)
                                Text(detail.str("title") ?? coach.str("title") ?? "康养教练")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.sub)
                                if let specialties = detail.str("specialties") ?? coach.str("specialties") {
                                    Text(specialties)
                                        .font(.system(size: 12))
                                        .foregroundStyle(Tokens.purple)
                                        .lineLimit(3)
                                }
                            }
                            Spacer()
                        }
                    }

                    if let bio = detail.str("bio") ?? detail.str("intro") ?? detail.str("description"), !bio.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                SectionTitle(title: "简介")
                                Text(bio)
                                    .font(.system(size: 14))
                                    .foregroundStyle(Tokens.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(title: "发起咨询")
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(Self.types, id: \.self) { type in
                                        Button {
                                            direction = type
                                        } label: {
                                            Text(type)
                                                .font(.system(size: 12, weight: direction == type ? .semibold : .regular))
                                                .foregroundStyle(direction == type ? .white : Tokens.purple)
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 7)
                                                .background(direction == type ? Tokens.purple : Tokens.purpleSoft.opacity(0.45))
                                                .clipShape(Capsule())
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                            TextEditor(text: $question)
                                .frame(height: 96)
                                .padding(8)
                                .background(Tokens.background)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            PrimaryButton(title: loading ? "提交中…" : "提交问题", enabled: !loading && !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                                Task { await submit() }
                            }
                            if let message { Banner(text: message, tone: Tokens.green) }
                            if let errorText { Banner(text: errorText) }
                        }
                    }

                    Text("教练提供康养指导与随访建议，不做诊断、不开处方；急症请直接就医或拨打 120。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @MainActor
    private func load() async {
        guard !coachId.isEmpty else { detail = coach; return }
        do {
            detail = APIClient.dict(try await APIClient.payload(
                "/api/v1/coaches/\(coachId)", token: session.token, language: session.language))
        } catch {
            detail = coach
        }
    }

    @MainActor
    private func submit() async {
        loading = true
        defer { loading = false }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/coach-consultations",
                method: "POST",
                body: [
                    "coach_account_id": coachId,
                    "member_id": session.memberId ?? "",
                    "title": direction,
                    "question": question.trimmingCharacters(in: .whitespacesAndNewlines)
                ],
                token: session.token,
                language: session.language
            )
            let data = APIClient.dict(payload)
            let id = data.str("id") ?? data.str("consultation_id") ?? ""
            message = id.isEmpty ? "已提交，等待教练回复" : "已提交（编号 \(id.prefix(8))），等待教练回复"
            question = ""
        } catch {
            errorText = error.localizedDescription
        }
    }
}
