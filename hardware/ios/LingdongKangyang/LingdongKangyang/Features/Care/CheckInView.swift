import SwiftUI

/// 报个平安：对照 Android `CheckInActivity`（POST /api/v1/care/check-in）。
struct CheckInView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var status = ""
    @State private var sending = false
    @State private var errorText: String?

    private let kinds: [(String, String)] = [
        ("wake", "我起床了"), ("out", "我出门了"), ("back", "我回来了"), ("safe", "报个平安")
    ]

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "CHECK IN", title: "报个平安",
                               subtitle: "点一下，家人就会收到消息，不用打电话。")
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(kinds, id: \.0) { kind in
                                Button {
                                    Task { await send(kind.0, kind.1) }
                                } label: {
                                    Text(kind.1)
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(Tokens.purpleDeep)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 44)
                                        .background(Tokens.lavender)
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .disabled(sending)
                            }
                        }
                    }
                    if !status.isEmpty {
                        Text(status)
                            .font(.system(size: 13))
                            .foregroundStyle(Tokens.green)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    if let errorText { Banner(text: errorText) }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
        }
        .navigationTitle("报个平安")
        .navigationBarTitleDisplayMode(.inline)
    }

    @MainActor
    private func send(_ kind: String, _ label: String) async {
        claiming()
        var body: [String: Any] = ["kind": kind]
        if let memberId = session.memberId { body["member_id"] = memberId }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/care/check-in", method: "POST", body: body,
                token: session.token, language: session.language))
            let published = (data["published"] as? Bool) ?? true
            status = published ? "已告诉家人：\(label)" : "刚才已经告诉过家人了。"
            errorText = nil
        } catch {
            errorText = "没发出去：\(error.localizedDescription)，请再试一次。"
        }
    }

    private func claiming() {
        sending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { sending = false }
    }
}
