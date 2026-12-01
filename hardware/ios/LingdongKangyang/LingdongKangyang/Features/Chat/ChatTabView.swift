import SwiftUI

struct ChatBubble: Identifiable {
    enum Role { case user, assistant }

    let id = UUID()
    let role: Role
    var text: String
    var streaming: Bool = false
}

struct ChatTabView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var messages: [ChatBubble] = []
    @State private var input = ""
    @State private var streaming = false
    @State private var errorText: String?
    @State private var conversationId: String?
    @State private var showVoice = false

    private var defaults: [String] {
        [
            L10n.t("chat.q1", session.language),
            L10n.t("chat.q2", session.language),
            L10n.t("chat.q3", session.language),
            L10n.t("chat.q4", session.language)
        ]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.background.ignoresSafeArea()
                VStack(spacing: 0) {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 12) {
                                if messages.isEmpty {
                                    intro
                                }
                                ForEach(messages) { bubble in
                                    bubbleView(bubble).id(bubble.id)
                                }
                                if let errorText {
                                    Banner(text: errorText, tone: Tokens.hermes)
                                }
                            }
                            .padding(16)
                        }
                        .onChange(of: messages.count) { _ in
                            if let last = messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                        }
                    }
                    inputBar
                }
            }
            .navigationTitle("问询")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showVoice) { VoiceSheet() }
            .onChange(of: session.pendingChatPrompt) { prompt in
                guard let prompt, !prompt.isEmpty else { return }
                session.pendingChatPrompt = nil
                send(prompt)
            }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t("chat.intro.title", session.language))
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Tokens.ink)
            Text("不诊断、不开方、不替代医生；可以问我今天怎么吃、怎么动、身体有没有要注意的。")
                .font(.system(size: 14))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 8) {
                ForEach(defaults, id: \.self) { question in
                    Button {
                        send(question)
                    } label: {
                        HStack {
                            Text(question)
                                .font(.system(size: 15))
                                .foregroundStyle(Tokens.ink)
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.purple)
                        }
                        .padding(12)
                        .background(Tokens.card)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Tokens.border, lineWidth: 1)
                        )
                    }
                }
            }
        }
    }

    private func bubbleView(_ bubble: ChatBubble) -> some View {
        HStack {
            if bubble.role == .user { Spacer(minLength: 40) }
            Text(bubble.text.isEmpty ? (bubble.streaming ? "正在思考…" : "") : bubble.text)
                .font(.system(size: 15))
                .foregroundStyle(bubble.role == .user ? Color.white : Tokens.ink)
                .padding(12)
                .background(bubble.role == .user ? Tokens.purple : Tokens.card)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .fixedSize(horizontal: false, vertical: true)
            if bubble.role == .assistant { Spacer(minLength: 40) }
        }
    }

    private var inputBar: some View {
        HStack(spacing: 10) {
            Button { showVoice = true } label: {
                Image(systemName: "mic.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(Tokens.purple)
                    .frame(width: 40, height: 40)
                    .background(Tokens.purpleSoft.opacity(0.45))
                    .clipShape(Circle())
            }
            TextField(L10n.t("chat.placeholder", session.language), text: $input, axis: .vertical)
                .lineLimit(1...4)
                .font(.system(size: 15))
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(Tokens.card)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            Button {
                send(input)
            } label: {
                Image(systemName: streaming ? "hourglass" : "arrow.up")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(streaming || input.trimmingCharacters(in: .whitespaces).isEmpty ? Tokens.sub : Tokens.purple)
                    .clipShape(Circle())
            }
            .disabled(streaming || input.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Tokens.background)
    }

    @MainActor
    private func send(_ raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !streaming else { return }
        guard let token = session.token, let memberId = session.memberId, !token.isEmpty, !memberId.isEmpty else {
            errorText = "登录状态已失效，请重新登录"
            return
        }
        errorText = nil
        input = ""
        messages.append(ChatBubble(role: .user, text: text))
        let bubble = ChatBubble(role: .assistant, text: "", streaming: true)
        messages.append(bubble)
        let index = messages.count - 1
        streaming = true

        Task {
            do {
                for try await event in ChatService.stream(
                    text: text,
                    memberId: memberId,
                    conversationId: conversationId,
                    token: token,
                    language: session.language
                ) {
                    switch event {
                    case .sentence(let sentence):
                        messages[index].text += sentence
                    case .done(let full, let cid):
                        if messages[index].text.isEmpty, !full.isEmpty { messages[index].text = full }
                        if let cid { conversationId = cid }
                    }
                }
            } catch {
                let message = error.localizedDescription
                errorText = message.contains("402") ? "TOKEN 额度不足，请到会员中心购买后再试" : message
                if messages[index].text.isEmpty { messages.remove(at: index) }
            }
            messages[index].streaming = false
            streaming = false
        }
    }
}

