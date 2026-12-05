import SwiftUI

/// 语音记录：对照 Android `VoiceHistoryActivity`（GET /api/v1/voice/utterances?limit=50）。
struct VoiceHistoryView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var items: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var message: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    PageHeader(eyebrow: "VOICE HISTORY", title: "语音记录",
                               subtitle: "语音对话与指令的识别结果，可转成提醒。")
                    if loading && items.isEmpty { HeroCard { LoadingBar() } }
                    if let errorText { Banner(text: errorText) }
                    if let message { Banner(text: message, tone: Tokens.green) }
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        row(item)
                    }
                    if !loading && items.isEmpty {
                        HeroCard { EmptyState(icon: "waveform", title: "还没有语音记录", message: "对小安说话后，识别结果会出现在这里。") }
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle("语音记录")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func row(_ item: [String: Any]) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(formatTime(item.str("created_at") ?? ""))
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                    Spacer()
                    Chip(text: statusLabel(item.str("status") ?? ""), tint: Tokens.purple)
                    if let intent = item.str("intent"), !intent.isEmpty {
                        Chip(text: intentLabel(intent), tint: Tokens.purple)
                    }
                }
                Text(item.str("transcript").flatMap { $0.isEmpty ? nil : $0 } ?? "（无转写）")
                    .font(.system(size: 14))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    Button {
                        Task { await makeReminder(item) }
                    } label: {
                        Text("转成提醒")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Tokens.purpleDeep)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 32)
                            .background(Tokens.lavender)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func formatTime(_ raw: String) -> String {
        guard !raw.isEmpty else { return "" }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = iso.date(from: raw) ?? ISO8601DateFormatter().date(from: raw)
        guard let date else { return String(raw.prefix(16)) }
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        return formatter.string(from: date)
    }

    private func statusLabel(_ raw: String) -> String {
        switch raw.lowercased() {
        case "done", "success", "completed": return "已识别"
        case "failed", "error": return "失败"
        case "pending", "processing": return "处理中"
        default: return raw.isEmpty ? "记录" : raw
        }
    }

    private func intentLabel(_ raw: String) -> String {
        switch raw {
        case "record": return "记录"
        case "query": return "查询"
        case "reminder": return "提醒"
        case "chat": return "对话"
        default: return raw
        }
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/voice/utterances?limit=50",
                token: session.token,
                language: session.language
            ))
            items = (data["items"] as? [[String: Any]]) ?? []
            errorText = nil
        } catch {
            errorText = "语音记录读取失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func makeReminder(_ item: [String: Any]) async {
        guard let memberId = session.memberId else { return }
        let transcript = item.str("transcript") ?? ""
        guard !transcript.isEmpty else { return }
        let due = ISO8601DateFormatter().string(from: Date().addingTimeInterval(3600))
        let body: [String: Any] = [
            "title": String(transcript.prefix(20)),
            "due_at": String(due.prefix(19)),
            "member_id": memberId,
            "body": transcript,
            "frequency": "once",
            "source_type": "voice_utterance",
            "source_id": item.str("id") ?? ""
        ]
        do {
            _ = try await APIClient.payload("/api/v1/reminders/events", method: "POST",
                                            body: body, token: session.token, language: session.language)
            message = "已从这条语音创建提醒"
        } catch {
            errorText = "创建提醒失败：\(error.localizedDescription)"
        }
    }
}
