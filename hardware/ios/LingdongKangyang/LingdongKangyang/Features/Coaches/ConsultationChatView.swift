import SwiftUI

/// 咨询会话（iOS）——对齐 Android `ConsultationChatActivity`（512 行）。
///
/// 功能与内容 100% 对齐 Android，布局按 iOS 平台惯例（气泡 + 底部输入栏）。
///
/// 用户与康养师共用同一页，靠 `mode` 区分：
/// - `mode=user`（默认）：`GET/POST /api/v1/coach-consultations/{id}[/messages]`
/// - `mode=coach`：`GET/POST /api/v1/professional/consultations/{id}[/messages]`
///
/// 与 iOS 已有的 `CoachConsultationsView`（列表页 + sheet 内嵌会话）的区别：
/// 本页是**独立会话页**，补齐了 Android 有而 iOS 列表页缺失的能力：
///   ① 康养师端（coach）接口分支；
///   ② `final_advice`「最终建议」system 气泡；
///   ③ `sender_role` 字段兼容（列表页只认 `role`/`sender`）；
///   ④ 完整状态标签（open/pending/in_progress/closed/cancelled）；
///   ⑤ 空态「还没有消息，先打个招呼吧。」与加载遮罩 + 重试；
///   ⑥ 标题合成规则（coach_name · title）。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct ConsultationChatView: View {
    @EnvironmentObject private var session: SessionStore

    /// "coach" = 康养师视角；其他值 = 用户视角。
    var mode: String = "user"
    /// 会话 id（Android `consultation_id`）。
    let consultationId: String
    /// 初始标题（Android `title`），详情返回后会覆盖。
    var initialTitle: String = ""

    @StateObject private var model = ConsultationChatModel()

    private var coachMode: Bool { mode == "coach" }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                Divider().overlay(Tokens.border)
                messageList
                Divider().overlay(Tokens.border)
                composer
            }
        }
        .navigationTitle(model.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load(session: session, mode: mode,
                                 consultationId: consultationId,
                                 initialTitle: initialTitle) }
    }

    // MARK: - 头部（对应 Android header()）

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(coachMode
                 ? L10n.t("consult.eyebrow.coach", session.language)
                 : L10n.t("consult.eyebrow.user", session.language))
                .font(.system(size: 9, weight: .bold))
                .tracking(1.44)
                .foregroundStyle(Tokens.purple)
            HStack(alignment: .firstTextBaseline) {
                Text(model.title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer()
                Button {
                    Task { await model.reload(session: session) }
                } label: {
                    Text(L10n.t("common.refresh", session.language))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purpleDeep)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 30)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(model.loading)
            }
            Text(model.subtitle(coachMode: coachMode, language: session.language))
                .font(.system(size: 10))
                .foregroundStyle(Tokens.sub)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.background)
    }

    // MARK: - 消息列表（对应 Android renderMessages + MessageAdapter）

    private var messageList: some View {
        ScrollViewReader { proxy in
            ZStack {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(model.messages.enumerated()), id: \.offset) { index, message in
                            row(message, coachMode: coachMode)
                                .id(index)
                        }
                        Color.clear.frame(height: 1).id("bottom")
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }

                // 空态：「还没有消息，先打个招呼吧。」
                if model.messages.isEmpty && !model.loading {
                    Text(L10n.t("consult.empty", session.language))
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                }

                // 加载遮罩 + 重试（对应 Android buildOverlay/holdOverlay/showOverlay）
                if model.loading && model.messages.isEmpty {
                    overlayCard(
                        text: L10n.t("consult.loading", session.language),
                        showRetry: false)
                } else if let error = model.loadError, model.messages.isEmpty {
                    overlayCard(text: error, showRetry: true)
                }
            }
            .onChange(of: model.messages.count) { _ in
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
        }
    }

    private func overlayCard(text: String, showRetry: Bool) -> some View {
        VStack(spacing: 12) {
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(Tokens.sub)
                .multilineTextAlignment(.center)
            if showRetry {
                Button {
                    Task { await model.reload(session: session) }
                } label: {
                    Text(L10n.t("common.reload", session.language))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purpleDeep)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 34)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(maxWidth: 260)
        .background(Tokens.card)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .stroke(Tokens.border, lineWidth: 1))
    }

    /// 单条消息：system（居中浅紫块）/ mine（右紫底白字）/ other（左白底深字）。
    @ViewBuilder
    private func row(_ message: ConsultationMessage, coachMode: Bool) -> some View {
        if message.role == "system" {
            Text(message.content)
                .font(.system(size: 12))
                .foregroundStyle(Tokens.purpleDeep)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Tokens.lavender)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        } else {
            let mine = coachMode ? message.role == "coach" : message.role == "user"
            VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
                HStack {
                    if mine { Spacer(minLength: 48) }
                    Text(message.content)
                        .font(.system(size: 13))
                        .foregroundStyle(mine ? .white : Tokens.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(mine ? Tokens.purple : Tokens.card)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    if !mine { Spacer(minLength: 48) }
                }
                if !message.time.isEmpty {
                    Text(message.time)
                        .font(.system(size: 9))
                        .foregroundStyle(Tokens.muted)
                        .padding(mine ? .trailing : .leading, 2)
                }
            }
        }
    }

    // MARK: - 输入栏（对应 Android composer()）

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField(L10n.t("consult.placeholder", session.language), text: $model.draft, axis: .vertical)
                .font(.system(size: 13))
                .lineLimit(1...4)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Tokens.soft)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            Button {
                Task { await model.send(session: session) }
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(model.canSend ? Tokens.purple : Tokens.purple.opacity(0.4))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(!model.canSend)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Tokens.card)
    }
}

// MARK: - 模型（逐条对齐 Android 字段与分支）

/// 消息模型（对应 Android `ChatMessage`）。
struct ConsultationMessage {
    let role: String
    let content: String
    let time: String
}

@MainActor
final class ConsultationChatModel: ObservableObject {
    @Published var title = ""
    @Published var messages: [ConsultationMessage] = []
    @Published var draft = ""
    @Published var loading = false
    @Published var loadError: String?
    @Published var sending = false

    /// 详情接口返回的副标题片段（状态、康养师名）。
    @Published var statusLabel = ""
    @Published var coachName = ""

    private var consultationId = ""
    private var coachMode = false
    private var storedLanguage = "zh-CN"
    private var token: String?

    var canSend: Bool {
        !sending && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func subtitle(coachMode: Bool, language: String) -> String {
        var parts = [coachMode
                     ? L10n.t("consult.subtitle.coach", language)
                     : L10n.t("consult.subtitle.user", language)]
        if !statusLabel.isEmpty { parts.append(statusLabel) }
        if !coachName.isEmpty && !coachMode { parts.append(coachName) }
        return parts.joined(separator: " · ")
    }

    // MARK: 路径（对应 Android detailPath()/messagesPath()）

    private var detailPath: String {
        coachMode
            ? "/api/v1/professional/consultations/\(consultationId)"
            : "/api/v1/coach-consultations/\(consultationId)"
    }

    private var messagesPath: String {
        coachMode
            ? "/api/v1/professional/consultations/\(consultationId)/messages"
            : "/api/v1/coach-consultations/\(consultationId)/messages"
    }

    func load(session: SessionStore, mode: String, consultationId: String,
              initialTitle: String) async {
        guard self.consultationId.isEmpty else { return }   // .task 可能重复触发
        self.coachMode = (mode == "coach")
        self.consultationId = consultationId
        self.token = session.token
        self.storedLanguage = session.language
        self.title = initialTitle.isEmpty
            ? L10n.t("consult.title", session.language)
            : initialTitle

        // 对应 Android：会话 id 为空时直接提示，不发请求
        if consultationId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            loadError = L10n.t("consult.missing", session.language)
            return
        }
        await reload(session: session)
    }

    func reload(session: SessionStore) async {
        token = session.token
        storedLanguage = session.language
        guard !consultationId.isEmpty else { return }
        loading = true
        loadError = nil
        defer { loading = false }
        do {
            let payload = try await APIClient.payload(
                detailPath, token: token, language: session.language)
            let data = APIClient.dict(payload)
            guard !data.isEmpty else {
                loadError = L10n.t("consult.emptyDetail", session.language)
                return
            }
            applyDetail(data)
            renderMessages(data)
        } catch {
            loadError = APIClient.clean(error.localizedDescription)
        }
    }

    /// 对应 Android applyDetail()：标题与副标题的合成规则逐条一致。
    private func applyDetail(_ data: [String: Any]) {
        let coach = data.str("coach_name") ?? ""
        let rawTitle = data.str("title") ?? ""
        statusLabel = Self.statusLabel(data.str("status") ?? "",
                                        language: storedLanguage)
        coachName = coach

        let head: String
        if coachMode {
            head = rawTitle.isEmpty ? L10n.t("consult.title", storedLanguage) : rawTitle
        } else if !coach.isEmpty {
            head = (rawTitle.isEmpty || rawTitle.hasPrefix(coach))
                ? coach
                : coach + " · " + rawTitle
        } else {
            head = rawTitle.isEmpty ? L10n.t("consult.title", storedLanguage) : rawTitle
        }
        title = head
    }

    /// 对应 Android renderMessages()：`sender_role` 优先，其次 `role`；
    /// 末尾追加 `final_advice` 作为 system 气泡。
    private func renderMessages(_ data: [String: Any]) {
        var result: [ConsultationMessage] = []
        for item in data.listOfDicts("messages") {
            var role = item.str("sender_role") ?? ""
            if role.isEmpty { role = item.str("role") ?? "" }
            let content = item.str("content") ?? ""
            if content.isEmpty { continue }
            result.append(ConsultationMessage(
                role: role,
                content: content,
                time: Self.prettyTime(item.str("created_at"))))
        }
        let finalAdvice = data.str("final_advice") ?? ""
        if !finalAdvice.isEmpty {
            result.append(ConsultationMessage(
                role: "system",
                content: L10n.t("consult.finalAdvice", storedLanguage) + "：\n" + finalAdvice,
                time: Self.prettyTime(data.str("final_advice_at"))))
        }
        messages = result
    }

    func send(session: SessionStore) async {
        guard !sending else { return }
        guard !consultationId.isEmpty else {
            loadError = L10n.t("consult.missingSend", session.language)
            return
        }
        let content = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else { return }
        sending = true
        defer { sending = false }
        do {
            let payload = try await APIClient.payload(
                messagesPath, method: "POST", body: ["content": content],
                token: session.token, language: session.language)
            draft = ""
            let data = APIClient.dict(payload)
            let message = data.obj("message")
            let text = message.str("content") ?? ""
            if text.isEmpty {
                // 未回传消息体：整页重载（与 Android 一致）
                await reload(session: session)
            } else {
                var role = message.str("sender_role") ?? ""
                if role.isEmpty { role = coachMode ? "coach" : "user" }
                messages.append(ConsultationMessage(
                    role: role,
                    content: text,
                    time: Self.prettyTime(message.str("created_at"))))
            }
        } catch {
            loadError = APIClient.clean(error.localizedDescription)
        }
    }

    // MARK: 工具

    /// 状态中文化（对应 Android statusLabel()，五种取值逐条一致）。
    static func statusLabel(_ status: String, language: String) -> String {
        switch status {
        case "open": return L10n.t("consult.status.open", language)
        case "pending": return L10n.t("consult.status.pending", language)
        case "in_progress": return L10n.t("consult.status.inProgress", language)
        case "closed": return L10n.t("consult.status.closed", language)
        case "cancelled": return L10n.t("consult.status.cancelled", language)
        default: return ""
        }
    }

    /// 对应 Android prettyTime()：`T`→空格，超 16 字符截断。
    static func prettyTime(_ iso: String?) -> String {
        guard var text = iso, !text.isEmpty, text != "null" else { return "" }
        text = text.replacingOccurrences(of: "T", with: " ")
        return text.count > 16 ? String(text.prefix(16)) : text
    }
}
