import SwiftUI

/// 对照 Android `RealtimeVoiceActivity`：
/// 顶部「关闭」+ 标题「小安在听」+ 收音提示 → 状态圆环 → 识别中/回复 → 「说完了」「关闭」。
struct VoiceSheet: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var voice = RealtimeVoiceClient()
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

            if !voice.partialText.isEmpty {
                Text("识别中… \(voice.partialText)")
                    .font(.system(size: 15))
                    .foregroundStyle(Tokens.sub)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            if !voice.replyText.isEmpty {
                ScrollView {
                    Text("小安：\(voice.replyText)")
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

            if case .failed = voice.state {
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
        .onDisappear { voice.stop() }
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

    private func start() {
        voice.start(
            token: session.token ?? "",
            memberId: session.memberId ?? "",
            language: session.language
        )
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
