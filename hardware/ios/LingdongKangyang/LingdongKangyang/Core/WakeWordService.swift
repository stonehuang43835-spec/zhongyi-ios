import AVFoundation
import Foundation
import Speech
import UIKit
import UserNotifications

/// iOS 后台唤醒词：AVAudioEngine 持续拾音 + SFSpeechRecognizer 本地识别。
/// 需要 UIBackgroundModes=audio、NSMicrophoneUsageDescription、NSSpeechRecognitionUsageDescription。
/// Windows 无 Xcode，未编译验证。
@MainActor
final class WakeWordService: NSObject, ObservableObject {
    static let shared = WakeWordService()
    static let triggeredNotification = Notification.Name("ld.wakeWord.triggered")

    private static let enabledKey = "wake_phrases.enabled"
    private static let phraseKey = "wake_phrases.phrase"

    @Published private(set) var isRunning = false
    @Published private(set) var statusText = "未开启"
    @Published var enabled: Bool {
        didSet {
            UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
            if enabled { startIfPossible() } else { stop() }
        }
    }
    @Published var phrase: String {
        didSet { UserDefaults.standard.set(phrase, forKey: Self.phraseKey) }
    }

    private let engine = AVAudioEngine()
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var restartWork: DispatchWorkItem?
    private var cooldownUntil = Date.distantPast
    private var paused = false
    private var permissionRequested = false
    private var pendingWake = false

    private override init() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: Self.enabledKey) == nil {
            defaults.set(true, forKey: Self.enabledKey)
        }
        enabled = defaults.bool(forKey: Self.enabledKey)
        phrase = defaults.string(forKey: Self.phraseKey) ?? "小安"
        super.init()
        NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.pendingWake {
                    self.pendingWake = false
                    NotificationCenter.default.post(name: Self.triggeredNotification, object: nil)
                } else if self.enabled && !self.paused && !self.isRunning,
                          // 演示/截图模式不要在回前台时尝试启动（会触发权限申请弹窗）
                          !DemoMode.isEnabled {
                    self.startIfPossible()
                }
            }
        }
    }

    var permissionGranted: Bool {
        SFSpeechRecognizer.authorizationStatus() == .authorized &&
            AVAudioSession.sharedInstance().recordPermission == .granted
    }

    func requestPermissions(completion: ((Bool) -> Void)? = nil) {
        // 2026-12-14 截图核验：演示/截图模式下**绝不能**申请语音权限。
        // 原因是 iOS 首次申请 SpeechRecognition 会弹「数据将发送给 Apple」确认框，
        // 该框属于系统级确认、`simctl privacy grant` 与 AppleScript 都无法绕过，
        // 会把整页截图遮住（实测遮挡了 coachescalations / medication 等多页）。
        // 截图只需布局证据，不需要真的监听唤醒词，因此直接跳过并回调 false。
        guard !DemoMode.isEnabled else {
            completion?(false)
            return
        }
        permissionRequested = true
        SFSpeechRecognizer.requestAuthorization { speechStatus in
            AVAudioSession.sharedInstance().requestRecordPermission { mic in
                DispatchQueue.main.async {
                    let ok = speechStatus == .authorized && mic
                    self.statusText = ok ? "已授权，准备监听" : "需要麦克风与语音识别权限"
                    completion?(ok)
                    if ok, self.enabled { self.startIfPossible() }
                }
            }
        }
    }

    func startIfPossible() {
        // 演示/截图模式不启动唤醒：避免权限弹窗污染截图，也避免 CI 里反复申请权限。
        guard !DemoMode.isEnabled else { return }
        guard enabled, !paused else { return }
        guard permissionGranted else {
            requestPermissions()
            return
        }
        guard !isRunning else { return }
        guard Date() >= cooldownUntil else {
            scheduleRestart(after: 1.5)
            return
        }
        startRecognition()
    }

    func pause() {
        paused = true
        stopRecognition()
        statusText = "实时语音中，暂停唤醒"
    }

    func resumeIfEnabled() {
        paused = false
        if enabled { startIfPossible() }
    }

    func stop() {
        restartWork?.cancel()
        restartWork = nil
        paused = false
        stopRecognition()
        statusText = "未开启"
    }

    private func startRecognition() {
        stopRecognition()
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement,
                                    options: [.mixWithOthers, .allowBluetooth, .defaultToSpeaker])
            try session.setActive(true, options: [])
        } catch {
            statusText = "音频会话失败：\(error.localizedDescription)"
            scheduleRestart(after: 3)
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        if recognizer?.supportsOnDeviceRecognition == true {
            request.requiresOnDeviceRecognition = true
        }
        self.request = request

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            statusText = "麦克风启动失败：\(error.localizedDescription)"
            stopRecognition()
            scheduleRestart(after: 3)
            return
        }

        isRunning = true
        statusText = "后台监听中：\(phrase)"
        task = recognizer?.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }
                if let result {
                    let text = result.bestTranscription.formattedString
                    if self.matches(text) {
                        self.handleWake()
                        return
                    }
                }
                if error != nil || result?.isFinal == true {
                    self.stopRecognition()
                    self.scheduleRestart(after: 1.2)
                }
            }
        }
    }

    private func matches(_ text: String) -> Bool {
        let normalized = text.replacingOccurrences(of: " ", with: "")
        let target = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        if !target.isEmpty, normalized.contains(target) { return true }
        return normalized.contains("小安")
    }

    private func handleWake() {
        stopRecognition()
        statusText = "已唤醒"
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        if UIApplication.shared.applicationState == .active {
            NotificationCenter.default.post(name: Self.triggeredNotification, object: nil)
        } else {
            pendingWake = true
            notifyBackgroundWake()
        }
        // 语音弹层会占用麦克风；关闭后由 resumeIfEnabled 恢复。
        scheduleRestart(after: 8)
    }

    private func notifyBackgroundWake() {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "小安在叫你"
            content.body = "点此打开灵动康养云继续说话"
            content.sound = .default
            content.userInfo = ["dshPage": "realtimeVoice"]
            let request = UNNotificationRequest(identifier: "ld.wakeword.\(UUID().uuidString)",
                                                content: content, trigger: nil)
            center.add(request)
        }
    }

    private func stopRecognition() {
        task?.cancel()
        task = nil
        request?.endAudio()
        request = nil
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        isRunning = false
    }

    private func scheduleRestart(after seconds: TimeInterval) {
        restartWork?.cancel()
        guard enabled, !paused else { return }
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in self?.startIfPossible() }
        }
        restartWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }
}
