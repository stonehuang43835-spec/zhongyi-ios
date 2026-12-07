import SwiftUI

/// 语音与方言：对照 Android `DialectActivity`（GET/PUT /api/v1/care/dialect）。
struct DialectView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var current = "mandarin"
    @State private var options: [[String: Any]] = []
    @State private var loading = false
    @State private var saving = false
    @State private var message: String?
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "DIALECT", title: "语音与方言",
                               subtitle: "选一种更熟悉的说话方式，语音问询会尽量按它识别。")
                    if let errorText { Banner(text: errorText) }
                    if let message { Banner(text: message, tone: Tokens.green) }
                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(title: "可选方言")
                            if loading && options.isEmpty { LoadingBar() }
                            ForEach(Array(options.enumerated()), id: \.offset) { _, item in
                                let code = item.str("code") ?? item.str("value") ?? ""
                                let label = item.str("label") ?? item.str("name") ?? code
                                Button {
                                    Task { await select(code) }
                                } label: {
                                    HStack {
                                        Text(label)
                                            .font(.system(size: 14))
                                            .foregroundStyle(Tokens.ink)
                                        Spacer()
                                        if code == current {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(Tokens.purple)
                                        }
                                    }
                                    .padding(.vertical, 8)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .disabled(saving)
                            }
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle("语音与方言")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/care/dialect",
                token: session.token, language: session.language))
            current = data.str("dialect") ?? "mandarin"
            options = (data["options"] as? [[String: Any]]) ?? []
            errorText = nil
        } catch {
            errorText = "方言设置读取失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func select(_ code: String) async {
        guard !code.isEmpty, code != current else { return }
        saving = true
        defer { saving = false }
        var body: [String: Any] = ["dialect": code]
        if let memberId = session.memberId { body["member_id"] = memberId }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/care/dialect", method: "PUT", body: body,
                token: session.token, language: session.language))
            current = data.str("dialect") ?? code
            message = "已切换到：\(data.str("label") ?? code)"
            errorText = nil
        } catch {
            errorText = "切换失败：\(error.localizedDescription)"
        }
    }
}
