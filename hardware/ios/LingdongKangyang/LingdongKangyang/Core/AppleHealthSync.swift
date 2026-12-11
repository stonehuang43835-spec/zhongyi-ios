import Foundation

/// 把 Apple 健康（Apple Watch / 健康 App）数据同步到后端健康档案。
@MainActor
final class AppleHealthSync: ObservableObject {
    static let shared = AppleHealthSync()

    @Published private(set) var busy = false
    @Published private(set) var statusText = ""

    private init() {}

    func sync() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }

        let health = HealthKitService.shared
        if !health.authorized {
            await health.requestAuthorization()
        }
        guard health.authorized else {
            statusText = health.lastError ?? "未授权 Apple 健康"
            return
        }

        let metrics = await health.exportMetrics()
        guard !metrics.isEmpty else {
            statusText = "Apple 健康里暂时没有可同步的数据"
            return
        }

        let device = WearableDevice(id: "apple_health", name: "Apple Watch / 健康 App", profileId: "apple_health")
        let snapshot = WearableSnapshot(
            battery: nil, steps: nil, heartRate: nil, bloodPressure: nil, spo2: nil,
            sleepHours: nil, hrv: nil, stress: nil, temperature: nil,
            activeEnergy: nil, distance: nil, metrics: metrics, measuredAt: Date()
        )
        do {
            let count = try await WearableSyncService.shared.upload(snapshot: snapshot, device: device)
            statusText = "已同步 \(count) 项 Apple 健康数据到健康档案"
        } catch {
            statusText = "同步失败：\(error.localizedDescription)"
        }
    }
}
