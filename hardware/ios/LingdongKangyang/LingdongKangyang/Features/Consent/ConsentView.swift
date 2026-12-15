import SwiftUI

struct ConsentView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var status: [String: Any] = [:]
    @State private var loading = false
    @State private var working = false
    @State private var errorText: String?
    @State private var message: String?
    @State private var showRevoke = false
    @State private var showDelete = false
    @State private var privacyMessage: String = ""

    private let consentVersion = "2026-11-v1"

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    PageHeader(eyebrow: "CONSENT", title: ConsentCopy.pageTitle,
                               subtitle: "同意后，AI 康养师可以基于你的健康档案提供咨询参考；可随时撤回，撤回后不影响已产生的记录。")
                    statusCard
                    actionCard
                    privacyCard
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                    Text("本功能定位为康养陪伴与健康咨询辅助，不做诊断、不开处方。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle(ConsentCopy.pageTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .alert("撤回同意", isPresented: $showRevoke) {
            Button("取消", role: .cancel) {}
            Button("撤回同意", role: .destructive) { Task { await revoke() } }
        } message: {
            Text("撤回后，AI 康养咨询将停止使用你的健康数据；此前已完成的咨询记录不受影响。")
        }
        .alert("删除我的数据", isPresented: $showDelete) {
            Button("取消", role: .cancel) {}
            Button("确认删除", role: .destructive) { Task { await deleteData() } }
        } message: {
            Text(ConsentCopy.deleteWarn)
        }
    }

    private var privacyCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: ConsentCopy.dataSection)
                Text("可以导出已脱敏的个人健康数据，或申请删除健康档案、自评记录与同意记录。")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button { Task { await exportData() } } label: {
                        Text("导出已脱敏数据")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(Tokens.purple)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(working)
                    Button { showDelete = true } label: {
                        Text("删除我的数据")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Tokens.hermes)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(Tokens.hermes.opacity(0.12))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(working)
                }
                if !privacyMessage.isEmpty {
                    Text(privacyMessage)
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// 当前同意状态（三态 + 详情，对齐 Android `stateCard`）。
    private var statusCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("健康咨询知情同意")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    Chip(text: stateLabel, tint: stateTint)
                }

                if loading && status.isEmpty {
                    Text(ConsentCopy.loadingStatus)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                    LoadingBar()
                } else if errorText != nil {
                    Text(ConsentCopy.statusUnavailable)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                    GhostButton(title: ConsentCopy.refresh, icon: "arrow.clockwise") {
                        Task { await load() }
                    }
                } else {
                    infoRow("当前版本", currentVersionText)
                    if let v = status.str("version"), !v.isEmpty {
                        infoRow("已同意版本", v)
                    }
                    if let at = status.str("accepted_at"), !at.isEmpty {
                        infoRow("同意时间", String(at.prefix(16)))
                    }
                    if let rt = status.str("revoked_at"), !rt.isEmpty {
                        infoRow("撤回时间", String(rt.prefix(16)))
                    }
                    if let ct = status.str("consent_type"), !ct.isEmpty {
                        infoRow("同意类型", consentTypeLabel(ct))
                    }
                }
            }
        }
    }

    /// 三态标签（对齐 Android：已同意 / 需重新同意 / 未同意）。
    private var isAccepted: Bool { status.flag("accepted") }
    private var isUpToDate: Bool {
        status["up_to_date"] == nil ? true : status.flag("up_to_date")
    }
    private var isEffective: Bool { isAccepted && isUpToDate }

    private var stateLabel: String {
        if isEffective { return ConsentCopy.agreed }
        if isAccepted { return ConsentCopy.needReconsent }
        return ConsentCopy.notAgreed
    }

    private var stateTint: Color {
        if isEffective { return Tokens.green }
        if isAccepted { return Tokens.hermes }
        return Tokens.sub
    }

    private var currentVersionText: String {
        if let v = status.str("current_version"), !v.isEmpty { return v }
        if let t = status.obj("terms").str("version"), !t.isEmpty { return t }
        return "—"
    }

    /// 同意类型中文名（对齐 Android `consentTypeLabel`）。
    private func consentTypeLabel(_ raw: String) -> String {
        switch raw {
        case "health_consultation": return "健康咨询"
        case "privacy": return "隐私授权"
        case "marketing": return "营销通知"
        default: return raw
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(Tokens.sub)
            Spacer()
            Text(value)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Tokens.ink)
        }
    }


    private var actionCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                if granted {
                    GhostButton(title: working ? "处理中…" : "撤回同意", icon: "xmark.circle") {
                        showRevoke = true
                    }
                } else {
                    GhostButton(title: working ? ConsentCopy.processing : ConsentCopy.readingAgree, icon: "checkmark.circle") {
                        Task { await accept() }
                    }
                }
                Text("同意/撤回与安卓、鸿蒙共用同一份服务端状态。")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
            }
        }
    }

    private var granted: Bool {
        if let value = status["granted"] as? Bool { return value }
        if let value = status.str("status") { return value.lowercased() == "accepted" || value.lowercased() == "granted" }
        return false
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            status = APIClient.dict(try await APIClient.payload(
                "/api/v1/clinical/consent/status", token: session.token, language: session.language))
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func accept() async {
        working = true
        defer { working = false }
        do {
            _ = try await APIClient.payload(
                "/api/v1/clinical/consent",
                method: "POST",
                body: [
                    "consent_type": "health_consultation",
                    "version": consentVersion,
                    "detail": ["source": "ios_app", "client_version": "1.0.0"]
                ],
                token: session.token,
                language: session.language
            )
            message = "已同意"
            await load()
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func revoke() async {
        working = true
        defer { working = false }
        do {
            _ = try await APIClient.payload(
                "/api/v1/clinical/consent/revoke",
                method: "POST",
                body: ["consent_type": "health_consultation", "reason": "用户在 iOS 端主动撤回"],
                token: session.token,
                language: session.language
            )
            message = "已撤回"
            await load()
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func exportData() async {
        guard !working else { return }
        working = true
        privacyMessage = ConsentCopy.processing
        defer { working = false }
        do {
            let payload = APIClient.dict(try await APIClient.payload(
                "/api/v1/clinical/privacy/export",
                token: session.token,
                language: session.language
            ))
            privacyMessage = summary(payload: payload, prefix: "导出完成")
        } catch {
            privacyMessage = "导出失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func deleteData() async {
        guard !working else { return }
        working = true
        privacyMessage = "正在删除…"
        defer { working = false }
        do {
            let payload = APIClient.dict(try await APIClient.payload(
                "/api/v1/clinical/privacy/delete",
                method: "POST",
                body: ["confirm_text": "确认删除"],
                token: session.token,
                language: session.language
            ))
            privacyMessage = summary(payload: payload, prefix: "删除完成")
        } catch {
            privacyMessage = "删除失败：\(error.localizedDescription)"
        }
    }

    private func summary(payload: [String: Any], prefix: String) -> String {
        let inner = payload.obj("Data").isEmpty ? payload.obj("data") : payload.obj("Data")
        let root = inner.isEmpty ? payload : inner
        let counts = root.obj("deleted").isEmpty ? root.obj("counts") : root.obj("deleted")
        let total = counts.values.reduce(0) { partial, value in
            partial + (APIClient.double(value).map { Int($0) } ?? 0)
        }
        let audit = root.integer("audit_retained")
        let auditText = audit.map { "；保留合规审计记录 \($0) 条" } ?? ""
        return total > 0 ? "\(prefix)：共处理 \(counts.count) 类、\(total) 项记录\(auditText)" : "\(prefix)\(auditText)"
    }
}

// MARK: - 知情同意文案（逐字对齐 Android `ConsentPrivacyActivity`）

enum ConsentCopy {
    static let pageTitle = "同意与隐私"
    static let loadingStatus = "正在读取同意状态…"
    static let statusUnavailable = "暂时无法读取同意状态"
    static let reload = "重新加载"
    static let refresh = "刷新"
    static let needReconsent = "需重新同意"
    static let agreed = "已同意"
    static let notAgreed = "未同意"
    static let readingAgree = "阅读并同意"
    static let acceptedOk = "已记录知情同意"
    static let revokedOk = "同意已撤回"
    static let revokeResult = "撤回结果"
    static let revokeConfirmTitle = "确认撤回"
    static let revokeConfirmBody = "撤回后，系统将停止基于该同意的个性化数据处理。确认撤回？"
    static let submitting = "正在提交…"
    static let processing = "正在处理，请稍候…"
    static let badParams = "请求参数有误，请重试"

    static let dataSection = "数据导出与删除"
    static let dataShare = "数据共享"
    static let exportMine = "导出我的数据"
    static let exportResult = "导出结果"
    static let exportDone = "导出已完成"
    static let exportNoBody = "已提交导出，暂无返回内容。"
    static let deleteWarn = "将删除健康档案、自评记录、同意记录与紧急工单，且不可恢复。"
    static let invoices = "档案文件"
    static let familyMembers = "家庭成员"
    static let urgentTickets = "紧急工单"
}
