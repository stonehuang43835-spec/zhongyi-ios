import SwiftUI

struct PrivacyView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var loading = false
    @State private var errorText: String?
    @State private var message: String?
    @State private var exportSummary = ""
    @State private var showDeleteConfirm = false
    @State private var showDeleteAccount = false
    @State private var accountDeleting = false
    @State private var supportsAccountDeletion = false

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    PageHeader(eyebrow: "PRIVACY", title: "隐私与数据",
                               subtitle: "你可以导出或删除自己的健康数据；删除不可恢复，操作前请确认。")

                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(title: "导出数据")
                            GhostButton(title: loading ? "处理中…" : L10n.t("privacy.export", session.language), icon: "square.and.arrow.down") {
                                Task { await exportData() }
                            }
                            if !exportSummary.isEmpty {
                                Text(exportSummary)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(title: L10n.t("privacy.delete", session.language))
                            Text("删除后与安卓、鸿蒙端的数据一并清除，不可恢复。")
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                            Button(role: .destructive) {
                                showDeleteConfirm = true
                            } label: {
                                Text("申请删除我的健康数据")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 46)
                                    .background(Tokens.hermes)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                    }

                    if supportsAccountDeletion {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 10) {
                                SectionTitle(title: "注销账号")
                                Text("注销后账号将停用，账号与关联数据会在 15 个工作日内删除；此操作不可恢复。")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                                Button(role: .destructive) {
                                    showDeleteAccount = true
                                } label: {
                                    Text(accountDeleting ? "提交中…" : "申请注销账号")
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(Tokens.hermes)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 44)
                                        .background(Tokens.hermes.opacity(0.10))
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Tokens.hermes.opacity(0.4), lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                                .disabled(accountDeleting)
                            }
                        }
                    }

                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                }
                .padding(16)
            }
        }
        .navigationTitle("隐私与数据")
        .navigationBarTitleDisplayMode(.inline)
        .task { await probePrivacySupport() }
        .alert("确认注销账号？", isPresented: $showDeleteAccount) {
            Button("取消", role: .cancel) {}
            Button("提交注销申请", role: .destructive) { Task { await requestAccountDeletion() } }
        } message: {
            Text("提交后我们会在 15 个工作日内删除账号及关联数据，不可恢复；建议先用「导出数据」备份。")
        }
        .alert("确认删除？", isPresented: $showDeleteConfirm) {
            Button("取消", role: .cancel) {}
            Button("确认删除", role: .destructive) { Task { await deleteData() } }
        } message: {
            Text("删除后不可恢复，且会影响其他端的健康档案。")
        }
    }

    @MainActor
    private func exportData() async {
        loading = true
        defer { loading = false }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/clinical/privacy/export",
                token: session.token,
                language: session.language
            )
            if let text = payload as? String {
                exportSummary = "已生成导出数据（\(text.count) 字符），请通过客服渠道获取文件。"
            } else {
                let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted])
                exportSummary = "已生成导出数据（\(data.count) 字节），请通过客服渠道获取文件。"
            }
            message = "导出请求已提交"
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func probePrivacySupport() async {
        do {
            _ = try await APIClient.payload(
                "/api/v1/clinical/privacy/retention/policy",
                token: session.token,
                language: session.language
            )
            supportsAccountDeletion = true
        } catch {
            supportsAccountDeletion = false
        }
    }

    @MainActor
    private func requestAccountDeletion() async {
        accountDeleting = true
        defer { accountDeleting = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/clinical/privacy/account-delete-request",
                method: "POST",
                body: ["reason": "用户在 iOS 端申请注销账号"],
                token: session.token,
                language: session.language
            ))
            let requestId = data.str("request_id") ?? ""
            message = requestId.isEmpty
                ? "注销申请已提交，我们将在 15 个工作日内处理"
                : "注销申请已提交（编号 \(requestId)），我们将在 15 个工作日内处理"
            errorText = nil
        } catch {
            errorText = "提交注销申请失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func deleteData() async {
        loading = true
        defer { loading = false }
        do {
            _ = try await APIClient.payload(
                "/api/v1/clinical/privacy/delete",
                method: "POST",
                body: ["confirm_text": "确认删除", "reason": "用户在 iOS 端主动申请删除"],
                token: session.token,
                language: session.language
            )
            message = "健康数据已删除（临床业务数据），账号可继续使用或按需注销"
        } catch {
            errorText = error.localizedDescription
        }
    }
}
