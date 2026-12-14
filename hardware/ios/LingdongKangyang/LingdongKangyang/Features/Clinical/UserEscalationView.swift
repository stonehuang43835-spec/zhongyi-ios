import SwiftUI

/// 需要支持与转接（iOS）——逐字对齐 Android `UserEscalationActivity`（159 行）。
///
/// 功能：安全提示卡 → 选择求助级别（尽快 / 心理危机）→ 填写原因与联系电话 →
/// 提交求助（`POST /api/v1/clinical/escalations`）→ 查看我的求助记录。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct UserEscalationView: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var model = UserEscalationModel()

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    PageHeader(
                        eyebrow: L10n.t("escalate.eyebrow", session.language),
                        title: L10n.t("escalate.title", session.language),
                        subtitle: L10n.t("escalate.subtitle", session.language))

                    // 安全提示（对齐 Android 红色 SOS 提示卡，必须最先出现）
                    HeroCard {
                        Text(L10n.t("escalate.safety", session.language))
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.hermes)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    // 申请级别
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionTitle(title: L10n.t("escalate.level.title", session.language))
                            HStack(spacing: 8) {
                                levelButton("urgent",
                                            L10n.t("escalate.level.urgent", session.language))
                                levelButton("crisis",
                                            L10n.t("escalate.level.crisis", session.language))
                            }
                        }
                    }

                    // 表单
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            InputField(placeholder: L10n.t("escalate.reason.hint", session.language),
                                       text: $model.reason)
                            InputField(placeholder: L10n.t("escalate.contact.hint", session.language),
                                       text: $model.contact)
                            PrimaryButton(title: model.submitting
                                          ? L10n.t("escalate.submitting", session.language)
                                          : L10n.t("escalate.submit", session.language),
                                          enabled: !model.submitting) {
                                Task { await model.submit(session: session) }
                            }
                            if !model.status.isEmpty {
                                Text(model.status)
                                    .font(.system(size: 12))
                                    .foregroundStyle(model.statusIsError ? Tokens.hermes : Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    // 记录
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionTitle(title: L10n.t("escalate.mine.title", session.language))
                            if model.tickets.isEmpty {
                                Text(L10n.t("escalate.mine.empty", session.language))
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            } else {
                                ForEach(Array(model.tickets.enumerated()), id: \.offset) { _, item in
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.reason)
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(Tokens.ink)
                                        Text(L10n.t("escalate.status", session.language)
                                             + "：" + item.statusLabel(language: session.language)
                                             + " · " + item.levelLabel(language: session.language))
                                            .font(.system(size: 10))
                                            .foregroundStyle(Tokens.sub)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 4)
                                    Divider().overlay(Tokens.border)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 60)
            }
            .refreshable { await model.loadTickets(session: session) }
        }
        .navigationTitle(L10n.t("escalate.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.loadTickets(session: session) }
    }

    private func levelButton(_ value: String, _ title: String) -> some View {
        let selected = model.level == value
        return Button {
            model.level = value
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(selected ? .white : Tokens.purpleDeep)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 42)
                .background(selected ? Tokens.purple : Tokens.lavender)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 模型

struct EscalationTicket {
    let reason: String
    let status: String
    let level: String

    func statusLabel(language: String) -> String {
        switch status {
        // 后端真实状态值是 `open`（见 `clinical_governance_controller.py`
        // 的 `open → in_progress → closed` 流转），此前漏了这一支，
        // 界面直接把英文 `open` 显示出来（2026-12-14 截图实测）。
        case "open", "pending": return L10n.t("escalate.status.pending", language)
        case "in_progress": return L10n.t("escalate.status.inProgress", language)
        case "resolved", "closed": return L10n.t("escalate.status.done", language)
        default: return status.isEmpty ? L10n.t("escalate.status.processing", language) : status
        }
    }

    func levelLabel(language: String) -> String {
        switch level {
        case "urgent": return L10n.t("escalate.level.urgent", language)
        case "crisis": return L10n.t("escalate.level.crisis", language)
        default: return level
        }
    }
}

@MainActor
final class UserEscalationModel: ObservableObject {
    @Published var level = "urgent"
    @Published var reason = ""
    @Published var contact = ""
    @Published var status = ""
    @Published var statusIsError = false
    @Published var submitting = false
    @Published var tickets: [EscalationTicket] = []

    func loadTickets(session: SessionStore) async {
        do {
            let payload = try await APIClient.payload(
                "/api/v1/clinical/escalations",
                token: session.token, language: session.language)
            let data = APIClient.dict(payload)
            var items = data.listOfDicts("items")
            if items.isEmpty { items = data.listOfDicts("escalations") }
            tickets = items.map { item in
                EscalationTicket(
                    reason: item.str("reason") ?? L10n.t("escalate.mine.reasonFallback", session.language),
                    status: item.str("status") ?? "",
                    level: item.str("level") ?? "")
            }
        } catch {
            tickets = []
        }
    }

    func submit(session: SessionStore) async {
        let text = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            status = L10n.t("escalate.needReason", session.language)
            statusIsError = true
            return
        }
        submitting = true
        status = L10n.t("escalate.creating", session.language)
        statusIsError = false
        defer { submitting = false }

        var body: [String: Any] = [
            "level": level,
            "source": "chat",
            "reason": text,
        ]
        let phone = contact.trimmingCharacters(in: .whitespacesAndNewlines)
        if !phone.isEmpty { body["contact"] = phone }

        do {
            let payload = try await APIClient.payload(
                "/api/v1/clinical/escalations",
                method: "POST", body: body,
                token: session.token, language: session.language)
            let data = APIClient.dict(payload)
            let ticketId = data.str("id") ?? L10n.t("escalate.createdFallback", session.language)
            status = L10n.t("escalate.created", session.language) + "：" + ticketId
            reason = ""
            contact = ""
            statusIsError = false
            await loadTickets(session: session)
        } catch {
            status = APIClient.clean(error.localizedDescription)
            statusIsError = true
        }
    }
}
