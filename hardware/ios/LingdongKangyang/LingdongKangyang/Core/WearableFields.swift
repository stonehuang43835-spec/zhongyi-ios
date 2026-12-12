import Foundation

/// 后端 /wearables/summary 的字段是 `latest_text / latest / latest_at`；
/// /wearables/metrics 的字段是 `value_text / value / start_at`。
/// 统一在这里适配，避免 iOS 各页面各读一套导致首页 `--`。
extension [String: Any] {
    /// 后端算好的展示文本（2026-12-12，六端口径统一）。
    ///
    /// 累计型指标（steps/active_energy/distance）的 `latest` 只是**最后一次增量**
    /// （常见 14 步）；直接展示会与 Android/语音差几个数量级
    /// （真机事故：Web 14 步 vs 语音 36644 步）。后端在 summary 里给出
    /// `display_text`（已含单位、已口语化）和 `display_label`（"7天合计"…），
    /// 客户端只负责渲染，不再自己判断该取哪个字段。
    var wearableDisplayText: String? {
        if let text = str("display_text"), !text.isEmpty { return text }
        // 兼容旧后端：累计型必须用 total，绝不回退到 latest。
        let kind = str("display_kind")
        if kind == "sum" || num("total") != nil {
            if let total = num("total") { return Self.wearableNumberText(total) }
        }
        return nil
    }

    /// 该值代表什么（"7天合计"/"今日合计"/"今日睡眠"/"最近一次"）；后端没给返回 nil。
    var wearableDisplayLabel: String? {
        if let label = str("display_label"), !label.isEmpty { return label }
        return nil
    }

    var wearableLatestText: String? {
        // 优先后端统一展示值：步数等累计型绝不能拿 latest（单次增量）当总量。
        if let display = wearableDisplayText, !display.isEmpty { return display }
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
