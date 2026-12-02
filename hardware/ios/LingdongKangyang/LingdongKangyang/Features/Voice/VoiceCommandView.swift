import SwiftUI

struct VoiceCommandView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var text = ""
    @State private var submitting = false
    @State private var result: [String: Any] = [:]
    @State private var utteranceId = ""
    @State private var errorText: String?
    @State private var message: String?
    @State private var showVoice = false

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("VOICE REPORT")
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.2)
                                .foregroundStyle(Tokens.purple)
                            Text("语音指令上报")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(Tokens.ink)
                            Text("说一句“早上吃了小米粥和鸡蛋，有点头晕”，AI 会拆成时间、餐次、食物、症状并自动存档。")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                            TextEditor(text: $text)
                                .frame(height: 96)
                                .padding(8)
                                .background(Tokens.background)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .font(.system(size: 15))
                            HStack(spacing: 10) {
                                GhostButton(title: "按住说话", icon: "mic.fill") { showVoice = true }
                                PrimaryButton(title: submitting ? "提交中…" : "提交") {
                                    Task { await submit() }
                                }
                                .disabled(submitting || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                        }
                    }

                    if !result.isEmpty { resultCard }
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                    Text("存档内容会进入档案与今日方案；急症请直接拨打 120，不要等待 AI 回复。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
        }
        .navigationTitle("语音记录")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showVoice) { VoiceSheet() }
    }

    private var resultCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "解析结果")
                row("时间", result.str("occurred_at"))
                row("餐次", result.str("meal_period") ?? result.str("period"))
                row("内容", result.str("items_text") ?? result.str("items"))
                row("症状", result.str("symptoms_text") ?? result.str("symptoms"))
                if let confirmation = result.str("confirmation_text"), !confirmation.isEmpty {
                    Text(confirmation)
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Chip(text: result.flag("saved") ? "已存档" : "未存档", tint: result.flag("saved") ? Tokens.green : Tokens.hermes)
                    if result.flag("mock") { Chip(text: "演示数据", tint: Tokens.sub) }
                    Spacer()
                    if !utteranceId.isEmpty {
                        Button("撤销") { Task { await undo() } }
                            .font(.system(size: 13))
                            .foregroundStyle(Tokens.hermes)
                    }
                }
            }
        }
    }

    private func row(_ title: String, _ value: String?) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(title).font(.system(size: 13)).foregroundStyle(Tokens.sub).frame(width: 46, alignment: .leading)
            Text(value?.isEmpty == false ? value! : "—")
                .font(.system(size: 14))
                .foregroundStyle(Tokens.ink)
            Spacer()
        }
    }

    @MainActor
    private func submit() async {
        let content = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else { return }
        submitting = true
        defer { submitting = false }
        let iso = ISO8601DateFormatter().string(from: Date())
        do {
            let payload = try await APIClient.payload(
                "/api/v1/voice/command",
                method: "POST",
                body: [
                    "text": content,
                    "member_id": session.memberId ?? "",
                    "language": session.language,
                    "spoken_at": iso,
                    "ended_at": iso
                ],
                token: session.token,
                language: session.language
            )
            result = APIClient.dict(payload)
            utteranceId = result.str("utterance_id") ?? ""
            message = result.flag("saved") ? "已存档" : nil
            errorText = result.str("error")
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func undo() async {
        guard !utteranceId.isEmpty else { return }
        do {
            _ = try await APIClient.payload(
                "/api/v1/voice/utterances/\(utteranceId)/undo",
                method: "POST",
                token: session.token,
                language: session.language
            )
            result = [:]
            utteranceId = ""
            message = "已撤销"
        } catch {
            errorText = error.localizedDescription
        }
    }
}
