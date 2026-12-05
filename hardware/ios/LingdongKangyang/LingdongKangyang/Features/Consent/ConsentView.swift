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
                    PageHeader(eyebrow: "CONSENT", title: "健康咨询知情同意",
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
        .navigationTitle("知情同意")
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
            Text("将删除健康档案、自评记录与同意记录；合规审计记录会保留。确认继续？")
        }
    }

    private var privacyCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "隐私与数据")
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

    private var statusCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "当前状态")
                if loading && status.isEmpty {
                    LoadingBar()
                } else {
                    HStack {
                        Chip(text: granted ? "已同意" : "未同意", tint: granted ? Tokens.green : Tokens.sub)
                        Spacer()
                        if let at = status.str("accepted_at") ?? status.str("granted_at") {
                            Text(String(at.prefix(10))).font(.system(size: 12)).foregroundStyle(Tokens.sub)
                        }
                    }
                    if let version = status.str("version"), !version.isEmpty {
                        Text("同意版本：\(version)")
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                    }
                }
            }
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
                    GhostButton(title: working ? "处理中…" : "同意并继续", icon: "checkmark.circle") {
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
        privacyMessage = "正在导出…"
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
