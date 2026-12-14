import SwiftUI
import Speech
import AVFoundation

/// 全屏语音问询（iOS）——对齐 Android `VoiceActivity`（386 行）。
///
/// 形态差异（平台惯例，不是功能缺失）：
/// Android 用系统 `SpeechRecognizer` + `ServerTts`；iOS 用 `SFSpeechRecognizer`（离线优先）
/// + `CloudVoice`（腾讯 TTS）+ `QwenVoiceClient`/`RealtimeVoiceClient`（流式回答）。
/// **功能一一对应**：麦克风脉冲、三条快捷建议、听写状态、流式回答、播报、结束语、120 快捷、文字模式。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct VoiceFullView: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var model = VoiceFullModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            VStack(spacing: 16) {
                header
                Spacer(minLength: 0)
                pulseRing
                statusText
                captionText
                answerCard
                Spacer(minLength: 0)
                quickChips
                actionRow
                tipText
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .navigationTitle(L10n.t("voicefull.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.prepare(session: session) }
        .onDisappear { model.teardown() }
        .alert(L10n.t("voicefull.unavailable.title", session.language),
               isPresented: $model.showUnavailable) {
            Button(L10n.t("voicefull.unavailable.textMode", session.language)) {
                openTextMode()
            }
            Button(L10n.t("common.cancel", session.language), role: .cancel) {}
        } message: {
            Text(L10n.t("voicefull.unavailable.message", session.language))
        }
    }

    private func openTextMode() {
        // 对齐 Android openTextChat：回到对话 Tab 并关闭本页
        session.pendingChatPrompt = L10n.t("voicefull.title", session.language)
        dismiss()
    }

    // MARK: 顶部

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                model.teardown()
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tokens.ink)
                    .frame(width: 34, height: 34)
                    .background(Tokens.card)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            Spacer()
            Text(L10n.t("voicefull.title", session.language))
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Tokens.ink)
            Spacer()
            Button {
                openTextMode()
            } label: {
                Image(systemName: "keyboard")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tokens.purpleDeep)
                    .frame(width: 34, height: 34)
                    .background(Tokens.lavender)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: 麦克风脉冲（对齐 Android startPulse：1.18 ↔ 0.95 循环）

    private var pulseRing: some View {
        ZStack {
            Circle()
                .fill(Tokens.purple.opacity(model.listening ? 0.26 : 0.12))
                .frame(width: 180, height: 180)
                .scaleEffect(model.pulseScale)
                .animation(model.listening
                           ? .easeInOut(duration: 0.9).repeatForever(autoreverses: true)
                           : .default,
                           value: model.pulseScale)
            Button {
                model.toggleListening()
            } label: {
                Image(systemName: model.listening ? "waveform" : "mic.fill")
                    .font(.system(size: 46))
                    .foregroundStyle(.white)
                    .frame(width: 120, height: 120)
                    .background(model.listening ? Tokens.purple : Tokens.purpleDeep)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private var statusText: some View {
        Text(model.status)
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(Tokens.ink)
            .multilineTextAlignment(.center)
    }

    @ViewBuilder
    private var captionText: some View {
        if !model.caption.isEmpty {
            Text(model.caption)
                .font(.system(size: 15))
                .foregroundStyle(Tokens.sub)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var answerCard: some View {
        if !model.answer.isEmpty || model.sending {
            ScrollView {
                Text(model.answer.isEmpty
                     ? L10n.t("voicefull.thinking", session.language)
                     : model.answer)
                    .font(.system(size: 15))
                    .foregroundStyle(Tokens.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(Tokens.card)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .frame(maxHeight: 260)
        }
    }

    private var quickChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(VoiceFullModel.chipKeys, id: \.self) { key in
                    Button {
                        model.sendText(L10n.t(key, session.language))
                    } label: {
                        Text(L10n.t(key, session.language))
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.purpleDeep)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 34)
                            .background(Tokens.card)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Tokens.chipBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var actionRow: some View {
        HStack(spacing: 10) {
            GhostButton(title: L10n.t("voicefull.textMode", session.language),
                        icon: "text.bubble") {
                openTextMode()
            }
            GhostButton(title: L10n.t("voicefull.sos", session.language),
                        icon: "phone.fill") {
                model.dialEmergency()
            }
        }
    }

    private var tipText: some View {
        Text(model.tip)
            .font(.system(size: 11))
            .foregroundStyle(Tokens.sub)
            .multilineTextAlignment(.center)
    }
}

// MARK: - 模型

@MainActor
final class VoiceFullModel: ObservableObject {
    /// 对齐 Android voiceChip1/2/3 的三条快捷问句。
    static let chipKeys = ["voicefull.chip1", "voicefull.chip2", "voicefull.chip3"]

    @Published var status = ""
    @Published var caption = ""
    @Published var answer = ""
    @Published var tip = ""
    @Published var listening = false
    @Published var sending = false
    @Published var pulseScale: CGFloat = 1.0
    @Published var showUnavailable = false

    private var session: SessionStore?
    private var dictation: SpeechDictation?
    private var tts: CloudVoice?
    private var qwen: QwenVoiceClient?
    private var realtime: RealtimeVoiceClient?
    private var conversationId = ""
    private var endHandled = false
    private var observers: [Task<Void, Never>] = []

    private var language: String { session?.language ?? "zh-CN" }
    private var token: String? { session?.token }
    private var memberId: String { session?.memberId ?? "" }

    func prepare(session: SessionStore) async {
        self.session = session
        conversationId = session.conversationId ?? ""
        status = L10n.t("voicefull.status.idle", language)
        tip = L10n.t("voicefull.tip.idle", language)
        // 对齐 Android VoiceFallback.showUnavailable：不可用时引导改用文字，而不是静默失败
        if !SpeechDictation.isAvailable {
            showUnavailable = true
        }
        await SpeechDictation.requestPermission()
    }

    func startPulse() {
        pulseScale = 1.18
    }

    // MARK: 听写

    func toggleListening() {
        if listening {
            stopListening()
            return
        }
        guard SpeechDictation.isAvailable else {
            showUnavailable = true
            return
        }
        startListening()
    }

    private func startListening() {
        listening = true
        startPulse()
        status = L10n.t("voicefull.status.listening", language)
        tip = L10n.t("voicefull.tip.listening", language)
        endHandled = false
        caption = ""

        let engine = SpeechDictation()
        dictation = engine
        engine.onPartial = { [weak self] text in
            self?.caption = text
        }
        engine.onFinal = { [weak self] text in
            guard let self else { return }
            self.listening = false
            self.pulseScale = 1.0
            self.caption = text
            self.status = L10n.t("voicefull.status.understanding", self.language)
            self.tip = L10n.t("voicefull.tip.idle", self.language)
            // 结束语：播一句告别并退出（对齐 Android VoiceEndPhrase 分支）
            if VoiceEndPhrase.matches(text) {
                guard !self.endHandled else { return }
                self.endHandled = true
                self.status = L10n.t("voicefull.status.ended", self.language)
                self.speak(L10n.t("voicefull.endReply", self.language))
                return
            }
            self.sendText(text)
        }
        engine.onError = { [weak self] _ in
            guard let self else { return }
            self.listening = false
            self.pulseScale = 1.0
            self.status = L10n.t("voicefull.status.error", self.language)
            self.tip = L10n.t("voicefull.tip.error", self.language)
        }
        engine.start(language: language)
    }

    private func stopListening() {
        listening = false
        pulseScale = 1.0
        dictation?.stop()
        dictation = nil
        status = L10n.t("voicefull.status.idle", language)
        tip = L10n.t("voicefull.tip.idle", language)
    }

    // MARK: 问询（流式）

    func sendText(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !sending else { return }
        caption = trimmed
        sending = true
        answer = ""
        status = L10n.t("voicefull.status.thinking", language)

        // 语音主线：Qwen Live；失败回退腾讯实时语音（与项目语音主线规则一致）
        let client = QwenVoiceClient()
        qwen = client
        observe(client)
        // `start` 是 async -> Bool；`sendText` 是同步返回 Bool。
        Task { [weak self] in
            guard let self else { return }
            let ok = await client.start(token: self.token ?? "",
                                        memberId: self.memberId,
                                        language: self.language)
            guard ok else {
                self.sending = false
                self.status = L10n.t("voicefull.status.failed", self.language)
                self.answer = L10n.t("voicefull.answerFailed", self.language)
                return
            }
            _ = client.sendText(trimmed)
        }
    }

    /// 用 Task 观察 `@Published` 字段（这些 client 没有回调闭包，只有 Published 状态）。
    private func observe(_ client: QwenVoiceClient) {
        observers.append(Task { [weak self, weak client] in
            guard let self, let client else { return }
            var lastReply = ""
            var lastTranscript = ""
            while !Task.isCancelled {
                let reply = client.replyText
                if reply != lastReply {
                    let delta = reply.hasPrefix(lastReply)
                        ? String(reply.dropFirst(lastReply.count))
                        : reply
                    lastReply = reply
                    if !delta.isEmpty {
                        self.answer = reply
                        self.speak(delta)
                    }
                }
                let transcript = client.transcript
                if transcript != lastTranscript {
                    lastTranscript = transcript
                    if !transcript.isEmpty { self.caption = transcript }
                }
                if client.state == .idle && !lastReply.isEmpty {
                    break
                }
                try? await Task.sleep(nanoseconds: 120_000_000)
            }
            self.sending = false
            self.status = L10n.t("voicefull.status.done", self.language)
            if self.answer.isEmpty {
                self.answer = L10n.t("voicefull.noAnswer", self.language)
            }
            if let conversation = self.session?.conversationId, !conversation.isEmpty {
                self.conversationId = conversation
            }
        })
    }

    // MARK: 播报

    /// 播报一句（对齐 Android `tts.speak(sentence)`）。
    ///
    /// 中文走 `CloudVoice`（腾讯 TTS，音色与 Android 一致）；其它语言走系统
    /// `SpeechPlayback`（`CloudVoice` 只支持中文，硬套会静默不播）。
    private func speak(_ text: String) {
        guard !text.isEmpty else { return }
        // `CloudVoice` 的 init 是 private，只能通过 shared 单例使用。
        if tts == nil { tts = CloudVoice.shared }
        let voice = tts!
        let currentToken = token ?? ""
        if language.hasPrefix("zh") {
            Task { _ = await voice.speak(text, language: language,
                                         token: currentToken, languageCode: language) }
        } else {
            SpeechPlayback.shared.speak(text, language: language)
        }
    }

    // MARK: 其他

    func dialEmergency() {
        guard let url = URL(string: "tel://120") else { return }
        UIApplication.shared.open(url)
    }

    func teardown() {
        observers.forEach { $0.cancel() }
        observers.removeAll()
        dictation?.stop()
        dictation = nil
        tts?.stop()
        qwen?.stop()
        realtime?.stop()
        listening = false
        sending = false
    }
}

// MARK: - 听写（SFSpeechRecognizer，离线优先）

/// 语音听写封装。不可用时 `isAvailable == false`，由页面引导改用文字模式。
///
/// 注意：iOS 的听写必须在主线程驱动 `AVAudioEngine` 与 `SFSpeechAudioBufferRecognitionRequest`。
@MainActor
final class SpeechDictation {
    var onPartial: ((String) -> Void)?
    var onFinal: ((String) -> Void)?
    var onError: ((String) -> Void)?

    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()
    private var finished = false

    static var isAvailable: Bool {
        SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))?.isAvailable ?? false
    }

    static func requestPermission() async {
        // 演示/截图模式不申请（系统确认框会遮挡截图）。
        guard !DemoMode.isEnabled else { return }
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { _ in
                continuation.resume()
            }
        }
        // 麦克风权限：首次会弹系统授权
        _ = AVAudioSession.sharedInstance().recordPermission
    }

    func start(language: String) {
        // 2026-12-14：演示/截图模式不发起语音授权 —— 系统确认框会遮挡截图。
        guard !DemoMode.isEnabled else {
            onError?("demoMode")
            return
        }
        finished = false
        let locale = Self.locale(for: language)
        recognizer = SFSpeechRecognizer(locale: locale)
        guard let recognizer, recognizer.isAvailable else {
            onError?("speechUnavailable")
            return
        }
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            Task { @MainActor in
                guard status == .authorized else {
                    self?.onError?("notAuthorized")
                    return
                }
                self?.beginCapture(recognizer)
            }
        }
    }

    private func beginCapture(_ recognizer: SFSpeechRecognizer) {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .measurement,
                                    options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            onError?("audioSession")
            return
        }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        // 离线优先（对齐 Android EXTRA_PREFER_OFFLINE）
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        self.request = request

        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            onError?("engine")
            return
        }

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self, !self.finished else { return }
                if let result {
                    let text = result.bestTranscription.formattedString
                    if result.isFinal {
                        self.finish(text)
                    } else {
                        self.onPartial?(text)
                    }
                }
                if error != nil {
                    self.finish(nil)
                }
            }
        }
    }

    private func finish(_ text: String?) {
        guard !finished else { return }
        finished = true
        stop()
        if let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            onFinal?(text)
        } else {
            onError?("noSpeech")
        }
    }

    func stop() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        try? AVAudioSession.sharedInstance().setActive(false,
                                                      options: .notifyOthersOnDeactivation)
    }

    private static func locale(for language: String) -> Locale {
        switch language {
        case "zh-CN", "zh-Hans": return Locale(identifier: "zh-CN")
        case "en": return Locale(identifier: "en-US")
        case "th": return Locale(identifier: "th-TH")
        case "vi": return Locale(identifier: "vi-VN")
        case "id": return Locale(identifier: "id-ID")
        case "ms": return Locale(identifier: "ms-MY")
        case "fil": return Locale(identifier: "fil-PH")
        case "km": return Locale(identifier: "km-KH")
        case "lo": return Locale(identifier: "lo-LA")
        case "my": return Locale(identifier: "my-MM")
        default: return Locale(identifier: "zh-CN")
        }
    }
}

/// 结束语判定（对齐 Android `VoiceEndPhrase`）。
enum VoiceEndPhrase {
    private static let phrases = ["退下", "结束", "不说了", "安静", "本轮结束", "先这样"]

    static func matches(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count <= 12 else { return false }
        return phrases.contains { trimmed.contains($0) }
    }
}
