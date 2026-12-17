import AVFoundation
import Foundation

/// 16k/16bit/mono PCM 转换器。只会在音频线程使用一次实例。
final class AudioDownsampler {
    static let targetFormat = AVAudioFormat(
        commonFormat: .pcmFormatInt16,
        sampleRate: 16_000,
        channels: 1,
        interleaved: true
    )!

    private var converter: AVAudioConverter?
    private var sourceFormat: AVAudioFormat?

    func prepare(source: AVAudioFormat) {
        sourceFormat = source
        converter = AVAudioConverter(from: source, to: Self.targetFormat)
    }

    func convert(_ buffer: AVAudioPCMBuffer) -> Data? {
        guard let converter else { return nil }
        let ratio = Self.targetFormat.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
        guard let output = AVAudioPCMBuffer(pcmFormat: Self.targetFormat, frameCapacity: capacity) else {
            return nil
        }
        var supplied = false
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, outStatus in
            if supplied {
                outStatus.pointee = .noDataNow
                return nil
            }
            supplied = true
            outStatus.pointee = .haveData
            return buffer
        }
        guard status != .error, output.frameLength > 0, let channel = output.int16ChannelData?[0] else {
            return nil
        }
        let byteCount = Int(output.frameLength) * MemoryLayout<Int16>.size
        return Data(bytes: channel, count: byteCount)
    }

    /// 归一化 RMS（0…1），用于本地打断判定。
    static func rms(_ buffer: AVAudioPCMBuffer) -> Float {
        let frames = Int(buffer.frameLength)
        guard frames > 0 else { return 0 }
        var sum: Float = 0
        if let channel = buffer.floatChannelData?[0] {
            for index in 0..<frames {
                let value = channel[index]
                sum += value * value
            }
            return sqrt(sum / Float(frames))
        }
        if let channel = buffer.int16ChannelData?[0] {
            for index in 0..<frames {
                let value = Float(channel[index]) / 32_768
                sum += value * value
            }
            return sqrt(sum / Float(frames))
        }
        return 0
    }
}

/// `/api/v1/voice/realtime` 的 iOS 客户端，事件契约见 docs/voice-realtime-protocol.md。
@MainActor
final class RealtimeVoiceClient: NSObject, ObservableObject {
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
    @Published private(set) var partialText = ""
    @Published private(set) var replyText = ""
    @Published private(set) var statusText = ""

    private let engine = AVAudioEngine()
    private let downsampler = AudioDownsampler()
    private var socket: URLSessionWebSocketTask?
    private var receiveTask: Task<Void, Never>?
    private var player: AVAudioPlayer?
    private var queue: [Data] = []
    private var isSpeaking = false
    private var graceUntil = Date.distantPast

    private let bargeInLevel: Float = 0.09
    private let bargeInGrace: TimeInterval = 1.2

    // MARK: - 生命周期

    func start(token: String, memberId: String, language: String = "zh-CN",
               conversationId: String? = nil) {
        guard state == .idle || isFailed else { return }
        state = .connecting
        guard let url = Self.makeURL(token: token, memberId: memberId, language: language,
                                     conversationId: conversationId) else {
            state = .failed("连接地址无效")
            return
        }
        configureAudioSession()
        socket = URLSession.shared.webSocketTask(with: url)
        socket?.resume()
        listen()
        startCapture()
    }

    func stop() {
        receiveTask?.cancel()
        receiveTask = nil
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        engine.inputNode.removeTap(onBus: 0)
        if engine.isRunning { engine.stop() }
        player?.stop()
        player = nil
        queue.removeAll()
        isSpeaking = false
        graceUntil = .distantPast
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        state = .idle
    }

    /// 用户插话：立刻停播并让服务端放弃本轮回答。
    func interrupt() {
        sendControl(["type": "interrupt"])
        player?.stop()
        player = nil
        queue.removeAll()
        isSpeaking = false
        graceUntil = .distantPast
        state = .listening
    }

    func sendEndPhrase() { sendControl(["type": "stop"]) }

    var isFailed: Bool {
        if case .failed = state { return true }
        return false
    }

    // MARK: - 连接

    private static func makeURL(token: String, memberId: String, language: String,
                                conversationId: String?) -> URL? {
        var components = URLComponents(string: "wss://deeptend.ldityun.com/api/v1/voice/realtime")
        var items = [
            URLQueryItem(name: "token", value: token),
            URLQueryItem(name: "member_id", value: memberId),
            URLQueryItem(name: "lang", value: language)
        ]
        if let conversationId, !conversationId.isEmpty {
            items.append(URLQueryItem(name: "conversation_id", value: conversationId))
        }
        components?.queryItems = items
        return components?.url
    }

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .voiceChat,
                                    options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true, options: [])
        } catch {
            statusText = "音频会话失败：\(error.localizedDescription)"
        }
    }

    private func listen() {
        receiveTask = Task { [weak self] in
            while let socket = self?.socket, !Task.isCancelled {
                do {
                    let message = try await socket.receive()
                    switch message {
                    case .string(let text):
                        self?.handle(event: text)
                    case .data:
                        break
                    @unknown default:
                        break
                    }
                } catch {
                    self?.fail("连接已断开，请重新开始语音")
                    break
                }
            }
        }
    }

    private func startCapture() {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0 else {
            state = .failed("没有可用的麦克风")
            return
        }
        downsampler.prepare(source: format)
        let downsampler = self.downsampler
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            let payload = downsampler.convert(buffer)
            let level = AudioDownsampler.rms(buffer)
            Task { @MainActor in
                self?.onCaptured(payload: payload, level: level)
            }
        }
        engine.prepare()
        do {
            try engine.start()
            state = .listening
            statusText = "我在听"
        } catch {
            state = .failed("麦克风启动失败：\(error.localizedDescription)")
        }
    }

    private func onCaptured(payload: Data?, level: Float) {
        if isSpeaking, level > bargeInLevel, Date() >= graceUntil {
            interrupt()
            return
        }
        guard let payload, !payload.isEmpty else { return }
        socket?.send(.data(payload)) { _ in }
    }

    // MARK: - 事件

    private func handle(event text: String) {
        guard let data = text.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = object["type"] as? String else { return }

        switch type {
        case "status":
            let value = object["text"] as? String ?? ""
            statusText = value
            if isSpeaking == false { state = .thinking }

        case "partial":
            partialText = object["text"] as? String ?? ""

        case "asr":
            transcript = object["text"] as? String ?? ""
            partialText = ""
            state = .thinking

        case "reply":
            let sentence = object["text"] as? String ?? ""
            if object["append"] as? Bool == true {
                replyText += sentence
            } else {
                replyText = sentence
            }

        case "audio":
            if let base64 = object["data"] as? String, let audio = Data(base64Encoded: base64) {
                queue.append(audio)
                playNextIfNeeded()
            }

        case "end":
            statusText = object["text"] as? String ?? ""

        case "closed":
            stop()

        case "error":
            fail(object["text"] as? String ?? "实时语音服务暂时不可用")

        default:
            break
        }
    }

    // MARK: - 播放

    private func playNextIfNeeded() {
        guard !isSpeaking, !queue.isEmpty else { return }
        let audio = queue.removeFirst()
        guard let player = try? AVAudioPlayer(data: audio) else {
            playNextIfNeeded()
            return
        }
        player.delegate = self
        player.prepareToPlay()
        self.player = player
        isSpeaking = true
        state = .speaking
        graceUntil = Date().addingTimeInterval(bargeInGrace)
        player.play()
    }

    private func playbackFinished() {
        player = nil
        isSpeaking = false
        state = queue.isEmpty ? .listening : .speaking
        playNextIfNeeded()
    }

    private func sendControl(_ payload: [String: String]) {
        guard let socket,
              let data = try? JSONSerialization.data(withJSONObject: payload),
              let text = String(data: data, encoding: .utf8) else { return }
        socket.send(.string(text)) { _ in }
    }

    private func fail(_ message: String) {
        stop()
        state = .failed(message)
        statusText = message
    }
}

extension RealtimeVoiceClient: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.playbackFinished()
        }
    }
}
