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
    /// 保险库条目（2026-12-15 新增，对齐 Android `PrivateKbActivity` 的 vault 区）。
    /// Android 有 `/private-kb/vault/items` 列表 + 单条解密 + 分享文件；
    /// iOS 此前完全缺失这一整块（无 vault、无解密、无分享）。
    @State private var vaultItems: [[String: Any]] = []
    @State private var vaultPreview: String?
    @State private var vaultFileURL: URL?
    /// 2026-12-15（第 105 轮）：写 Wiki（对齐 Android POST /private-kb/notes）
    @State private var composeTitle = ""
    @State private var composeTags = ""
    @State private var composeBody = ""
    @State private var saving = false
    @State private var toast: String?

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
                    composeCard
                    wikiCard
                    docsCard
                    vaultCard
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
                Text("只检索私有库，不做康养分析；需要公共康养知识库+完整健康档案分析请使用问询页。")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                InputField(placeholder: "例如：我的资料里提到过哪些饮食记录？", text: $query)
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

    /// 写一篇私库 Wiki（对齐 Android 「写一篇私库 Wiki」）。
    private var composeCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "写一篇私库 Wiki")
                Text("私库只按当前账号隔离，其他账号不可见。")
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.sub)
                InputField(placeholder: "标题", text: $composeTitle)
                InputField(placeholder: "标签（可空）", text: $composeTags)
                TextField("正文内容", text: $composeBody, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .padding(9)
                    .frame(minHeight: 90, alignment: .topLeading)
                    .background(Tokens.lavender)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                GhostButton(title: saving ? "保存中…" : "保存",
                            icon: "square.and.arrow.down") {
                    Task { await saveWiki() }
                }
                if let toast {
                    Text(toast)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
            }
        }
    }

    /// POST /api/v1/private-kb/notes（doc_type=wiki）。
    @MainActor
    private func saveWiki() async {
        let t = composeTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let c = composeBody.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !c.isEmpty else {
            toast = "标题和内容不能为空"
            return
        }
        saving = true
        defer { saving = false }
        let tags = composeTags
            .split(whereSeparator: { $0 == "," || $0 == "，" || $0 == " " })
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        do {
            _ = try await APIClient.payload(
                "/api/v1/private-kb/notes", method: "POST",
                body: ["title": t, "content": c, "doc_type": "wiki", "tags": tags],
                token: session.token, language: session.language)
            composeTitle = ""
            composeTags = ""
            composeBody = ""
            toast = "操作成功"
            await load()
        } catch {
            toast = "操作失败，请稍后重试"
            errorText = "操作失败，请稍后重试：" + error.localizedDescription
        }
    }

    /// DELETE /api/v1/private-kb/docs/{id}
    @MainActor
    private func deleteDoc(_ doc: [String: Any]) async {
        guard let id = doc.str("id"), !id.isEmpty else { return }
        let encoded = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        do {
            _ = try await APIClient.payload(
                "/api/v1/private-kb/docs/\(encoded)", method: "DELETE",
                token: session.token, language: session.language)
            toast = "操作成功"
            await load()
        } catch {
            errorText = "操作失败，请稍后重试：" + error.localizedDescription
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
                            Button {
                                Task { await deleteDoc(doc) }
                            } label: {
                                Text("删除")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(Tokens.hermes)
                                    .padding(.horizontal, 9)
                                    .frame(minHeight: 26)
                                    .background(Tokens.hermes.opacity(0.12))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }

    // MARK: 保险库（对齐 Android `PrivateKbActivity` 的 vault 区）

    private var vaultCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "加密保险库 · \(vaultItems.count)")
                Text("条目在本机用 AES-GCM 解密；密钥只存本机 Keychain，"
                     + "服务端只有密文，公司也无法恢复。")
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.muted)
                    .fixedSize(horizontal: false, vertical: true)

                if vaultItems.isEmpty {
                    Text("还没有加密条目。可在 Android 端加密上传后同步查看密文；"
                         + "注意两端密钥独立，跨设备无法解密。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(Array(vaultItems.prefix(20).enumerated()), id: \.offset) { _, item in
                        HStack(spacing: 8) {
                            Image(systemName: "lock.doc")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.purple)
                            Text(item.str("title") ?? item.str("file_name") ?? "加密条目")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Tokens.ink)
                                .lineLimit(1)
                            Spacer()
                            Button {
                                Task { await openVault(item) }
                            } label: {
                                Text("解密")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Tokens.purpleDeep)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.vertical, 4)
                    }
                }

                // 解密后的文本预览 + 分享
                if let vaultPreview {
                    Text(vaultPreview)
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Tokens.tileFill)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                if let vaultFileURL {
                    ShareLink(item: vaultFileURL) {
                        HStack(spacing: 6) {
                            Image(systemName: "square.and.arrow.up")
                            Text("分享文件")
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tokens.purpleDeep)
                    }
                }
            }
        }
    }

    /// 取单条密文 → 本机解密 → 写临时文件（文本则同时预览），对齐 Android `decryptVaultItem`。
    @MainActor
    private func openVault(_ item: [String: Any]) async {
        guard let id = item.str("id"), !id.isEmpty else { return }
        vaultPreview = nil
        vaultFileURL = nil
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/private-kb/vault/items/\(id)",
                token: session.token, language: session.language))
            guard let cipher = data.str("ciphertext"), let nonce = data.str("nonce") else {
                errorText = "该条目缺少密文或 nonce"
                return
            }
            let plain = try PrivateVaultCrypto.decrypt(ciphertextB64: cipher, nonceB64: nonce)
            let name = data.str("file_name") ?? "decrypted.bin"
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent(name.replacingOccurrences(of: "/", with: "_"))
            try plain.write(to: url)
            vaultFileURL = url

            // looksText：能按 UTF-8 解出且无控制字符即视为文本（对齐 Android `looksText`）
            if let text = String(data: plain, encoding: .utf8),
               !text.unicodeScalars.contains(where: { $0.value < 9 }) {
                vaultPreview = text.count > 5000 ? String(text.prefix(5000)) + "\n…" : text
            }
            errorText = nil
        } catch {
            errorText = "解密失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func load() async {        loading = true
        defer { loading = false }
        do {
            let docData = APIClient.dict(try await APIClient.payload(
                "/api/v1/private-kb/docs?limit=200", token: session.token, language: session.language))
            docs = (docData["items"] as? [[String: Any]]) ?? []
            let wikiData = APIClient.dict(try await APIClient.payload(
                "/api/v1/private-kb/wiki", token: session.token, language: session.language))
            wiki = wikiData
            // 保险库条目（与 Android 同接口）
            if let vaultData = try? await APIClient.payload(
                "/api/v1/private-kb/vault/items?limit=100",
                token: session.token, language: session.language) {
                vaultItems = APIClient.dict(vaultData).listOfDicts("items")
            }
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
