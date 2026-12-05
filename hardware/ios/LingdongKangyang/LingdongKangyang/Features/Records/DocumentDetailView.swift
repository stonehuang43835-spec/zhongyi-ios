import SwiftUI

/// iOS 健康文档详情：标题、类型、状态、解析摘要/原文、重新解析。
/// Windows 无 Xcode，未编译验证。
struct DocumentDetailView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var document: [String: Any]
    @State private var reparsing = false
    @State private var message: String?
    @State private var errorText: String?

    init(document: [String: Any]) {
        _document = State(initialValue: document)
    }

    private var docId: String { document.str("id") ?? "" }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "HEALTH DOCUMENT",
                               title: document.str("title") ?? document.str("file_name") ?? "健康文档",
                               subtitle: docTypeLabel)
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("状态").font(.system(size: 12)).foregroundStyle(Tokens.sub)
                                Spacer()
                                Chip(text: document.str("status") ?? "未知", tint: Tokens.purple)
                            }
                            if let createdAt = document.str("created_at"), !createdAt.isEmpty {
                                Text("上传时间 \(createdAt)").font(.system(size: 11)).foregroundStyle(Tokens.sub)
                            }
                            if let error = document.str("error"), !error.isEmpty {
                                Text("解析失败：\(error)")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.hermes)
                            }
                        }
                    }
                    if let summary = document.str("summary") ?? document.str("analysis_summary"), !summary.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                SectionTitle(title: "解析摘要")
                                Text(summary)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    if let text = document.str("extracted_text") ?? document.str("text") ?? document.str("report_text"), !text.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                SectionTitle(title: "报告原文")
                                Text(text)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    if docId.isEmpty == false {
                        Button {
                            Task { await reparse() }
                        } label: {
                            Text(reparsing ? "解析中…" : "重新解析这份文档")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(Tokens.purple)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(reparsing)
                    }
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                    Text("文档仅用于康养记录与解析，不构成诊断；具体诊疗以医生意见为准。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("健康文档")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var docTypeLabel: String {
        switch (document.str("doc_type") ?? "").lowercased() {
        case "exam": return "体检报告"
        case "report": return "检查报告"
        case "record", "prescription", "medication", "discharge", "vaccine": return "健康文档"
        default: return "文档"
        }
    }

    @MainActor
    private func reparse() async {
        guard !docId.isEmpty else { return }
        reparsing = true
        message = nil
        errorText = nil
        defer { reparsing = false }
        do {
            let updated = try await session.api.reparseDocument(id: docId)
            if !updated.isEmpty {
                document.merge(updated) { _, new in new }
            }
            message = "已提交重新解析"
        } catch {
            errorText = error.localizedDescription
        }
    }
}
