import SwiftUI

/// 康养师 · 升级工单（iOS）——对齐 Android `CoachEscalationsActivity`。
///
/// 能力：列表（待处理 / 处理中 / 已关闭）、认领工单、填写处理备注、关闭工单。
/// 接口：`GET /api/v1/clinical/escalations`、`POST /api/v1/clinical/escalations/{id}/claim`、
/// `POST /api/v1/clinical/escalations/{id}/close`。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct CoachEscalationsManageView: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var model = CoachEscalationsManageModel()

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    PageHeader(
                        eyebrow: L10n.t("coach.esc.eyebrow", session.language),
                        title: L10n.t("coach.esc.title", session.language))

                    if model.loading && model.items.isEmpty {
                        LoadingBar()
                    } else if model.items.isEmpty {
                        HeroCard {
                            EmptyState(icon: "checkmark.seal",
                                       title: L10n.t("coach.esc.empty", session.language))
                        }
                    } else {
                        ForEach(model.items) { item in
                            ticketCard(item)
                        }
                    }

                    if let error = model.errorText {
                        Banner(text: error, tone: Tokens.hermes)
                    }
                    if let notice = model.notice {
                        Banner(text: notice, tone: Tokens.green)
                    }
                }
                .padding(Tokens.padding)
                .padding(.bottom, 28)
            }
            .refreshable { await model.load(session: session) }
        }
        .navigationTitle(L10n.t("coach.esc.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load(session: session) }
        .alert(L10n.t("coach.esc.note.title", session.language),
               isPresented: $model.showNoteDialog) {
            TextField(L10n.t("coach.esc.note.placeholder", session.language),
                      text: $model.noteDraft, axis: .vertical)
                .lineLimit(2...5)
            Button(L10n.t("common.cancel", session.language), role: .cancel) {}
            Button(L10n.t("coach.esc.close", session.language)) {
                Task { await model.closeWithNote(session: session) }
            }
        } message: {
            Text(L10n.t("coach.esc.note.message", session.language))
        }
    }

    private func ticketCard(_ item: CoachEscalationRow) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    // 2026-12-14 截图实测：`level` 为空时 label 返回空串，
                    // 但胶囊背景仍渲染 → 出现**空白椭圆**。故空值不渲染徽标。
                    if !item.levelLabel(language: session.language).isEmpty {
                        Text(item.levelLabel(language: session.language))
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(item.levelTint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(item.levelTint.opacity(0.14))
                            .clipShape(Capsule())
                    }
                    Spacer()
                    Chip(text: item.statusLabel(language: session.language),
                         tint: item.statusTint)
                }
                Text(item.reason)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if !item.contact.isEmpty {
                    Text(L10n.t("coach.esc.contact", session.language) + "：" + item.contact)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                if !item.createdAt.isEmpty {
                    Text(item.createdAt)
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.muted)
                }
                if !item.note.isEmpty {
                    Text(L10n.t("coach.esc.existingNote", session.language) + "：" + item.note)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.purpleDeep)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 8) {
                    if item.status == "pending" || item.status == "open" {
                        GhostButton(title: L10n.t("coach.esc.claim", session.language),
                                    icon: "hand.raised") {
                            Task { await model.claim(item, session: session) }
                        }
                    }
                    if item.status != "closed" {
                        GhostButton(title: L10n.t("coach.esc.close", session.language),
                                    icon: "checkmark.circle") {
                            model.beginClose(item)
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
    }
}

/// 一行工单（对齐 Android `CoachEscalationsActivity` 的字段）。
struct CoachEscalationRow: Identifiable {
    let id: String
    let reason: String
    let level: String
    let status: String
    let contact: String
    let note: String
    let createdAt: String

    var levelTint: Color {
        level == "crisis" ? Tokens.hermes : Tokens.purpleDeep
    }

    var statusTint: Color {
        switch status {
        case "pending", "open": return Tokens.hermes
        case "in_progress": return Tokens.purple
        case "closed", "resolved": return Tokens.green
        default: return Tokens.sub
        }
    }

    func levelLabel(language: String) -> String {
        switch level {
        case "urgent": return L10n.t("escalate.level.urgent", language)
        case "crisis": return L10n.t("escalate.level.crisis", language)
        default: return level
        }
    }

    func statusLabel(language: String) -> String {
        switch status {
        case "pending", "open": return L10n.t("coach.esc.status.pending", language)
        case "in_progress": return L10n.t("coach.esc.status.inProgress", language)
        case "closed", "resolved": return L10n.t("coach.esc.status.closed", language)
        default: return status
        }
    }
}

@MainActor
final class CoachEscalationsManageModel: ObservableObject {
    @Published var items: [CoachEscalationRow] = []
    @Published var loading = false
    @Published var errorText: String?
    @Published var notice: String?
    @Published var showNoteDialog = false
    @Published var noteDraft = ""

    private var closingId = ""

    func load(session: SessionStore) async {
        guard let token = session.token, !token.isEmpty else { return }
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/clinical/escalations?scope=all&limit=50",
                token: token, language: session.language)
            let data = APIClient.dict(payload)
            var list = data.listOfDicts("items")
            if list.isEmpty { list = data.listOfDicts("escalations") }
            items = list.compactMap { item in
                guard let id = item.str("id"), !id.isEmpty else { return nil }
                var createdAt = item.str("created_at") ?? ""
                createdAt = createdAt.replacingOccurrences(of: "T", with: " ")
                if createdAt.count > 16 { createdAt = String(createdAt.prefix(16)) }
                return CoachEscalationRow(
                    id: id,
                    reason: item.str("reason") ?? L10n.t("escalate.mine.reasonFallback", session.language),
                    level: item.str("level") ?? "",
                    status: item.str("status") ?? "",
                    contact: item.str("contact") ?? "",
                    note: item.str("note") ?? item.str("resolution") ?? "",
                    createdAt: createdAt)
            }
        } catch {
            errorText = APIClient.clean(error.localizedDescription)
            items = []
        }
    }

    /// 认领工单（对齐 Android「开始处理」）。
    ///
    /// 后端真实路由：`POST /api/v1/clinical/escalations/{id}/assign`
    /// （**不是** `/claim` —— 曾按 REST 惯例推定为 claim，实测后端无此路由）。
    func claim(_ item: CoachEscalationRow, session: SessionStore) async {
        guard let token = session.token else { return }
        do {
            _ = try await APIClient.payload(
                "/api/v1/clinical/escalations/\(item.id)/assign",
                method: "POST", body: [:],
                token: token, language: session.language)
            notice = L10n.t("coach.esc.claimed", session.language)
            await load(session: session)
        } catch {
            errorText = APIClient.clean(error.localizedDescription)
        }
    }

    func beginClose(_ item: CoachEscalationRow) {
        closingId = item.id
        noteDraft = ""
        showNoteDialog = true
    }

    /// 带备注关闭（对齐 Android「保存备注 + 关闭工单」）。
    ///
    /// 后端真实契约是**两步**：
    /// ① `POST /escalations/{id}/notes` 追加处理备注（时间线）；
    /// ② `PATCH /escalations/{id}`，body `{"status": "closed", "note": ...}` 流转状态。
    /// 不做这两步只发一个 `/close` 是不存在的路由。
    func closeWithNote(session: SessionStore) async {
        guard let token = session.token, !closingId.isEmpty else { return }
        let note = noteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let id = closingId
        do {
            if !note.isEmpty {
                _ = try await APIClient.payload(
                    "/api/v1/clinical/escalations/\(id)/notes",
                    method: "POST",
                    body: ["text": note],
                    token: token, language: session.language)
            }
            _ = try await APIClient.payload(
                "/api/v1/clinical/escalations/\(id)",
                method: "PATCH",
                body: ["status": "closed", "note": note],
                token: token, language: session.language)
            notice = L10n.t("coach.esc.closed", session.language)
            showNoteDialog = false
            closingId = ""
            noteDraft = ""
            await load(session: session)
        } catch {
            errorText = APIClient.clean(error.localizedDescription)
        }
    }
}
