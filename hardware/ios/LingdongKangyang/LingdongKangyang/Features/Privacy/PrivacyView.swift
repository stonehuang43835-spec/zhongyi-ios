import SwiftUI

struct PrivacyView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var loading = false
    @State private var errorText: String?
    @State private var message: String?
    @State private var exportSummary = ""
    @State private var showDeleteConfirm = false

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("隐私与数据")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(Tokens.ink)
                            Text("你可以导出或删除自己的健康数据；删除不可恢复，操作前请确认。")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(title: "导出数据")
                            GhostButton(title: loading ? "处理中…" : "导出我的数据", icon: "square.and.arrow.down") {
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
                            SectionTitle(title: "删除数据")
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

                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                }
                .padding(16)
            }
        }
        .navigationTitle("隐私与数据")
        .navigationBarTitleDisplayMode(.inline)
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
    private func deleteData() async {
        loading = true
        defer { loading = false }
        do {
            _ = try await APIClient.payload(
                "/api/v1/clinical/privacy/delete",
                method: "POST",
                body: ["reason": "用户在 iOS 端主动申请删除", "confirm": true],
                token: session.token,
                language: session.language
            )
            message = "删除请求已提交，处理完成后会通知你"
        } catch {
            errorText = error.localizedDescription
        }
    }
}
