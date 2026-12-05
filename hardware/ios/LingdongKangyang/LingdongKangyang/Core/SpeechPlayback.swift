import AVFoundation
import Foundation

/// iOS 系统 TTS 回退：云端音色不可用/离线缓存未命中时使用。
@MainActor
final class SpeechPlayback {
    static let shared = SpeechPlayback()
    private let synthesizer = AVSpeechSynthesizer()

    private init() {}

    func speak(_ text: String, language: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: mapLanguage(language))
        utterance.rate = 0.48
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
    }

    private func mapLanguage(_ language: String) -> String {
        if language.hasPrefix("zh") { return "zh-CN" }
        if language.hasPrefix("en") { return "en-US" }
        if language.hasPrefix("th") { return "th-TH" }
        if language.hasPrefix("vi") { return "vi-VN" }
        if language.hasPrefix("id") { return "id-ID" }
        if language.hasPrefix("ms") { return "ms-MY" }
        if language.hasPrefix("fil") { return "fil-PH" }
        if language.hasPrefix("km") { return "km-KH" }
        if language.hasPrefix("lo") { return "lo-LA" }
        if language.hasPrefix("my") { return "my-MM" }
        return "zh-CN"
    }
}
