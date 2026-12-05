import SwiftUI

/// 用药咨询：对照 Android `MedicineConsultActivity`（POST /api/v1/voice/medicine，返回 reply）。
struct MedicineConsultView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var question = ""
    @State private var answer = ""
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "MEDICINE", title: "用药咨询",
                               subtitle: "描述药名、剂量或想确认的问题；不提供处方，用药调整请听医生的。")
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionTitle(title: "想问的问题")
                            TextEditor(text: $question)
                                .frame(height: 120)
                                .font(.system(size: 14))
                                .padding(8)
                                .scrollContentBackground(.hidden)
                                .background(Tokens.soft)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            Text("例如：这个药适合我吗？和我在吃的降压药会冲突吗？")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                            Button {
                                Task { await ask() }
                            } label: {
                                Text(loading ? "咨询中…" : "提交咨询")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(minHeight: 46)
                                    .background(question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Tokens.purple.opacity(0.4) : Tokens.purple)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(loading || question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                    if let errorText { Banner(text: errorText) }
                    if !answer.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                SectionTitle(title: "康养建议（非处方）")
                                Text(answer)
                                    .font(.system(size: 14))
                                    .foregroundStyle(Tokens.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text("以上仅为日常康养参考；药物调整、停药或加量请先咨询医生或药师。")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
        }
        .navigationTitle("用药咨询")
        .navigationBarTitleDisplayMode(.inline)
    }

    @MainActor
    private func ask() async {
        guard let memberId = session.memberId else { return }
        loading = true
        defer { loading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/voice/medicine", method: "POST",
                body: ["question": question, "member_id": memberId],
                token: session.token, language: session.language))
            answer = data.str("reply") ?? data.str("answer") ?? "暂时没有返回建议，请稍后重试。"
            errorText = nil
        } catch {
            errorText = "咨询失败：\(error.localizedDescription)"
        }
    }
}
