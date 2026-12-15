import SwiftUI

/// 康养师工单页的数据模型（对齐 Android `CoachEscalationsActivity` 的状态机）。
///
/// <p>2026-12-14 重写：原实现只有「认领 / 关闭」两个动作，
/// 缺统计、筛选、详情、处理记录、处理结论、SLA、逾期标记。</p>
@MainActor
final class CoachEscalationsManageModel: ObservableObject {
    // 列表
    @Published var items: [CoachEscalationRow] = []
    @Published var loading = false
    @Published var errorText: String?
    @Published var notice: String?
    @Published var noticeIsError = false

    // 统计
    @Published var statsTotal = 0
    @Published var statsOpen = 0
    @Published var statsInProgress = 0
    @Published var statsClosed = 0

    // 筛选（对齐 Android FILTER_VALUES：""/open/in_progress/closed）
    @Published var filter = ""

    // 详情
    @Published var detailItem: CoachEscalationRow?

    // 关闭流程
    @Published var showCloseSheet = false
    @Published var closingId = ""
    @Published var noteDraft = ""
    @Published var conclusionDraft = ""
    @Published var closing = false
    @Published var closeError = ""

    struct FilterOption {
        let value: String
        let key: String
        func label(language: String) -> String { L10n.t(key, language) }
    }

    /// 与 Android `FILTER_VALUES` / `FILTER_LABELS` 一一对应。
    static let filters: [FilterOption] = [
        FilterOption(value: "", key: "coach.esc.filter.all"),
        FilterOption(value: "open", key: "coach.esc.filter.open"),
        FilterOption(value: "in_progress", key: "coach.esc.filter.inProgress"),
        FilterOption(value: "closed", key: "coach.esc.filter.closed"),
    ]

    // MARK: 加载

    func reload(session: SessionStore) async {
        guard let token = session.token, !token.isEmpty else { return }
        loading = true
        errorText = nil
        defer { loading = false }

        let language = session.language
        // 三个请求并发：统计 + 列表 + （列表已含详情所需字段）
        async let statsTask = try? APIClient.payload(
            "/api/v1/clinical/escalations/stats?scope=all", token: token, language: language)
        async let listTask = try? APIClient.payload(
            listPath(), token: token, language: language)

        let (statsRaw, listRaw) = await (statsTask, listTask)

        if let statsRaw {
            let d = APIClient.dict(statsRaw)
            statsTotal = d.integer("total") ?? 0
            // 后端 stats 可能给 by_status 字典
            let byStatus = d.obj("by_status")
            statsOpen = byStatus.integer("open") ?? (d.integer("open") ?? 0)
            statsInProgress = byStatus.integer("in_progress") ?? (d.integer("in_progress") ?? 0)
            statsClosed = byStatus.integer("closed") ?? (d.integer("closed") ?? 0)
        }

        if let listRaw {
            items = APIClient.dict(listRaw).listOfDicts("items").map(CoachEscalationRow.init)
        } else {
            errorText = L10n.t("coach.esc.loadFailed", language)
            items = []
        }
    }

    private func listPath() -> String {
        var path = "/api/v1/clinical/escalations?page=1&page_size=50"
        if !filter.isEmpty {
            path += "&status=" + filter
        }
        return path
    }

    func applyFilter(_ value: String, session: SessionStore) async {
        filter = value
        await reload(session: session)
    }

    // MARK: 认领（对齐 Android `assignTicket` → POST /assign）

    func assign(_ item: CoachEscalationRow, session: SessionStore) async {
        guard let token = session.token else { return }
        notice = nil
        do {
            _ = try await APIClient.payload(
                "/api/v1/clinical/escalations/\(item.id)/assign",
                method: "POST", body: [:], token: token, language: session.language)
            notice = L10n.t("coach.esc.claimed", session.language)
            noticeIsError = false
            await reload(session: session)
        } catch {
            notice = APIClient.clean(error.localizedDescription)
            noticeIsError = true
        }
    }

    // MARK: 详情（对齐 Android `openDetail` → GET /{id}）

    func openDetail(_ item: CoachEscalationRow, session: SessionStore) async {
        guard let token = session.token else { return }
        if let raw = try? await APIClient.payload(
            "/api/v1/clinical/escalations/\(item.id)",
            token: token, language: session.language) {
            let d = APIClient.dict(raw)
            // 详情可能包一层 ticket / data
            let body = d.obj("ticket").isEmpty ? d : d.obj("ticket")
            detailItem = CoachEscalationRow(body)
        } else {
            detailItem = item
        }
    }

    // MARK: 关闭流程

    func beginClose(_ item: CoachEscalationRow) {
        closingId = item.id
        noteDraft = ""
        conclusionDraft = ""
        closeError = ""
        showCloseSheet = true
    }

    /// 提交关闭：先 `POST /notes`（处理备注），再 `PATCH {status: closed}`（可带结论）。
    ///
    /// <p>校验与 Android 一致：备注必填、≤2000 字；结论可选、≤500 字。</p>
    func confirmClose(session: SessionStore, language: String) async {
        let note = noteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let conclusion = conclusionDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !note.isEmpty else {
            closeError = L10n.t("coach.esc.noteRequired", language)
            return
        }
        guard note.count <= 2000 else {
            closeError = L10n.t("coach.esc.noteTooLong", language)
            return
        }
        guard conclusion.count <= 500 else {
            closeError = L10n.t("coach.esc.conclusionTooLong", language)
            return
        }
        guard let token = session.token, !token.isEmpty else {
            closeError = L10n.t("coach.esc.loginRequired", language)
            return
        }
        closing = true
        closeError = ""
        defer { closing = false }

        do {
            _ = try await APIClient.payload(
                "/api/v1/clinical/escalations/\(closingId)/notes",
                method: "POST", body: ["text": note],
                token: token, language: language)
            var body: [String: Any] = ["status": "closed", "note": note]
            if !conclusion.isEmpty { body["conclusion"] = conclusion }
            _ = try await APIClient.payload(
                "/api/v1/clinical/escalations/\(closingId)",
                method: "PATCH", body: body,
                token: token, language: language)
            notice = L10n.t("coach.esc.closed", language)
            noticeIsError = false
            showCloseSheet = false
            closingId = ""
            noteDraft = ""
            conclusionDraft = ""
            await reload(session: session)
        } catch {
            closeError = APIClient.clean(error.localizedDescription)
        }
    }
}

/// 一行工单（对齐 Android `buildTicketCard` 读取的字段）。
struct CoachEscalationRow: Identifiable, Hashable {
    let id: String
    let status: String
    let level: String
    let reason: String
    let contact: String
    let assignee: String
    let createdText: String
    let slaDeadline: String
    let overdue: Bool
    /// 处理记录时间线（详情接口返回）
    let notes: [(text: String, at: String, author: String)]

    init(_ d: [String: Any]) {
        id = d.str("id") ?? ""
        status = d.str("status") ?? "open"
        level = d.str("level") ?? ""
        reason = (d.str("reason") ?? "").trimmingCharacters(in: .whitespaces)
        contact = d.str("contact") ?? ""
        assignee = (d.str("assignee") ?? d.str("operator") ?? "")
            .trimmingCharacters(in: .whitespaces)
        let created = d.str("created_at") ?? ""
        createdText = Self.format(created)
        // 2026-12-15（第 115 轮）：后端字段是 sla_due_at；缺失时按
        // created_at + sla_minutes 兜底（与 Android `slaText` 一致）。
        let rawDue = d.str("sla_due_at") ?? d.str("sla_deadline") ?? d.str("due_at") ?? ""
        if !rawDue.isEmpty {
            slaDeadline = rawDue
        } else {
            let slaMinutes = d.integer("sla_minutes") ?? 0
            let minutes = slaMinutes > 0 ? slaMinutes : Self.defaultSlaMinutes(level)
            let createdRaw = d.str("created_at") ?? ""
            slaDeadline = Self.addMinutes(createdRaw, minutes)
        }
        overdue = d.flag("overdue")
        let rawNotes = d.listOfDicts("notes")
        notes = rawNotes.map {
            (text: $0.str("text") ?? $0.str("note") ?? "",
             at: Self.format($0.str("created_at") ?? ""),
             author: ($0.str("author") ?? "").trimmingCharacters(in: .whitespaces))
        }
    }

    /// `2026-12-14T01:20:00Z` → `12-14 01:20`（对齐 Android `MM-dd HH:mm`）。
    /// 按等级给默认 SLA 分钟（对齐 Android `slaText` 的兜底口径）。
    static func defaultSlaMinutes(_ level: String) -> Int {
        let l = level.lowercased()
        if l.contains("high") || l.contains("urgent") || level.contains("紧急")
            || level.contains("高") {
            return 15
        }
        if l.contains("medium") || level.contains("中") {
            return 120
        }
        return 1440
    }

    /// 把 ISO 时间加上 N 分钟，返回同格式字符串；解析失败原样返回。
    static func addMinutes(_ iso: String, _ minutes: Int) -> String {
        guard !iso.isEmpty, minutes != 0 else { return iso }
        let fmts = ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm",
                    "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm"]
        let outFmt = DateFormatter()
        outFmt.locale = Locale(identifier: "en_US_POSIX")
        outFmt.timeZone = TimeZone(identifier: "UTC")
        outFmt.dateFormat = "yyyy-MM-dd'T'HH:mm"
        for f in fmts {
            let df = DateFormatter()
            df.locale = Locale(identifier: "en_US_POSIX")
            df.timeZone = TimeZone(identifier: "UTC")
            df.dateFormat = f
            if let d = df.date(from: iso) {
                return outFmt.string(from: d.addingTimeInterval(Double(minutes) * 60))
            }
        }
        return iso
    }

    static func format(_ iso: String) -> String {
        guard iso.count >= 16 else { return iso }
        let s = iso.prefix(16)  // yyyy-MM-ddTHH:mm
        let parts = s.split(separator: "T")
        guard parts.count == 2 else { return iso }
        let date = parts[0].split(separator: "-")
        guard date.count == 3 else { return iso }
        return "\(date[1])-\(date[2]) \(parts[1])"
    }

    var statusTint: Color {
        switch status {
        case "open", "pending": return Tokens.hermes
        case "in_progress": return Tokens.purple
        case "closed", "resolved": return Tokens.green
        default: return Tokens.sub
        }
    }

    func statusLabel(language: String) -> String {
        switch status {
        case "open", "pending": return L10n.t("coach.esc.status.pending", language)
        case "in_progress": return L10n.t("coach.esc.status.inProgress", language)
        case "closed", "resolved": return L10n.t("coach.esc.status.closed", language)
        default: return status
        }
    }

    var levelTint: Color {
        switch level {
        case "crisis": return Tokens.hermes
        case "urgent": return Tokens.hermes
        default: return Tokens.sub
        }
    }

    func levelLabel(language: String) -> String {
        switch level {
        case "crisis": return L10n.t("coach.esc.level.crisis", language)
        case "urgent": return L10n.t("coach.esc.level.urgent", language)
        case "": return ""
        default: return level
        }
    }

    var isOverdue: Bool { overdue }

    /// SLA 剩余时间文案（对齐 Android「SLA 剩余 / SLA 截止 / SLA 未设置」）。
    func slaText(language: String) -> String {
        guard !slaDeadline.isEmpty else { return "" }
        let formatted = Self.format(slaDeadline)
        return L10n.t("coach.esc.sla.deadline", language) + " " + formatted
    }

    static func == (lhs: CoachEscalationRow, rhs: CoachEscalationRow) -> Bool {
        lhs.id == rhs.id && lhs.status == rhs.status && lhs.notes.count == rhs.notes.count
    }

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
