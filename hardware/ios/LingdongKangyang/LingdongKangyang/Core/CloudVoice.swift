import AVFoundation
import Foundation

/// iOS 云端音色播放与常用语离线缓存。
/// 账号音色由 `/api/v1/voice/robot` 管理，TTS 音频来自 `/api/v1/voice/tts`。
/// Windows 无 Xcode，未编译验证。
@MainActor
final class CloudVoice {
    static let shared = CloudVoice()

    private var player: AVAudioPlayer?
    private(set) var voiceId = "101002"
    private(set) var offlinePreferred = UserDefaults.standard.bool(forKey: "voice_robot.offline_preferred")

    private init() {}

    func setVoiceId(_ id: String) {
        voiceId = id
        UserDefaults.standard.set(id, forKey: "voice_robot.voice_id")
    }

    func setOfflinePreferred(_ value: Bool) {
        offlinePreferred = value
        UserDefaults.standard.set(value, forKey: "voice_robot.offline_preferred")
    }

    func stop() {
        player?.stop()
        player = nil
    }

    func hasCached(_ text: String) -> Bool {
        FileManager.default.fileExists(atPath: cacheURL(for: text).path)
    }

    func cachedCount(_ prompts: [String]) -> Int {
        prompts.filter { hasCached($0) }.count
    }

    /// 返回 false 表示云端不可用，调用方应回退 AVSpeechSynthesizer。
    func speak(_ text: String, language: String, token: String, languageCode: String) async -> Bool {
        guard language.hasPrefix("zh") else { return false }
        guard let data = await audioData(text, token: token, language: languageCode) else { return false }
        return play(data)
    }

    func preview(_ data: Data) -> Bool {
        play(data)
    }

    func playCached(_ text: String) -> Bool {
        guard let data = try? Data(contentsOf: cacheURL(for: text)), data.count > 512 else {
            return false
        }
        return play(data)
    }

    func downloadPack(_ prompts: [String], token: String, language: String,
                      progress: @escaping (Int, Int) -> Void) async -> Int {
        var done = 0
        for text in prompts {
            if await audioData(text, token: token, language: language) != nil {
                done += 1
            }
            progress(done, prompts.count)
        }
        return done
    }

    static func packPrompts() -> [String] {
        [
            "早上好，我是小安。今天也要记得按时吃药。",
            "该测血压了，请静坐五分钟后测量。",
            "该测血氧了，请保持手指温暖、安静呼吸。",
            "该起身活动一下了，走几步、伸伸腰。",
            "今天的水喝得有点少，记得少量多次补水。",
            "如果出现胸痛、呼吸困难或意识异常，请立即拨打 120。",
            "如果您感到不适，请先坐下休息，并联系家人。",
            "今天的康养记录已保存，坚持下去会更好。"
        ]
    }

    private func audioData(_ text: String, token: String, language: String) async -> Data? {
        let url = cacheURL(for: text)
        if let data = try? Data(contentsOf: url), data.count > 512 {
            return data
        }
        if offlinePreferred { return nil }
        do {
            let data = try await APIClient.raw(
                "/api/v1/voice/tts",
                method: "POST",
                body: ["text": text, "speed": 0.95],
                token: token,
                language: language
            )
            guard data.count > 512 else { return nil }
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                     withIntermediateDirectories: true)
            try? data.write(to: url, options: .atomic)
            return data
        } catch {
            return nil
        }
    }

    private func play(_ data: Data) -> Bool {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true, options: [])
            player?.stop()
            player = try AVAudioPlayer(data: data)
            player?.prepareToPlay()
            player?.play()
            return true
        } catch {
            return false
        }
    }

    private func cacheURL(for text: String) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("cloud_voice", isDirectory: true)
        let key = "\(voiceId)_\(Self.hash(text))"
        return base.appendingPathComponent("\(key).mp3")
    }

    private static func hash(_ text: String) -> String {
        var value = 5381
        for scalar in text.unicodeScalars {
            value = ((value << 5) &+ value &+ Int(scalar.value)) | 0
        }
        return String(abs(value), radix: 16)
    }
}
