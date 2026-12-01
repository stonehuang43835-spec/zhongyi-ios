import SwiftUI

struct CoachConsultationsView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var items: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var selected: ConsultationBox?
    @State private var messages: [[String: Any]] = []
    @State private var loadingMessages = false
    @State private var draft = ""

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if loading && items.isEmpty {
                        LoadingBar()
                    } else if items.isEmpty {
                        HeroCard { EmptyState(icon: "bubble.left.and.bubble.right", title: "还没有咨询") }
                    } else {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            Button { Task { await open(item) } } label: { row(item) }
                                .buttonStyle(.plain)
                        }
                    }
                    if let errorText { Banner(text: errorText) }
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle("我的咨询")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .sheet(item: $selected) { box in
            detailSheet(box.value)
        }
    }

    private func row(_ item: [String: Any]) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(item.str("coach_name") ?? item.str("title") ?? "咨询")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    if let status = item.str("status") {
                        Chip(text: statusLabel(status), tint: status == "answered" ? Tokens.green : Tokens.sub)
                    }
                }
                if let question = item.str("question"), !question.isEmpty {
                    Text(question)
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                        .lineLimit(2)
                }
                if let at = item.str("created_at") {
                    Text(String(at.prefix(16)))
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
            }
        }
    }

    private func detailSheet(_ item: [String: Any]) -> some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        if loadingMessages {
                            LoadingBar()
                        } else {
                            ForEach(Array(messages.enumerated()), id: \.offset) { _, message in
                                bubble(message)
                            }
                        }
                    }
                    .padding(16)
                }
                HStack(spacing: 8) {
                    TextField("继续追问…", text: $draft, axis: .vertical)
                        .lineLimit(1...3)
                        .padding(10)
                        .background(Tokens.background)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Button {
                        Task { await send(item) }
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(draft.trimmingCharacters(in: .whitespaces).isEmpty ? Tokens.sub : Tokens.purple)
                            .clipShape(Circle())
                    }
                    .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(12)
            }
            .navigationTitle(item.str("coach_name") ?? "咨询详情")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func bubble(_ message: [String: Any]) -> some View {
        let role = message.str("role") ?? message.str("sender") ?? "user"
        let isUser = role == "user" || role == "member"
        return HStack {
            if isUser { Spacer(minLength: 24) }
            Text(message.str("content") ?? message.str("text") ?? "")
                .font(.system(size: 14))
                .foregroundStyle(isUser ? .white : Tokens.ink)
                .padding(10)
                .background(isUser ? Tokens.purple : Tokens.card)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            if !isUser { Spacer(minLength: 24) }
        }
    }

    private func statusLabel(_ status: String) -> String {
        switch status {
        case "pending": return "待回复"
        case "answered": return "已回复"
        case "closed": return "已结束"
        default: return status
        }
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/coach-consultations", token: session.token, language: session.language)
            if let dict = payload as? [String: Any] {
                items = dict.listOfDicts("items")
            } else if let list = payload as? [Any] {
                items = list.compactMap { $0 as? [String: Any] }
            }
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func open(_ item: [String: Any]) async {
        selected = ConsultationBox(value: item)
        messages = []
        guard let id = item.str("id") else { return }
        loadingMessages = true
        defer { loadingMessages = false }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/coach-consultations/\(id)", token: session.token, language: session.language)
            let dict = APIClient.dict(payload)
            messages = dict.listOfDicts("messages")
            if messages.isEmpty, let question = dict.str("question") {
                messages = [["role": "user", "content": question]]
            }
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func send(_ item: [String: Any]) async {
        guard let id = item.str("id") else { return }
        let content = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else { return }
        do {
            _ = try await APIClient.payload(
                "/api/v1/coach-consultations/\(id)/messages",
                method: "POST",
                body: ["content": content],
                token: session.token,
                language: session.language
            )
            draft = ""
            await open(item)
        } catch {
            errorText = error.localizedDescription
        }
    }
}

private struct ConsultationBox: Identifiable {
    let value: [String: Any]
    var id: String { value.str("id") ?? UUID().uuidString }
}
