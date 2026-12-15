import SwiftUI

struct ShareCardView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var image: UIImage?
    @State private var fileURL: URL?
    @State private var loading = false
    @State private var errorText: String?
    @State private var overview: [String: Any] = [:]
    @State private var summary: [String: Any] = [:]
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
                                    Text("分享健康成果卡")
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
                        EmptyState(icon: "photo", title: "卡片生成中", message: "正在汇总今天的健康数据。")
                    }
                    if let errorText { Banner(text: errorText) }

                    // 隐私开关（对齐 Android `ShareCardActivity` 的隐私行）
                    HeroCard {
                        VStack(alignment: .leading, spacing: 4) {
                            Toggle(isOn: $maskName) {
                                Text("姓名打码")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.ink)
                            }
                            .tint(Tokens.purple)
                            Toggle(isOn: $maskMetrics) {
                                Text("指标打码")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.ink)
                            }
                            .tint(Tokens.purple)
                        }
                    }
                    // 部署目标是 iOS 16.0，只能用单参数 `onChange(of:)`；
                    // 双参数 `{ oldValue, newValue in }` 是 iOS 17 API，会编译失败。
                    .onChange(of: maskName) { _ in Task { await build() } }
                    .onChange(of: maskMetrics) { _ in Task { await build() } }

                    Text("卡片只包含健康评分与公开指标，不含报告原文与身份信息。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
        }
        .navigationTitle("分享成果卡")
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
            summary = (try? await session.api.wearableSummary(memberId: memberId)) ?? [:]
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
            disclaimer: "数据来自可穿戴设备与健康档案，仅作康养记录，不构成诊断。"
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
