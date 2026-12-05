import SwiftUI

/// 我的知识库：对照 Android `PrivateKbActivity`（/api/v1/private-kb/docs、/wiki、/ask）。
struct PrivateKbView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var docs: [[String: Any]] = []
    @State private var wiki: [String: Any] = [:]
    @State private var query = ""
    @State private var answer = ""
    @State private var loading = false
    @State private var asking = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "PRIVATE KB", title: "我的知识库",
                               subtitle: "你自己的资料与笔记；只用这些内容回答问题，不联网检索。")
                    askCard
                    if let errorText { Banner(text: errorText) }
                    if loading && docs.isEmpty { HeroCard { LoadingBar() } }
                    wikiCard
                    docsCard
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle("我的知识库")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var askCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "问我的私库")
                InputField(placeholder: "例如：我的检查报告里哪项偏高？", text: $query)
                Button {
                    Task { await ask() }
                } label: {
                    Text(asking ? "检索中…" : "提问")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 46)
                        .background(query.trimmingCharacters(in: .whitespaces).isEmpty ? Tokens.purple.opacity(0.4) : Tokens.purple)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(asking || query.trimmingCharacters(in: .whitespaces).isEmpty)
                if !answer.isEmpty {
                    Text(answer)
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(10)
                        .background(Tokens.tileFill)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }

    private var wikiCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                SectionTitle(title: "RAG-Wiki")
                let summary = wiki.str("summary") ?? wiki.str("content") ?? ""
                Text(summary.isEmpty ? "还没有 Wiki 摘要；上传资料后会自动生成。" : summary)
                    .font(.system(size: 13))
                    .foregroundStyle(summary.isEmpty ? Tokens.sub : Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var docsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "我的资料 · \(docs.count)")
                if docs.isEmpty {
                    Text("还没有私库资料，可在 Android 端上传后同步查看。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(docs.prefix(20).enumerated()), id: \.offset) { _, doc in
                        HStack(spacing: 8) {
                            Image(systemName: "doc.text")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.purple)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(doc.str("title") ?? "资料")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Tokens.ink)
                                Text([doc.str("doc_type"), doc.str("created_at")?.prefix(10).description]
                                    .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.sub)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let docData = APIClient.dict(try await APIClient.payload(
                "/api/v1/private-kb/docs?limit=200", token: session.token, language: session.language))
            docs = (docData["items"] as? [[String: Any]]) ?? []
            let wikiData = APIClient.dict(try await APIClient.payload(
                "/api/v1/private-kb/wiki", token: session.token, language: session.language))
            wiki = wikiData
            errorText = nil
        } catch {
            errorText = "知识库读取失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func ask() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        asking = true
        defer { asking = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/private-kb/ask", method: "POST",
                body: ["query": text, "top_k": 5],
                token: session.token, language: session.language))
            answer = data.str("answer") ?? data.str("reply") ?? data.str("result") ?? "没有找到相关内容"
            errorText = nil
        } catch {
            errorText = "提问失败：\(error.localizedDescription)"
        }
    }
}
