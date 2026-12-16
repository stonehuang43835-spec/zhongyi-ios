import SwiftUI

struct ShareCardView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var image: UIImage?
    @State private var fileURL: URL?
    @State private var loading = false
    @State private var errorText: String?
    @State private var overview: [String: Any] = [:]
    @State private var summary: [String: Any] = [:]
    /// 2026-12-15（第 162 轮）：每日卡 / 每周卡（对齐 Android 两个 tab）
    @State private var mode: ShareMode = .daily
    /// 隐私开关（2026-12-15 新增，对齐 Android `ShareCardActivity` 的
    /// `maskName` / `maskMetrics` 两个 MaterialCheckBox）。
    ///
    /// <p>Android 把它们持久化在 `ShareCards.privacy()`，默认都为 true（打码）；
    /// iOS 同样用 `@AppStorage` 持久化，默认 true，保持默认行为一致。</p>
    @AppStorage("share.mask_name") private var maskName = true
    @AppStorage("share.mask_metrics") private var maskMetrics = true

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("卡片类型", selection: $mode) {
                        Text(ShareCardCopy.dailyCard).tag(ShareMode.daily)
                        Text(ShareCardCopy.weeklyCard).tag(ShareMode.weekly)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: mode) { _ in Task { await build() } }
                    if loading && image == nil {
                        LoadingBar()
                    } else if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .shadow(color: .black.opacity(0.08), radius: 12, y: 6)
                        if let fileURL {
                            ShareLink(item: fileURL, preview: SharePreview("灵动康养云健康卡", image: Image(uiImage: image))) {
                                HStack {
                                    Image(systemName: "square.and.arrow.up")
                                    // 2026-12-16（第 219 轮）：原先硬编码「每日卡」——
                                    // 与 Android share_send=「分享」不一致，且导致 weekly 模式下
                                    // 出现两个「每日卡」按钮（分段控件 + 分享按钮）。
                                    Text(ShareCardCopy.share)
                                }
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 50)
                                .background(Tokens.purple)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                        }
                    } else {
                        EmptyState(icon: "photo", title: "正在生成分享卡…",
                                   message: "暂时没有可分享的数据，完成今日行动后再来看看")
                    }
                    if let errorText { Banner(text: errorText) }

                    // 隐私开关（对齐 Android `ShareCardActivity` 的隐私行）
                    HeroCard {
                        VStack(alignment: .leading, spacing: 4) {
                            Toggle(isOn: $maskName) {
                                Text(ShareCardCopy.hideName)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.ink)
                            }
                            .tint(Tokens.purple)
                            Toggle(isOn: $maskMetrics) {
                                Text(ShareCardCopy.hideMetrics)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.ink)
                            }
                            .tint(Tokens.purple)
                        }
                    }
                    // 部署目标是 iOS 16.0，只能用单参数 `onChange(of:)`；
                    // 双参数 `{ oldValue, newValue in }` 是 iOS 17 API，会编译失败。
                    // 2026-12-15（第 182 轮）：开关变化时同步到后端
                    // （对齐 Android `POST /share/card/{type}/privacy`）
                    .onChange(of: maskName) { _ in
                        Task { await build(); await syncPrivacy() }
                    }
                    .onChange(of: maskMetrics) { _ in
                        Task { await build(); await syncPrivacy() }
                    }

                    Text(ShareCardCopy.privacyOn + " · " + ShareCardCopy.aggregateOnly)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
        }
        .navigationTitle(mode == .weekly ? ShareCardCopy.weekResult
                                : ShareCardCopy.todayResult)
        .navigationBarTitleDisplayMode(.inline)
        .task { await build() }
    }

    @MainActor
    private func build() async {
        guard session.isLoggedIn else { return }
        loading = true
        defer { loading = false }
        if let memberId = session.memberId {
            overview = (try? await session.api.healthOverview(memberId: memberId)) ?? [:]
            // 2026-12-15（第 162 轮）：周卡取 7 天聚合（对齐 Android 每周卡口径）
            summary = (try? await session.api.wearableSummary(
                memberId: memberId, days: mode == .weekly ? 7 : 1)) ?? [:]
        }
        let content = ShareCardContent(
            date: Date(),
            score: maskMetrics ? 0 : (overview.integer("score") ?? 0),
            scoreLabel: maskMetrics ? "已隐藏" : (overview.str("score_label") ?? "康养记录"),
            sleep: maskMetrics ? "--" : metricText("sleep"),
            steps: maskMetrics ? "--" : metricText("steps"),
            heartRate: maskMetrics ? "--" : metricText("heart_rate"),
            // 姓名打码：只露姓氏 + 星号（Android `ShareCards.maskName` 同口径）
            memberName: maskName
                ? maskedName(overview.str("member_name") ?? "家庭成员")
                : (overview.str("member_name") ?? "家庭成员"),
            disclaimer: "数据来自可穿戴设备与健康档案，仅作康养记录，不构成诊断。",
            title: mode == .weekly ? ShareCardCopy.weekResult : ShareCardCopy.todayResult,
        )
        let renderer = ImageRenderer(content: content.frame(width: 360))
        renderer.scale = 3
        if let uiImage = renderer.uiImage {
            image = uiImage
            if let data = uiImage.pngData() {
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("kangyang-share.png")
                try? data.write(to: url)
                fileURL = url
            }
        } else {
            errorText = "卡片渲染失败，请稍后重试"
        }
    }

    /// 把隐私开关同步到后端（对齐 Android `POST /share/card/{type}/privacy`）。
    ///
    /// 失败静默：本地 `@AppStorage` 仍是有效来源，只是后端不知道而已。
    @MainActor
    private func syncPrivacy() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        let cardType = mode == .weekly ? "weekly" : "daily"
        _ = try? await APIClient.payload(
            "/api/v1/share/card/\(cardType)/privacy",
            method: "POST",
            body: ["member_id": memberId,
                   "mask_name": maskName,
                   "mask_metrics": maskMetrics],
            token: session.token, language: session.language)
    }

    private func metricText(_ key: String) -> String {
        summary.obj("types").obj(key).wearableLatestText ?? "--"
    }

    /// 姓名打码：保留首字（姓），其余替换为 `*`。
    /// 对齐 Android `ShareCards` 的 `mask_name` 口径（不暴露完整姓名）。
    private func maskedName(_ name: String) -> String {
        guard let first = name.first else { return "家庭成员" }
        let stars = String(repeating: "*", count: max(name.count - 1, 1))
        return String(first) + stars
    }
}

struct ShareCardContent: View {
    let date: Date
    let score: Int
    let scoreLabel: String
    let sleep: String
    let steps: String
    let heartRate: String
    let memberName: String
    let disclaimer: String
    let title: String

    private var dateText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy年M月d日"
        return formatter.string(from: date)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Circle()
                    .fill(Tokens.purple)
                    .frame(width: 28, height: 28)
                    .overlay(Image(systemName: "leaf.fill").font(.system(size: 13)).foregroundStyle(.white))
                VStack(alignment: .leading, spacing: 1) {
                    Text("灵动康养云").font(.system(size: 15, weight: .semibold)).foregroundStyle(Tokens.ink)
                    // 2026-12-15（第 162 轮）：日卡/周卡标题（对齐 Android「今日/本周健康成果」）
                    Text(title).font(.system(size: 11, weight: .medium)).foregroundStyle(Tokens.purpleDeep)
                    Text("AI 康养师 · \(dateText)").font(.system(size: 11)).foregroundStyle(Tokens.sub)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("\(score)")
                    .font(.system(size: 46, weight: .bold))
                    .foregroundStyle(Tokens.purple)
                Text(scoreLabel)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                Text(memberName)
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
            }

            HStack(spacing: 12) {
                stat("睡眠", sleep, "h")
                stat("步数", steps, "步")
                stat("心率", heartRate, "bpm")
            }

            Text(disclaimer)
                .font(.system(size: 10))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(22)
        .background(
            LinearGradient(colors: [Color(hex: 0xF6F5FD), Color.white],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func stat(_ title: String, _ value: String, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11)).foregroundStyle(Tokens.sub)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value).font(.system(size: 19, weight: .semibold)).foregroundStyle(Tokens.ink)
                Text(unit).font(.system(size: 10)).foregroundStyle(Tokens.sub)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 分享卡文案（对齐 Android `ShareCardActivity` 的 R.string.share_*）

enum ShareCardCopy {
    static let disclaimer = "仅作日常康养参考，不替代医生；急症请拨 120。"
    static let aggregateOnly = "仅展示聚合信息"
    static let saveImage = "保存图片"
    static let share = "分享"
    static let saveFailed = "保存或分享失败，请稍后重试"
    static let savedToAlbum = "图片已保存到相册"
    static let close = "关闭"
    static let privacyOn = "已开启隐私脱敏"
    static let hideName = "隐藏姓名/手机号"
    static let hideMetrics = "隐藏具体指标"
    static let dailyCard = "每日卡"
    static let weeklyCard = "每周卡"
    static let todayResult = "今日健康成果"
    static let weekResult = "本周健康成果"
    static let levelNormal = "平稳"
    static let levelWatch = "需要留意"
    static let levelFocus = "需重点关注"
    static let periodPrefix = "日期："
    static let riskPrefix = "异常分级："
    static let knowledgePrefix = "知识依据："
    static let invitePrefix = "邀请码："
    /// 行为/用药依从率
    static func adherence(behavior: Int, medication: Int) -> String {
        "行为依从率 \(behavior)% · 用药依从率 \(medication)%"
    }
    /// 连续完成天数
    static func streak(_ days: Int) -> String {
        "连续完成 \(days) 天"
    }
}


/// 2026-12-15（第 162 轮）：每日卡 / 每周卡。
enum ShareMode: String, CaseIterable {
    case daily
    case weekly
}