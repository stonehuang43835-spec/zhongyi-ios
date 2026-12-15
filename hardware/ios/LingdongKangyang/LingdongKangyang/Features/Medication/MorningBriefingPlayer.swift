import Foundation
// 2026-12-15（CI 修复）：本文件用了 UNMutableNotificationContent /
// UNNotificationRequest / UNUserNotificationCenter，但缺这个 import，
// CI 报 5 个 cannot find ... in scope。
import UserNotifications
import AVFoundation

/// 晨间播报（2026-12-15 用户需求，与 Android `MorningBriefingPlayer` / 鸿蒙同口径）。
///
/// 流程：调后端 `/api/v1/morning-reminder/briefing` → 按每项通道播报
/// （语音走 AVSpeechSynthesizer，文字走本地通知）→ 回报已播（后端去重）。
///
/// ESP 优先：先调 `/morning-reminder/esp-push`；后端当前返回 `delivered=false`
/// （小智网关没有服务端实时推送通道），此时**回落手机播报**，保证用户听得到。
///
/// ⚠️ 环境说明：Windows 无 Xcode，本文件仅为**静态实现**，需 CI 编译验证。
@MainActor
final class MorningBriefingPlayer {

    static let shared = MorningBriefingPlayer()

    private let synthesizer = AVSpeechSynthesizer()
    private var playing = false

    private init() {}

    /// 播报入口：由起床检测或首检完成后调用。
    func play(session: SessionStore) async {
        if playing { return }
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        playing = true
        defer { playing = false }

        do {
            let payload = try await APIClient.payload(
                "/api/v1/morning-reminder/briefing?member_id=\(memberId)",
                token: session.token, language: session.language)
            guard let dict = payload as? [String: Any],
                  let items = dict["items"] as? [[String: Any]] else { return }

            var voiceLines: [String] = []
            for item in items {
                let text = (item["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if text.isEmpty { continue }
                let key = item["key"] as? String ?? ""
                let channel = item["channel"] as? String ?? "voice"
                if channel == "text" {
                    await postNotification(title: item["label"] as? String ?? "晨间提醒", body: text)
                    await markPlayed(memberId: memberId, itemKey: key, session: session)
                } else {
                    let delivered = await pushToEsp(memberId: memberId, text: text, session: session)
                    if delivered {
                        await markPlayed(memberId: memberId, itemKey: key, session: session)
                    } else {
                        // ESP 没收到 → 手机播（串行，读完再下一项）
                        await speak(text)
                        await markPlayed(memberId: memberId, itemKey: key, session: session)
                    }
                }
                voiceLines.append(text)
            }
        } catch {
            // 静默失败：播报是增强项，不打断用户
            print("[MorningBriefing] failed: \(error)")
        }
    }

    /// 试推 ESP；返回后端是否确认已送达。
    private func pushToEsp(memberId: String, text: String, session: SessionStore) async -> Bool {
        do {
            let payload = try await APIClient.payload(
                "/api/v1/morning-reminder/esp-push", method: "POST",
                body: ["member_id": memberId, "text": text],
                token: session.token, language: session.language)
            let dict = payload as? [String: Any] ?? [:]
            return (dict["delivered"] as? Bool) ?? false
        } catch {
            return false
        }
    }

    /// 手机上朗读一段，读完返回。
    private func speak(_ text: String) async {
        await withCheckedContinuation { continuation in
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
            utterance.rate = AVSpeechUtteranceDefaultSpeechRate
            // 用 delegate 等真正读完，避免抢读；简化为按长度等待兜底
            synthesizer.speak(utterance)
            let waitMs = min(20000, max(3000, text.count * 220))
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(waitMs)) {
                continuation.resume()
            }
        }
    }

    /// 文字提醒落本地通知。
    private func postNotification(title: String, body: String) async {
        let content = UNMutableNotificationContent()
        content.title = title.isEmpty ? "晨间提醒" : title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "morning_briefing_\(Int(Date().timeIntervalSince1970))",
            content: content, trigger: nil)
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            print("[MorningBriefing] notification failed: \(error)")
        }
    }

    private func markPlayed(memberId: String, itemKey: String, session: SessionStore) async {
        guard !itemKey.isEmpty else { return }
        _ = try? await APIClient.payload(
            "/api/v1/morning-reminder/played", method: "POST",
            body: ["member_id": memberId, "item_key": itemKey],
            token: session.token, language: session.language)
    }

    /// App 回到前台时调用：判定起床并播报（iOS 无后台常驻计步，采用前台触发）。
    func checkMorningWakeIfNeeded(session: SessionStore) async {
        guard MorningWakeDetector.inMorningWindow() else { return }
        guard !MorningWakeDetector.alreadyGreetedToday() else { return }
        let steps = await MorningWakeDetector.todayStepsFromHealthKit()
        if steps < 0 { return }   // HealthKit 不可用
        guard MorningWakeDetector.checkAndDetect(todaySteps: steps) else { return }
        MorningWakeDetector.markGreetedToday()
        await play(session: session)
    }
}
