import AVFoundation
import Foundation

/// Qwen-Audio-Live 实时语音客户端（2026-12-12，主线）。
///
/// 用户要求：手机端（安卓/苹果/鸿蒙）语音沟通主线先用 QWEN，腾讯 TTS 只做兜底。
///
/// 协议与 Android `QwenVoiceSession`、鸿蒙 `QwenVoice` 完全一致（后端 `/api/v1/voice/qwen`）：
/// - 上行：16k 单声道 PCM 二进制帧；也可发 JSON `{"type":"user_text","text":...}`；
/// - 下行：`audio_start{rate}` / `audio_chunk{data:base64}` / `audio_end` /
///         `asr{append,text}` / `reply{append,text}` / `end` / `error`。
///
/// 与 `RealtimeVoiceClient`（走 /voice/realtime + 腾讯 TTS）的区别：Qwen 端到端语音、
/// 首音更快；失败时由调用方回退 `RealtimeVoiceClient`。
@MainActor
final class QwenVoiceClient: NSObject, ObservableObject {
    enum State: Equatable {
        case idle
        case connecting
        case listening
        case thinking
        case speaking
        case failed(String)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var transcript = ""
    @Published private(set) var replyText = ""
    @Published private(set) var statusText = ""

    /// 下行音频采样率（Qwen 默认 24k）。
    private var outputRate: Double = 24000
    private var socket: URLSessionWebSocketTask?
    private var session: URLSession?
    private let engine = AVAudioEngine()
    private var player: AVAudioPlayer?
    private var audioQueue: [Data] = []
    private var pcmBuffer = Data()
    private var playing = false
    private var micTapInstalled = false
    private var converter: AVAudioConverter?
    private var sourceFormat: AVAudioFormat?

    private static let targetFormat = AVAudioFormat(
        commonFormat: .pcmFormatInt16, sampleRate: 16000, channels: 1, interleaved: true)

    // MARK: - 生命周期

    /// 建立 Qwen 会话；返回 false 表示不可用，调用方应回退腾讯链路。
    func start(token: String, memberId: String, language: String = "zh-CN",
               conversationId: String? = nil) async -> Bool {
        guard let url = Self.makeURL(token: token, memberId: memberId, language: language,
                                     conversationId: conversationId) else {
            return false
        }
        state = .connecting
        do {
            try await startAudio()
        } catch {
            state = .failed("麦克风启动失败：\(error.localizedDescription)")
            await stopAudio()
            return false
        }
        let configuration = URLSessionConfiguration.default
        let session = URLSession(configuration: configuration)
        self.session = session
        let socket = session.webSocketTask(with: url)
        self.socket = socket
        socket.resume()

        // 等握手：最多 6 秒；服务端不接受时会先发 error 或直接断开
        let opened = await waitForOpen(timeout: 6.0)
        if !opened {
            state = .failed("Qwen 连接超时")
            await stopAudio()
            stop()
            return false
        }
        state = .listening
        statusText = "Qwen 实时语音已连接"
        receiveLoop()
        return true
    }

    func stop() {
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        session?.invalidateAndCancel()
        session = nil
        Task { await stopAudio() }
        state = .idle
    }

    /// 用户插话：由 Qwen 原生处理双工；这里只清空待播队列。
    func interrupt() {
        audioQueue.removeAll()
        pcmBuffer.removeAll()
        player?.stop()
        player = nil
        playing = false
        state = .listening
    }

    /// 已废弃：Qwen Live 该端点只接受音频输入，发送文本会被忽略，
    /// 并让会话空转到超时（2026-12-12 实测）。要模型听到内容只能走音频上行。
    @discardableResult
    func sendText(_ text: String) -> Bool {
        guard let socket else { return false }
        let payload: [String: Any] = ["type": "user_text", "text": text]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let string = String(data: data, encoding: .utf8) else { return false }
        socket.send(.string(string)) { _ in }
        return true
    }

    // MARK: - URL / 握手

    private static func makeURL(token: String, memberId: String, language: String,
                                conversationId: String?) -> URL? {
        var components = URLComponents(string: "wss://deeptend.ldityun.com/api/v1/voice/qwen")
        var items = [
            URLQueryItem(name: "token", value: token),
            URLQueryItem(name: "member_id", value: memberId),
            URLQueryItem(name: "lang", value: language),
        ]
        if let conversationId, !conversationId.isEmpty {
            items.append(URLQueryItem(name: "conversation_id", value: conversationId))
        }
        components?.queryItems = items
        return components?.url
    }

    private func waitForOpen(timeout: TimeInterval) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if case .failed = state { return false }
            if let socket, socket.state == .running {
                // URLSessionWebSocketTask 没有 open 回调；靠 sendPing 探活
                var alive = true
                let semaphore = DispatchSemaphore(value: 0)
                socket.sendPing { error in
                    alive = error == nil
                    semaphore.signal()
                }
                _ = semaphore.wait(timeout: .now() + 1.5)
                if alive { return true }
            }
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
        return false
    }

    // MARK: - 下行

    private func receiveLoop() {
        guard let socket else { return }
        socket.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let message):
                switch message {
                case .string(let text):
                    Task { @MainActor in self.handle(event: text) }
                case .data(let data):
                    if let text = String(data: data, encoding: .utf8) {
                        Task { @MainActor in self.handle(event: text) }
                    }
                @unknown default:
                    break
                }
                Task { @MainActor in self.receiveLoop() }
            case .failure:
                Task { @MainActor in
                    self.state = .idle
                    self.statusText = "连接已结束"
                }
            }
        }
    }

    private func handle(event text: String) {
        guard let data = text.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = object["type"] as? String else { return }

        switch type {
        case "status":
            statusText = object["text"] as? String ?? ""
            if !playing { state = .thinking }
        case "asr":
            let delta = object["text"] as? String ?? ""
            if object["append"] as? Bool == true {
                transcript += delta
            } else {
                transcript = delta
            }
            state = .thinking
        case "reply":
            let delta = object["text"] as? String ?? ""
            if object["append"] as? Bool == true {
                replyText += delta
            } else {
                replyText = delta
            }
        case "audio_start":
            outputRate = (object["rate"] as? Double) ?? 24000
            pcmBuffer.removeAll()
        case "audio_chunk":
            guard let base64 = object["data"] as? String,
                  let chunk = Data(base64Encoded: base64) else { return }
            pcmBuffer.append(chunk)
        case "audio_end":
            flushPcm()
        case "end":
            statusText = object["text"] as? String ?? ""
        case "closed":
            state = .idle
        case "error":
            state = .failed(object["text"] as? String ?? "Qwen 语音暂时不可用")
        default:
            break
        }
    }

    // MARK: - 音频输出

    /// 把本轮 PCM 包成 WAV 头再播（AVAudioPlayer 需要容器）。
    private func flushPcm() {
        guard !pcmBuffer.isEmpty else { return }
        let pcm = pcmBuffer
        pcmBuffer = Data()
        guard let wav = Self.wrapWav(pcm: pcm, sampleRate: outputRate) else { return }
        audioQueue.append(wav)
        playNextIfNeeded()
    }

    private func playNextIfNeeded() {
        guard !playing, !audioQueue.isEmpty else { return }
        playing = true
        let wav = audioQueue.removeFirst()
        do {
            let player = try AVAudioPlayer(data: wav)
            self.player = player
            player.play()
            state = .speaking
            // 播完再取下一段；用轮询避免 delegate 生命周期问题
            Task { @MainActor in
                while player.isPlaying {
                    try? await Task.sleep(nanoseconds: 120_000_000)
                }
                self.playing = false
                self.player = nil
                if self.audioQueue.isEmpty {
                    self.state = .listening
                } else {
                    self.playNextIfNeeded()
                }
            }
        } catch {
            playing = false
            player = nil
        }
    }

    private static func wrapWav(pcm: Data, sampleRate: Double) -> Data? {
        let channels: UInt16 = 1
        let bits: UInt16 = 16
        let byteRate = UInt32(sampleRate) * UInt32(channels) * UInt32(bits / 8)
        let blockAlign = channels * (bits / 8)
        var header = Data()
        header.append(contentsOf: Array("RIFF".utf8))
        var chunkSize = UInt32(36 + pcm.count).littleEndian
        header.append(Data(bytes: &chunkSize, count: 4))
        header.append(contentsOf: Array("WAVEfmt ".utf8))
        var subchunk1: UInt32 = 16
        header.append(Data(bytes: &subchunk1, count: 4))
        var audioFormat: UInt16 = 1
        header.append(Data(bytes: &audioFormat, count: 2))
        var channelsLE = channels
        header.append(Data(bytes: &channelsLE, count: 2))
        var rate = UInt32(sampleRate)
        header.append(Data(bytes: &rate, count: 4))
        var byteRateLE = byteRate
        header.append(Data(bytes: &byteRateLE, count: 4))
        var blockAlignLE = blockAlign
        header.append(Data(bytes: &blockAlignLE, count: 2))
        var bitsLE = bits
        header.append(Data(bytes: &bitsLE, count: 2))
        header.append(contentsOf: Array("data".utf8))
        var dataSize = UInt32(pcm.count).littleEndian
        header.append(Data(bytes: &dataSize, count: 4))
        return header + pcm
    }

    // MARK: - 音频输入

    private func startAudio() async throws {
        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.playAndRecord, mode: .voiceChat,
                                     options: [.allowBluetooth, .defaultToSpeaker])
        try audioSession.setActive(true)

        let input = engine.inputNode
        let format = input.inputFormat(forBus: 0)
        sourceFormat = format
        guard let target = Self.targetFormat else { return }
        converter = AVAudioConverter(from: format, to: target)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self else { return }
            guard let data = self.convert(buffer) else { return }
            Task { @MainActor in
                self.sendAudio(data)
            }
        }
        micTapInstalled = true
        engine.prepare()
        try engine.start()
    }

    private func stopAudio() async {
        if micTapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            micTapInstalled = false
        }
        if engine.isRunning { engine.stop() }
        try? AVAudioSession.sharedInstance()
            .setActive(false, options: .notifyOthersOnDeactivation)
        player?.stop()
        player = nil
        audioQueue.removeAll()
        pcmBuffer.removeAll()
        playing = false
    }

    private func sendAudio(_ data: Data) {
        guard let socket, case .listening = stateOrSpeaking() else { return }
        socket.send(.data(data)) { _ in }
    }

    /// 说话中也继续上行（Qwen 双工打断依赖持续音频）。
    private func stateOrSpeaking() -> State {
        switch state {
        case .listening, .speaking, .thinking:
            return .listening
        default:
            return state
        }
    }

    private func convert(_ buffer: AVAudioPCMBuffer) -> Data? {
        guard let converter, let target = Self.targetFormat else { return nil }
        let ratio = target.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
        guard let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else {
            return nil
        }
        var error: NSError?
        var provided = false
        converter.convert(to: output, error: &error) { _, status in
            if provided {
                status.pointee = .noDataNow
                return nil
            }
            provided = true
            status.pointee = .haveData
            return buffer
        }
        if error != nil { return nil }
        guard let channel = output.int16ChannelData?[0] else { return nil }
        return Data(bytes: channel, count: Int(output.frameLength) * 2)
    }
}
