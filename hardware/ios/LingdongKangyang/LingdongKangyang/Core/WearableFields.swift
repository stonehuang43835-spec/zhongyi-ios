import Foundation

/// 后端 /wearables/summary 的字段是 `latest_text / latest / latest_at`；
/// /wearables/metrics 的字段是 `value_text / value / start_at`。
/// 统一在这里适配，避免 iOS 各页面各读一套导致首页 `--`。
extension [String: Any] {
    var wearableLatestText: String? {
        if let text = str("latest_text"), !text.isEmpty { return text }
        if let text = str("value_text"), !text.isEmpty { return text }
        if let value = num("latest") { return Self.wearableNumberText(value) }
        if let value = num("value") { return Self.wearableNumberText(value) }
        if let value = num("value_num") { return Self.wearableNumberText(value) }
        return nil
    }

    var wearableLatestValue: Double? {
        num("latest") ?? num("value") ?? num("value_num")
    }

    var wearableLatestAt: String? {
        str("latest_at") ?? str("start_at") ?? str("measured_at")
            ?? str("recorded_at") ?? str("at")
    }

    var wearableMetricType: String? {
        str("metric_type") ?? str("type")
    }

    private static func wearableNumberText(_ value: Double) -> String {
        if value == value.rounded() { return String(Int(value)) }
        return String(format: "%.1f", value)
    }
}
