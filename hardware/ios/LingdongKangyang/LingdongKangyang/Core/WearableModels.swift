import Foundation

/// 一条可上报到后端的穿戴指标（与 `/api/v1/devices/{id}/sync` 契约一致）。
struct WearableMetric {
    let type: String
    let value: Double?
    let valueText: String?
    let unit: String
    let startAt: Date

    var body: [String: Any] {
        var dict: [String: Any] = [
            "type": type,
            "unit": unit,
            "start_at": ISO8601DateFormatter().string(from: startAt),
        ]
        if let value { dict["value"] = value }
        if let valueText, !valueText.isEmpty { dict["value_text"] = valueText }
        return dict
    }
}

/// 一次完整读取的结果：既有给页面展示的摘要，也有上报后端的指标数组。
struct WearableSnapshot {
    let battery: Int?
    let steps: Int?
    let heartRate: Int?
    let bloodPressure: String?
    let spo2: Int?
    let sleepHours: Double?
    let hrv: Double?
    let stress: Int?
    let temperature: Double?
    let activeEnergy: Double?
    let distance: Double?
    let metrics: [WearableMetric]
    let measuredAt: Date
}
