import SwiftUI

struct ConsentView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var status: [String: Any] = [:]
    @State private var loading = false
    @State private var working = false
    @State private var errorText: String?
    @State private var message: String?

    private let consentVersion = "2026-11-v1"

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("健康咨询知情同意")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(Tokens.ink)
                            Text("同意后，AI 康养师可以基于你的健康档案提供咨询参考；可随时撤回，撤回后不影响已产生的记录。")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    statusCard
                    actionCard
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
                        Task { await revoke() }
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
}
