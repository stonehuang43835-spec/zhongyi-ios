import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var voice = RealtimeVoiceClient()
    @State private var showVoice = false

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("你好")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.sub)
                                Text("AI 康养师")
                                    .font(.system(size: 26, weight: .bold))
                                    .foregroundStyle(Tokens.ink)
                                Text("问我今天怎么吃、怎么动、身体有没有要注意的。")
                                    .font(.system(size: 14))
                                    .foregroundStyle(Tokens.sub)
                            }
                        }

                        PrimaryButton(title: "开始语音对话") {
                            showVoice = true
                        }

                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("健康数据")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Tokens.ink)
                                Text("本骨架仅接入登录与实时语音；指标卡、档案、设备同步按 docs/android-full-page-inventory.md 逐页补齐。")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.sub)
                            }
                        }

                        Button("退出登录") { session.logout() }
                            .font(.system(size: 14))
                            .foregroundStyle(Tokens.sub)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("今日")
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(isPresented: $showVoice) {
            VoiceSheet(voice: voice,
                       token: session.token ?? "",
                       memberId: session.memberId ?? "")
        }
    }
}

struct VoiceSheet: View {
    @ObservedObject var voice: RealtimeVoiceClient
    let token: String
    let memberId: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 20) {
            Text("语音对话")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Tokens.ink)
                .padding(.top, 24)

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
            .padding(.bottom, 28)
        }
        .background(Tokens.background.ignoresSafeArea())
        .task {
            if voice.state == .idle {
                voice.start(token: token, memberId: memberId)
            }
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
