import SwiftUI

struct VoiceSheet: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var voice = RealtimeVoiceClient()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 18) {
            Text("语音对话")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Tokens.ink)
                .padding(.top, 22)

            Spacer(minLength: 0)

            Circle()
                .fill(stateColor.opacity(0.16))
                .frame(width: 128, height: 128)
                .overlay(
                    Image(systemName: stateIcon)
                        .font(.system(size: 44))
                        .foregroundStyle(stateColor)
                )

            Text(stateTitle)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Tokens.ink)

            if !voice.partialText.isEmpty {
                Text(voice.partialText)
                    .font(.system(size: 15))
                    .foregroundStyle(Tokens.sub)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            if !voice.replyText.isEmpty {
                ScrollView {
                    Text(voice.replyText)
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

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                Button("说完了") { voice.interrupt() }
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .foregroundStyle(Tokens.ink)
                    .background(Tokens.background)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                Button("结束") {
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
            guard voice.state == .idle, !DemoMode.isEnabled else { return }
            voice.start(token: session.token ?? "", memberId: session.memberId ?? "", language: session.language)
        }
        .onDisappear { voice.stop() }
    }

    private var stateTitle: String {
        switch voice.state {
        case .idle: return "准备中"
        case .connecting: return "正在连接…"
        case .listening: return "我在听，请讲"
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
