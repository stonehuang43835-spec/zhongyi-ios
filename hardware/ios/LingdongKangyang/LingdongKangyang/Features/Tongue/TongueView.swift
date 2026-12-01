import PhotosUI
import SwiftUI

struct TongueView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var pickerItem: PhotosPickerItem?
    @State private var analyzing = false
    @State private var result: [String: Any] = [:]
    @State private var history: [[String: Any]] = []
    @State private var loadingHistory = false
    @State private var errorText: String?
    @State private var preview: UIImage?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    captureCard
                    if !result.isEmpty { resultCard }
                    historyCard
                    if let errorText { Banner(text: errorText) }
                    Text("舌象分析仅作中医康养参考，不构成诊断；拍摄时用自然光、伸出舌头平放、避免刚进食染色食物。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
            .refreshable { await loadHistory() }
        }
        .navigationTitle("舌象记录")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadHistory() }
        .onChange(of: pickerItem) { item in
            guard let item else { return }
            Task { await analyze(item) }
        }
    }

    private var captureCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("拍一张舌象")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                Text("选一张自然光下的舌头照片，AI 会给出舌色、苔色与调理方向。")
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.sub)
                if let preview {
                    Image(uiImage: preview)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 180)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                    HStack {
                        Image(systemName: "camera.fill")
                        Text(analyzing ? "分析中…" : "选择照片并分析")
                    }
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(analyzing ? Tokens.sub : Tokens.purple)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .disabled(analyzing)
            }
        }
    }

    private var resultCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "分析结果")
                if let color = result.str("tongue_color"), !color.isEmpty {
                    row("舌色", color)
                }
                if let coating = result.str("coating_color"), !coating.isEmpty {
                    row("苔色", coating)
                }
                if let shape = result.str("tongue_shape"), !shape.isEmpty {
                    row("舌形", shape)
                }
                if let hints = result.str("syndrome_hints"), !hints.isEmpty {
                    row("证候提示", hints)
                }
                if let summary = result.str("analysis_summary"), !summary.isEmpty {
                    Text(summary)
                        .font(.system(size: 14))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let suggestions = result.str("suggestions"), !suggestions.isEmpty {
                    Text(suggestions)
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if result.flag("saved") {
                    Chip(text: "已保存到档案", tint: Tokens.green)
                }
            }
        }
    }

    private var historyCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "历史记录")
                if loadingHistory && history.isEmpty {
                    LoadingBar()
                } else if history.isEmpty {
                    EmptyState(icon: "camera.macro", title: "还没有舌象记录")
                } else {
                    ForEach(Array(history.prefix(10).enumerated()), id: \.offset) { _, item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.str("analyzed_at")?.prefix(10).description ?? "记录")
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                            Text(item.str("analysis_summary") ?? item.str("syndrome_hints") ?? "舌象记录")
                                .font(.system(size: 14))
                                .foregroundStyle(Tokens.ink)
                                .lineLimit(3)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(title).font(.system(size: 13)).foregroundStyle(Tokens.sub).frame(width: 62, alignment: .leading)
            Text(value).font(.system(size: 14)).foregroundStyle(Tokens.ink)
            Spacer()
        }
    }

    @MainActor
    private func analyze(_ item: PhotosPickerItem) async {
        guard let token = session.token else { return }
        analyzing = true
        defer { analyzing = false }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                errorText = "读取照片失败，请重试"
                return
            }
            preview = UIImage(data: data)
            let dataUrl = "data:image/jpeg;base64,\(data.base64EncodedString())"
            var body: [String: Any] = ["image_url": dataUrl, "additional_info": ""]
            if let memberId = session.memberId, !memberId.isEmpty { body["member_id"] = memberId }
            let payload = try await APIClient.payload(
                "/api/v1/tongue/analyze",
                method: "POST",
                body: body,
                token: token,
                language: session.language
            )
            result = APIClient.dict(payload)
            if result.str("save_error") != nil {
                errorText = "分析完成，但保存到档案失败：\(result.str("save_error") ?? "")"
            }
            await loadHistory()
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func loadHistory() async {
        guard session.isLoggedIn else { return }
        loadingHistory = true
        defer { loadingHistory = false }
        do {
            let page = try await session.api.tongueHistory(page: 1, pageSize: 20)
            history = page.listOfDicts("items")
        } catch {
            if history.isEmpty { errorText = error.localizedDescription }
        }
    }
}
