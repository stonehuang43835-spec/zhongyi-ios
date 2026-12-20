import Foundation

/// iOS 穿戴设备本地快照表（2026-12-20）。
///
/// 与 Android LocalDataDb、Harmony WearableLocalDb 同语义：
/// - 2 分钟上传/刷新节奏之外，按 10 分钟窗口保存完整快照；
/// - 按 member + 设备维度隔离，切换设备不会读到其它 MAC 的行；
/// - 每条快照包含 summary 字段、battery、metrics 完整数组；
/// - 存储使用 UserDefaults 的 Codable 行（不引入新的 SQLite 依赖）。
@MainActor
final class WearableLocalDb {
    static let shared = WearableLocalDb()

    private struct Row: Codable {
        let at: TimeInterval
        let data: String
    }

    private let defaults = UserDefaults.standard
    private let throttle: TimeInterval = 10 * 60
    private let maxRows = 12

    private init() {}

    private func key(memberId: String, deviceId: String) -> String {
        let cleanDevice = deviceId.lowercased().replacingOccurrences(of: ":", with: "")
        return "wearable_local_db_\(memberId)_\(cleanDevice)"
    }

    /// 达到 10 分钟窗口才落本地表；返回是否真正写入。
    @discardableResult
    func saveIfDue(memberId: String, deviceId: String, snapshot: WearableSnapshot, now: Date = Date()) -> Bool {
        guard !memberId.isEmpty, !deviceId.isEmpty else { return false }

        var payload: [String: Any] = [
            "measured_at": ISO8601DateFormatter().string(from: snapshot.measuredAt),
            "metrics": snapshot.metrics.map { $0.body },
        ]
        if let battery = snapshot.battery { payload["battery"] = battery }
        if let steps = snapshot.steps { payload["steps"] = steps }
        if let heartRate = snapshot.heartRate { payload["heart_rate"] = heartRate }
        if let bloodPressure = snapshot.bloodPressure { payload["blood_pressure"] = bloodPressure }
        if let spo2 = snapshot.spo2 { payload["spo2"] = spo2 }
        if let sleepHours = snapshot.sleepHours { payload["sleep_hours"] = sleepHours }
        if let hrv = snapshot.hrv { payload["hrv"] = hrv }
        if let stress = snapshot.stress { payload["stress"] = stress }
        if let temperature = snapshot.temperature { payload["temperature"] = temperature }
        if let activeEnergy = snapshot.activeEnergy { payload["active_energy"] = activeEnergy }
        if let distance = snapshot.distance { payload["distance"] = distance }

        guard let payloadData = try? JSONSerialization.data(withJSONObject: payload),
              let payloadString = String(data: payloadData, encoding: .utf8) else { return false }

        let k = key(memberId: memberId, deviceId: deviceId)
        var rows: [Row] = []
        if let raw = defaults.data(forKey: k),
           let decoded = try? JSONDecoder().decode([Row].self, from: raw) {
            rows = decoded
        }
        if let last = rows.last, now.timeIntervalSince1970 - last.at < throttle {
            return false
        }
        rows.append(Row(at: now.timeIntervalSince1970, data: payloadString))
        if rows.count > maxRows {
            rows = Array(rows.suffix(maxRows))
        }
        guard let encoded = try? JSONEncoder().encode(rows) else { return false }
        defaults.set(encoded, forKey: k)
        return true
    }

    /// 读取该 member + 设备最新的一条本地快照（无则 nil）。
    func latest(memberId: String, deviceId: String) -> [String: Any]? {
        let k = key(memberId: memberId, deviceId: deviceId)
        guard let raw = defaults.data(forKey: k),
              let rows = try? JSONDecoder().decode([Row].self, from: raw),
              let last = rows.last,
              let data = last.data.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return obj
    }
}
