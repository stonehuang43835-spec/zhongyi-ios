import SwiftUI

/// iOS 每日问候语设置页：对齐 Android 弹窗/鸿蒙页的说明与预览。
/// Windows 无 Xcode，未编译验证。
struct MorningGreetingSettingsView: View {
    @EnvironmentObject private var session: SessionStore
    @AppStorage("greeting_voice_enabled") private var voiceEnabled = true
    @State private var morning: [String: Any] = [:]
    @State private var loading = false
    @State private var previewing = false
    @State private var message: String?
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    Text("每天 05:00–11:00 首次打开 App 时，AI 康养师会结合最近睡眠、心率/血氧、近期复查安排，给出一句今天的专业重点和建议；默认语音播报，可在此关闭。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    HeroCard {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("语音播报")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Tokens.ink)
                                Text(voiceEnabled ? "已开启：打开 App 时播报今日问候" : "已关闭：只显示文字问候")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                            }
                            Spacer()
                            Toggle("", isOn: $voiceEnabled).labelsHidden().tint(Tokens.purple)
                        }
                    }
                    Button {
                        Task { await load() }
                    } label: {
                        Text(loading ? "正在生成…" : "预览今日问候")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Tokens.purple)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(loading)
                    HStack(spacing: 10) {
                        Button {
                            Task { await previewVoice() }
                        } label: {
                            Text(previewing ? "播放中…" : "试听今日问候")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Tokens.purple)
                                .frame(maxWidth: .infinity)
                                .frame(height: 42)
                                .background(Tokens.purpleSoft)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(previewing)
                        Button("停止") {
                            CloudVoice.shared.stop()
                            SpeechPlayback.shared.stop()
                        }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                    }
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                    if let greeting = morning.str("greeting"), !greeting.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                SectionTitle(title: "今日问候")
                                Text(greeting)
                                    .font(.system(size: 14))
                                    .foregroundStyle(Tokens.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                                if let detail = morning.str("advice"), !detail.isEmpty {
                                    Text(detail)
                                        .font(.system(size: 12))
                                        .foregroundStyle(Tokens.sub)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    Text("问候语不是简单寒暄，会结合昨夜数据与近期复查安排；具体诊疗以医生意见为准。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("每日问候语")
        .navigationBarTitleDisplayMode(.inline)
        .task { if morning.isEmpty { await load() } }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("MORNING CARE")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Tokens.purple)
            Text("每日问候语")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tokens.ink)
        }
    }

    @MainActor
    private func load() async {
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            morning = try await session.api.morning()
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func previewVoice() async {
        guard !previewing else { return }
        previewing = true
        message = nil
        errorText = nil
        defer { previewing = false }
        if morning.isEmpty {
            await load()
        }
        let parts = [morning.str("greeting"), morning.str("sleep_label"), morning.str("advice")]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
        let text = parts.isEmpty ? "早上好，我是小安。今天也照顾好自己。" : parts.joined(separator: "。")
        let cloud = await CloudVoice.shared.speak(
            text,
            language: "zh-CN",
            token: session.token ?? "",
            languageCode: session.language
        )
        if cloud {
            message = "正在使用账号云端音色播报"
        } else {
            SpeechPlayback.shared.speak(text, language: session.language)
            message = "云端不可用，已回退系统语音"
        }
    }
}
