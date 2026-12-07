import PhotosUI
import SwiftUI

/// 对照 Android `android-tongue-analysis-fixed-1.5.167.png`：
/// 顶部 eyebrow + 标题 + 说明 → 照片区 + 状态 + 拍照按钮 →「本次观察」四项属性 + 舌象所见 → 历史记录。
struct TongueView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var pickerItem: PhotosPickerItem?
    @State private var analyzing = false
    @State private var result: [String: Any] = [:]
    @State private var history: [[String: Any]] = []
    @State private var loadingHistory = false
    @State private var errorText: String?
    @State private var preview: UIImage?
    @State private var expandedId: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    captureCard
                    if !result.isEmpty { observationCard }
                    historyCard
                    if let errorText { Banner(text: errorText) }
                    Text("舌象分析仅作中医康养参考，不构成诊断；拍摄时用自然光、伸出舌头平放、避免刚进食染色食物。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await loadHistory() }
        }
        .navigationTitle(L10n.t("tongue.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadHistory() }
        .onChange(of: pickerItem) { item in
            guard let item else { return }
            Task { await analyze(item) }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("TONGUE OBSERVATION")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Tokens.purple)
            Text("舌象观察")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tokens.ink)
            Text("在自然光下拍一张正面舌面照片。结果只用于日常康养参考，不替代专业判断；每次记录会按日期保存并写入健康档案。")
                .font(.system(size: 13))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var captureCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 12) {
                if let preview {
                    Image(uiImage: preview)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 200)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                if let status = analyzeStatus {
                    Text(status)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(result.flag("saved") ? Tokens.green : Tokens.hermes)
                }
                PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                    HStack {
                        Image(systemName: "camera.fill")
                        Text(analyzing ? "分析中…" : L10n.t("tongue.capture", session.language))
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(analyzing ? Tokens.sub : Tokens.purple)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .disabled(analyzing)
            }
        }
    }

    private var observationCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("本次观察")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                row(L10n.t("tongue.tongue_color", session.language), result.str("tongue_color"))
                row(L10n.t("tongue.tongue_shape", session.language), result.str("tongue_shape"))
                row(L10n.t("tongue.coating_color", session.language), result.str("coating_color"))
                row(L10n.t("tongue.coating_texture", session.language), result.str("coating_texture"))
                if let hints = result.str("syndrome_hints"), !hints.isEmpty {
                    row("证候提示", hints)
                }
                if !observationText.isEmpty {
                    Text("舌象所见：\(observationText)")
                        .font(.system(size: 14))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
                if let suggestions = result.str("suggestions"), !suggestions.isEmpty {
                    Text(suggestions)
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if result.flag("saved") {
                    Chip(text: "已保存到舌象记录与健康档案", tint: Tokens.green)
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
                    ForEach(Array(history.prefix(10).enumerated()), id: \.offset) { pair in
                        let item = pair.element
                        VStack(alignment: .leading, spacing: 6) {
                            Button {
                                expandedId = expandedId == item.str("id") ? nil : item.str("id")
                            } label: {
                                HStack(alignment: .top, spacing: 10) {
                                    if let url = item.str("image_url"), !url.isEmpty {
                                        AuthedImage(urlString: url, token: session.token)
                                            .frame(width: 54, height: 54)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                    }
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(Self.dateLabel(item.str("analyzed_at") ?? item.str("created_at")))
                                            .font(.system(size: 12))
                                            .foregroundStyle(Tokens.sub)
                                        Text(item.str("analysis_summary") ?? item.str("syndrome_hints") ?? "舌象记录")
                                            .font(.system(size: 14))
                                            .foregroundStyle(Tokens.ink)
                                            .lineLimit(expandedId == item.str("id") ? nil : 2)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 11))
                                        .foregroundStyle(Tokens.muted)
                                }
                            }
                            .buttonStyle(.plain)
                            if expandedId == item.str("id") {
                                if let analysis = item.str("analysis"), !analysis.isEmpty {
                                    Text(analysis)
                                        .font(.system(size: 12))
                                        .foregroundStyle(Tokens.sub)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                if let hints = item["syndrome_hints"] as? [String], !hints.isEmpty {
                                    Text("证型提示：" + hints.joined(separator: "、"))
                                        .font(.system(size: 12))
                                        .foregroundStyle(Tokens.sub)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }

    private func row(_ title: String, _ value: String?) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(title)
                .font(.system(size: 13))
                .foregroundStyle(Tokens.sub)
                .frame(width: 62, alignment: .leading)
            Text(value?.isEmpty == false ? value! : "--")
                .font(.system(size: 14))
                .foregroundStyle(Tokens.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private var analyzeStatus: String? {
        if analyzing { return "正在识别舌色、苔色与纹理，请稍候…" }
        if result.isEmpty { return nil }
        if result.str("save_error") != nil { return "分析完成，但保存到档案失败" }
        return result.flag("saved") ? "分析完成，已保存到舌象记录和健康档案" : "分析完成，未保存（可重试）"
    }

    private var observationText: String {
        if let text = result.str("analysis"), !text.isEmpty { return text }
        if let dict = result["analysis"] as? [String: Any] {
            if let text = APIClient.string(dict["summary"]) ?? APIClient.string(dict["analysis"]), !text.isEmpty {
                return text
            }
        }
        return result.str("analysis_summary") ?? ""
    }

    private static func dateLabel(_ raw: String?) -> String {
        guard let raw, raw.count >= 10 else { return "记录" }
        return String(raw.prefix(10))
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
