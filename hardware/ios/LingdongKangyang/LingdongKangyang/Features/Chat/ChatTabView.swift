import SwiftUI

struct ChatBubble: Identifiable {
    enum Role { case user, assistant }

    let id = UUID()
    let role: Role
    var text: String
    var streaming: Bool = false
}

/// 对照 Android `ChatFragment`：顶部「康养陪伴」身份头 → 开场白 → 场景快捷 chips → 输入栏（附件/语音/发送）。
struct ChatTabView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var messages: [ChatBubble] = []
    @State private var input = ""
    @State private var streaming = false
    @State private var errorText: String?
    @State private var showVoice = false
    @State private var memberName = ""
    @State private var memberAddress = ""

    private static let starters = ["今日状态", "最近睡不踏实", "喉咙有点不舒服", "今天适合做什么"]

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.background.ignoresSafeArea()
                VStack(spacing: 0) {
                    header
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 12) {
                                greetingBubble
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
                    starterChips
                    Text("AI 康养师仅作康养参考，不替代医生诊疗；急症请立即拨打 120。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.muted)
                        .lineSpacing(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 18)
                        .padding(.bottom, 8)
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
            .task {
                await loadName()
                await restoreConversation()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text("康")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Tokens.purple)
                .frame(width: 44, height: 44)
                .background(Tokens.purpleSoft.opacity(0.6))
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("康养陪伴")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Circle().fill(Tokens.green).frame(width: 7, height: 7)
                }
                Text("带着你的档案，慢慢聊")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
            }
            Spacer()
            Button { startNewChat() } label: {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 15))
                    .foregroundStyle(Tokens.ink)
                    .frame(width: 38, height: 38)
                    .background(Tokens.card)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Tokens.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("新对话")
            NavigationLink { ConversationHistoryView() } label: {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 15))
                    .foregroundStyle(Tokens.ink)
                    .frame(width: 38, height: 38)
                    .background(Tokens.card)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Tokens.border, lineWidth: 1))
            }
            NavigationLink { HealthArchiveView() } label: {
                Image(systemName: "folder.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(Tokens.ink)
                    .frame(width: 38, height: 38)
                    .background(Tokens.card)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Tokens.border, lineWidth: 1))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var greetingBubble: some View {
        HStack(alignment: .top, spacing: 8) {
            Text("康")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Tokens.purple)
                .frame(width: 30, height: 30)
                .background(Tokens.purpleSoft.opacity(0.6))
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 6) {
                Text("康养陪伴")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.purple)
                Text(greeting)
                    .font(.system(size: 15))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .background(Tokens.card)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            Spacer(minLength: 30)
        }
    }

    private var greeting: String {
        let who = memberAddress.isEmpty ? memberName : memberAddress
        let hello = who.isEmpty ? "你好。" : "你好，\(who)。"
        return hello + "今天身体和心情怎么样？可以按自己的节奏描述，和我沟通康养相关问题。"
    }

    private var starterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Self.starters, id: \.self) { text in
                    Button { send(text) } label: {
                        Text(text)
                            .font(.system(size: 13))
                            .foregroundStyle(Tokens.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Tokens.card)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Tokens.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    private func bubbleView(_ bubble: ChatBubble) -> some View {
        HStack {
            if bubble.role == .user { Spacer(minLength: 40) }
            Text(bubble.role == .assistant
                 ? withSalutation(displayText(bubble.text.isEmpty ? (bubble.streaming ? "正在思考…" : "") : bubble.text))
                 : displayText(bubble.text))
                .font(.system(size: 15))
                .foregroundStyle(bubble.role == .user ? Color.white : Tokens.ink)
                .padding(12)
                .background(bubble.role == .user ? Tokens.purple : Tokens.card)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .fixedSize(horizontal: false, vertical: true)
            if bubble.role == .assistant { Spacer(minLength: 40) }
        }
    }

    private func displayText(_ text: String) -> String {
        var value = text
        value = value.replacingOccurrences(
            of: "\\[\\[?p=\\s*\\d{1,4}\\s*\\]\\]?",
            with: "",
            options: .regularExpression
        )
        value = value.replacingOccurrences(of: "**", with: "")
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 模型偶尔在回答开头直呼全名；统一成“黄叔叔/张奶奶”等。
    private func withSalutation(_ text: String) -> String {
        guard !memberName.isEmpty, !memberAddress.isEmpty, memberAddress != memberName else { return text }
        let limit = min(text.count, 48)
        let head = String(text.prefix(limit))
        guard head.contains(memberName) else { return text }
        return head.replacingOccurrences(of: memberName, with: memberAddress)
            + String(text.dropFirst(limit))
    }

    private var inputBar: some View {
        HStack(spacing: 10) {
            NavigationLink { RecordsCenterView() } label: {
                Image(systemName: "paperclip")
                    .font(.system(size: 16))
                    .foregroundStyle(Tokens.sub)
                    .frame(width: 38, height: 38)
            }
            Button { showVoice = true } label: {
                Image(systemName: "mic.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(Tokens.purple)
                    .frame(width: 34, height: 34)
                    .background(Tokens.purpleSoft.opacity(0.45))
                    .clipShape(Circle())
            }
            TextField("说说此刻的感受，或想问的一件事…", text: $input, axis: .vertical)
                .lineLimit(1...4)
                .font(.system(size: 15))
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(Tokens.card)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            Button {
                send(input)
            } label: {
                Image(systemName: streaming ? "hourglass" : "paperplane.fill")
                    .font(.system(size: 15, weight: .semibold))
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
    private func loadName() async {
        guard memberName.isEmpty, let memberId = session.memberId, !memberId.isEmpty else { return }
        if let dossier = try? await session.api.dossier(memberId: memberId) {
            memberName = dossier.str("name") ?? dossier.obj("member").str("name") ?? ""
            let member = dossier.obj("member")
            let basic = dossier.obj("profile").obj("basic_info")
            let gender = member.str("gender") ?? basic.str("gender")
            let birth = member.str("birth_date") ?? basic.str("birth_date")
            memberAddress = MemberSalutation.of(name: memberName, gender: gender, birthDate: birth)
        }
    }

    /// 从历史页「继续问询」回到问询页时，把该会话已有消息回填，避免只剩新气泡。
    @MainActor
    private func restoreConversation() async {
        guard messages.isEmpty,
              let cid = session.conversationId, !cid.isEmpty,
              let token = session.token, !token.isEmpty else { return }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/conversations/messages",
                method: "POST",
                body: ["conversation_id": cid],
                token: token,
                language: session.language
            )
            let rows: [[String: Any]]
            if let list = payload as? [Any] {
                rows = list.compactMap { $0 as? [String: Any] }
            } else if let dict = payload as? [String: Any] {
                rows = dict.listOfDicts("items")
            } else {
                return
            }
            let restored = rows.compactMap { row -> ChatBubble? in
                let role = (row.str("role") ?? "").lowercased()
                let text = displayText(row.str("content") ?? row.str("text") ?? "")
                guard !text.isEmpty else { return nil }
                return ChatBubble(role: role == "user" ? .user : .assistant, text: text)
            }
            if !restored.isEmpty { messages = restored }
        } catch {
            // 历史回填失败不阻塞新消息；后端仍按 conversation_id 续上下文
        }
    }

    @MainActor
    private func startNewChat() {
        session.conversationId = nil
        messages.removeAll()
        errorText = nil
        input = ""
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
            await streamReply(text: text, memberId: memberId, token: token,
                              index: index, attempt: 0)
        }
    }

    @MainActor
    private func streamReply(text: String, memberId: String, token: String,
                             index: Int, attempt: Int) async {
        do {
            for try await event in ChatService.stream(
                text: text,
                memberId: memberId,
                conversationId: session.conversationId,
                token: token,
                language: session.language,
                bpCalibration: BpCalibrationStore.load()
            ) {
                switch event {
                case .sentence(let sentence):
                    if messages.indices.contains(index) { messages[index].text += sentence }
                case .done(let full, let cid):
                    if messages.indices.contains(index), messages[index].text.isEmpty, !full.isEmpty {
                        messages[index].text = full
                    }
                    if let cid { session.conversationId = cid }
                }
            }
        } catch {
            let message = error.localizedDescription
            // 首败自动重试一次；只有“会话不存在/404”才清空会话，普通网络错误保留上下文。
            if attempt == 0 {
                if message.contains("404") || (message.contains("会话") && message.contains("不存在")) {
                    session.conversationId = nil
                }
                if messages.indices.contains(index) { messages[index].text = "" }
                await streamReply(text: text, memberId: memberId, token: token,
                                  index: index, attempt: 1)
                return
            }
            errorText = message.contains("402") ? "TOKEN 额度不足，请到会员中心购买后再试" : message
            if messages.indices.contains(index), messages[index].text.isEmpty {
                messages.remove(at: index)
            }
        }
        if messages.indices.contains(index) {
            messages[index].streaming = false
        }
        streaming = false
    }
}
