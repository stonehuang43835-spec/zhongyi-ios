import SwiftUI

/// 照护者状态（职业倦怠量表）：对照 Android `BurnoutActivity`（GET/POST /api/v1/care/burnout）。
struct BurnoutView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var questions: [[String: Any]] = []
    @State private var options: [[String: Any]] = []
    @State private var answers: [String: Int] = [:]
    @State private var result: [String: Any] = [:]
    @State private var loading = false
    @State private var submitting = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "CAREGIVER", title: "照护者状态",
                               subtitle: "照护家人也会累。用几道题看看自己现在是否需要歇一歇。")
                    if loading && questions.isEmpty { HeroCard { LoadingBar() } }
                    if let errorText { Banner(text: errorText) }
                    if result.isEmpty {
                        ForEach(Array(questions.enumerated()), id: \.offset) { index, question in
                            HeroCard {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("\(index + 1). \(question.str("text") ?? "")")
                                        .font(.system(size: 13))
                                        .foregroundStyle(Tokens.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                    ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                                        let value = (option["value"] as? Int) ?? 0
                                        let label = option.str("label") ?? "\(value)"
                                        Button {
                                            answers[question.str("id") ?? "q\(index)"] = value
                                        } label: {
                                            HStack {
                                                Text(label).font(.system(size: 12)).foregroundStyle(Tokens.ink)
                                                Spacer()
                                                if answers[question.str("id") ?? "q\(index)"] == value {
                                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Tokens.purple)
                                                }
                                            }
                                            .padding(.vertical, 6)
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                        PrimaryButton(title: submitting ? "计算中…" : "看结果", enabled: !submitting && answers.count >= questions.count && !questions.isEmpty) {
                            Task { await submit() }
                        }
                    } else {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                SectionTitle(title: result.str("label") ?? "结果")
                                if let text = result.str("text"), !text.isEmpty {
                                    Text(text)
                                        .font(.system(size: 13))
                                        .foregroundStyle(Tokens.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                let suggestions = (result["suggestions"] as? [String]) ?? []
                                if !suggestions.isEmpty {
                                    Text("建议").font(.system(size: 11, weight: .medium)).foregroundStyle(Tokens.purpleDeep)
                                    ForEach(Array(suggestions.enumerated()), id: \.offset) { _, line in
                                        Text("· \(line)").font(.system(size: 12)).foregroundStyle(Tokens.ink)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                if let boundary = result.str("boundary"), !boundary.isEmpty {
                                    Text(boundary)
                                        .font(.system(size: 9))
                                        .foregroundStyle(Tokens.muted)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
        }
        .navigationTitle("照护者状态")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/care/burnout", token: session.token, language: session.language))
            questions = (data["questions"] as? [[String: Any]]) ?? []
            options = (data["options"] as? [[String: Any]]) ?? []
            errorText = nil
        } catch {
            errorText = "量表读取失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func submit() async {
        submitting = true
        defer { submitting = false }
        var body: [String: Any] = ["answers": answers]
        if let memberId = session.memberId { body["member_id"] = memberId }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/care/burnout", method: "POST", body: body,
                token: session.token, language: session.language))
            result = data
            errorText = nil
        } catch {
            errorText = "提交失败：\(error.localizedDescription)"
        }
    }
}
