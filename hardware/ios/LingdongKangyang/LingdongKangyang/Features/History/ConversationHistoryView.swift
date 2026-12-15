import SwiftUI

struct ConversationHistoryView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var conversations: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var selected: [String: Any]?
    @State private var messages: [[String: Any]] = []
    @State private var loadingMessages = false
    @State private var deleteTarget: [String: Any]?
    @State private var showDeleteConfirm = false

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    PageHeader(eyebrow: "HISTORY",
                               title: L10n.t("history.title", session.language),
                               subtitle: L10n.t("history.subtitle", session.language))
                    if loading && conversations.isEmpty {
                        LoadingBar()
                    } else if conversations.isEmpty {
                        HeroCard { EmptyState(icon: "clock.arrow.circlepath", title: "还没有历史问询") }
                    } else {
                        ForEach(Array(conversations.enumerated()), id: \.offset) { _, item in
                            Button { Task { await open(item) } } label: {
                                conversationRow(item)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button(role: .destructive) {
                                    deleteTarget = item
                                    showDeleteConfirm = true
                                } label: {
                                    Label(L10n.t("history.delete", session.language),
                                          systemImage: "trash")
                                }
                            }
                        }
                    }
                    if let errorText { Banner(text: errorText) }
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle(L10n.t("history.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .sheet(item: Binding(
            get: { selected.map { ConversationBox(value: $0) } },
            set: { if $0 == nil { selected = nil } }
        )) { box in
            messagesSheet(box.value)
        }
        .confirmationDialog(L10n.t("history.delete", session.language),
                            isPresented: $showDeleteConfirm,
                            presenting: deleteTarget) { item in
            Button(L10n.t("common.delete", session.language), role: .destructive) {
                Task { await delete(item) }
            }
            Button(L10n.t("common.cancel", session.language), role: .cancel) {}
        } message: { _ in
            Text(L10n.t("history.delete.note", session.language))
        }
    }

    private func conversationRow(_ item: [String: Any]) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(item.str("title") ?? "未命名问询")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                        .lineLimit(2)
                    Spacer()
                    // 2026-12-15：对齐 Android `CommunicationRecordsActivity`
                    // 的「共 N 条问答」——后端字段是 `total_messages`，
                    // 原实现只读 `message_count`，导致同一份数据在 iOS 上不显示条数。
                    if let count = item.integer("total_messages") ?? item.integer("message_count") {
                        Chip(text: "\(count) 条问答", tint: Tokens.sub)
                    }
                }
                if let at = item.str("updated_at") ?? item.str("created_at") {
                    Text(String(at.prefix(16)))
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
            }
        }
    }

    private func messagesSheet(_ conversation: [String: Any]) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if loadingMessages {
                        LoadingBar()
                    } else if messages.isEmpty {
                        EmptyState(icon: "text.bubble", title: "没有消息")
                    } else {
                        ForEach(Array(messages.enumerated()), id: \.offset) { _, message in
                            let isUser = (message.str("role") ?? "") == "user"
                            HStack {
                                if isUser { Spacer(minLength: 30) }
                                Text(message.str("content") ?? message.str("text") ?? "")
                                    .font(.system(size: 14))
                                    .foregroundStyle(isUser ? .white : Tokens.ink)
                                    .padding(10)
                                    .background(isUser ? Tokens.purple : Tokens.card)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                if !isUser { Spacer(minLength: 30) }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .navigationTitle(conversation.str("title") ?? "会话")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // 2026-12-15：对齐 Android `CommunicationRecordsActivity.share()`。
                // Android 用系统分享 Intent 把整段问答导出为文本；iOS 对应 `ShareLink`。
                ToolbarItem(placement: .topBarLeading) {
                    ShareLink(item: shareText(conversation)) {
                        // CI 实测过 `missing argument for parameter #2 in call`：
                        // 根因是 `L10n.t` 需要 **(key, language) 两个参数**，
                        // 当时只传了 key，编译器把 `systemImage:` 当成第二个参数位，
                        // 于是报「第 2 个参数缺失」并提示补 `, <#String#>`。
                        // 这里显式传 session.language，并用 `SwiftUI.` 前缀避免任何歧义。
                        SwiftUI.Label(L10n.t("history.share", session.language),
                                      systemImage: "square.and.arrow.up")
                    }
                    .disabled(messages.isEmpty)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("继续问询") {
                        if let id = conversation.str("id") ?? conversation.str("conversation_id") {
                            session.conversationId = id
                        }
                        selected = nil
                    }
                }
            }
        }
    }

    /// 把整段问答拼成可分享文本（对齐 Android `share()` 的导出格式）。
    private func shareText(_ conversation: [String: Any]) -> String {
        var lines: [String] = []
        let title = conversation.str("title") ?? L10n.t("history.title", session.language)
        lines.append(title)
        if let at = conversation.str("updated_at") ?? conversation.str("created_at") {
            lines.append(String(at.prefix(16)))
        }
        lines.append("")
        for message in messages {
            let isUser = (message.str("role") ?? "") == "user"
            let who = isUser ? L10n.t("history.role.user", session.language)
                             : L10n.t("history.role.assistant", session.language)
            let text = message.str("content") ?? message.str("text") ?? ""
            guard !text.isEmpty else { continue }
            lines.append("\(who)：\(text)")
        }
        return lines.joined(separator: "\n")
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/conversations/me",
                token: session.token,
                language: session.language
            )
            if let dict = payload as? [String: Any] {
                conversations = dict.listOfDicts("items")
                if conversations.isEmpty { conversations = dict.listOfDicts("conversations") }
            } else if let list = payload as? [Any] {
                conversations = list.compactMap { $0 as? [String: Any] }
            }
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func delete(_ conversation: [String: Any]) async {
        guard let id = conversation.str("id") ?? conversation.str("conversation_id"),
              !id.isEmpty else { return }
        do {
            // 后端成功时 Data 为 null，payload() 会误判“未返回数据”，这里只校验 HTTP 状态。
            _ = try await APIClient.raw(
                "/api/v1/conversations/delete",
                method: "POST",
                body: ["conversation_id": id],
                token: session.token,
                language: session.language
            )
            conversations.removeAll {
                ($0.str("id") ?? $0.str("conversation_id")) == id
            }
            if session.conversationId == id {
                session.conversationId = nil
            }
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func open(_ conversation: [String: Any]) async {
        selected = conversation
        loadingMessages = true
        messages = []
        defer { loadingMessages = false }
        guard let id = conversation.str("id") ?? conversation.str("conversation_id") else { return }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/conversations/messages",
                method: "POST",
                body: ["conversation_id": id],
                token: session.token,
                language: session.language
            )
            if let list = payload as? [Any] {
                messages = list.compactMap { $0 as? [String: Any] }
            } else {
                messages = APIClient.dict(payload).listOfDicts("items")
            }
        } catch {
            errorText = error.localizedDescription
        }
    }
}

private struct ConversationBox: Identifiable {
    let value: [String: Any]
    var id: String { value.str("id") ?? value.str("conversation_id") ?? UUID().uuidString }
}
