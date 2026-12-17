import SwiftUI

/// 对照 Android `RealtimeVoiceActivity`：
/// 顶部「关闭」+ 标题「小安在听」+ 收音提示 → 状态圆环 → 识别中/回复 → 「说完了」「关闭」。
struct VoiceSheet: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var voice = RealtimeVoiceClient()
    /// 2026-12-12：语音主线走 Qwen Live，失败回退腾讯 RealtimeVoiceClient。
    @StateObject private var qwen = QwenVoiceClient()
    @State private var usingQwen = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            header

            Spacer(minLength: 0)

            Circle()
                .fill(stateColor.opacity(0.16))
                .frame(width: 132, height: 132)
                .overlay(
                    Image(systemName: stateIcon)
                        .font(.system(size: 46))
                        .foregroundStyle(stateColor)
                )

            Text(stateTitle)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Tokens.ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            if !currentTranscript.isEmpty {
                Text("识别中… \(currentTranscript)")
                    .font(.system(size: 15))
                    .foregroundStyle(Tokens.sub)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            if !currentReply.isEmpty {
                ScrollView {
                    Text("小安：\(currentReply)")
                        .font(.system(size: 16))
                        .foregroundStyle(Tokens.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(Tokens.card)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .frame(maxHeight: 220)
                .padding(.horizontal, 20)
            }

            if case .failed = currentState {
                GhostButton(title: "重新连接", icon: "arrow.clockwise") {
                    voice.stop()
                    start()
                }
                .padding(.horizontal, 20)
            }

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                Button("说完了") { voice.interrupt() }
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .foregroundStyle(Tokens.ink)
                    .background(Tokens.background)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                Button("关闭") {
                    voice.stop()
                    dismiss()
                }
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .foregroundStyle(.white)
                .background(Tokens.purple)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .font(.system(size: 16, weight: .medium))
            .padding(.horizontal, 20)
            .padding(.bottom, 26)
        }
        .background(Tokens.background.ignoresSafeArea())
        .task {
            if voice.state == .idle, !DemoMode.isEnabled { start() }
        }
        .onDisappear { stopAll() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("小安在听")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                Spacer()
                Button {
                    voice.stop()
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                        .frame(width: 34, height: 34)
                        .background(Tokens.card)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
            Text("正在实时收音。说完一句会自动理解并回答；再次唤醒或关闭页面结束。内容仅用于康养参考，不构成诊断。")
                .font(.system(size: 12))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
    }


    // MARK: - 生效链路（Qwen 优先，腾讯兜底）

    private var currentTranscript: String {
        usingQwen ? qwen.transcript : voice.partialText
    }

    private var currentReply: String {
        usingQwen ? qwen.replyText : voice.replyText
    }

    private var currentState: QwenVoiceClient.State {
        if usingQwen { return qwen.state }
        switch voice.state {
        case .idle: return .idle
        case .connecting: return .connecting
        case .listening: return .listening
        case .thinking: return .thinking
        case .speaking: return .speaking
        case .failed(let message): return .failed(message)
        }
    }

    private func stopAll() {
        if usingQwen { qwen.stop() }
        voice.stop()
        usingQwen = false
    }

    private func start() {
        // 2026-12-12 用户要求：主线先用 QWEN，腾讯 TTS 只做兜底。
        Task { @MainActor in
            let ok = await qwen.start(
                token: session.token ?? "",
                memberId: session.memberId ?? "",
                language: session.language,
                conversationId: session.conversationId)
            if ok {
                usingQwen = true
                return
            }
            usingQwen = false
            voice.start(
                token: session.token ?? "",
                memberId: session.memberId ?? "",
                language: session.language,
                conversationId: session.conversationId
            )
        }
    }

    private var stateTitle: String {
        switch voice.state {
        case .idle: return "准备中…"
        case .connecting: return "正在连接…"
        case .listening: return "已连接，我在听"
        case .thinking: return "正在理解…"
        case .speaking: return "我在说，可随时打断"
        case .failed(let message): return message
        }
    }

    private var stateIcon: String {
        switch voice.state {
        case .speaking: return "waveform"
        case .thinking: return "ellipsis.bubble"
        case .failed: return "exclamationmark.triangle"
        default: return "mic.fill"
        }
    }

    private var stateColor: Color {
        switch voice.state {
        case .failed: return Tokens.hermes
        case .speaking: return Tokens.purple
        default: return Tokens.green
        }
    }
}
