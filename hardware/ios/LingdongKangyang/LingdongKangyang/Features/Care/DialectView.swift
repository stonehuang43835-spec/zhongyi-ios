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
                            // 2026-12-15：对齐 Android 的当前状态提示
                            // `current` 是方言 code，从 options 里找它的 label
                            if let cur = options.first(where: { $0.str("code") == current }),
                               let label = cur.str("label"), !label.isEmpty {
                                Text("当前：" + label)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Tokens.purpleDeep)
                            }
                            // 对齐 Android DialectActivity 的说明文案
                            Text("选好后，小安回答时会换成这个口吻；血压、睡眠等数据和就医提示不会变。")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                            if loading && options.isEmpty {
                                Text("正在读取…")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                                LoadingBar()
                            }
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
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Text("返回")
                    .font(.system(size: 14))
                    .foregroundStyle(Tokens.purpleDeep)
                    .accessibilityLabel("返回")
            }
        }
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
            errorText = "读取失败：" + error.localizedDescription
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
            message = "已切换到：" + (data.str("label") ?? code)
            errorText = nil
        } catch {
            errorText = "保存失败：" + error.localizedDescription
        }
    }
}
