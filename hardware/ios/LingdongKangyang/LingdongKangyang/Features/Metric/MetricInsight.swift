import Foundation

/// iOS 指标详情的确定性解读（对齐 Android MetricAnalysis 的核心阈值与口径）。
/// 纯规则、不调用大模型；AI 追问仍走详情页底部入口。
struct MetricInsight {
    struct Dim {
        let title: String
        let value: String
        let status: String
    }

    let dims: [Dim]
    let findings: [String]
    let suggestions: [String]
    let reference: String
    let notes: [String]
}

enum MetricInsightBuilder {
    static func build(
        metric: MetricKey,
        items: [[String: Any]],
        days: Int,
        sleepNightHours: Double?,
        sleepNapHours: Double?,
        sleepKind: String?,
        bpCalibration: BpCalibrationData?
    ) -> MetricInsight {
        let sorted = items
            .filter { $0.wearableMetricType == metric.rawValue }
            .sorted { ($0.wearableLatestAt ?? "") < ($1.wearableLatestAt ?? "") }
        switch metric {
        case .bloodPressure:
            return bloodPressure(sorted, calibration: bpCalibration)
        case .sleep:
            return sleep(sorted, night: sleepNightHours, nap: sleepNapHours, kind: sleepKind)
        case .steps, .activeEnergy, .distance:
            return cumulative(metric, sorted)
        default:
            return single(metric, sorted)
        }
    }

    // MARK: - 通用工具

    private static func num(_ item: [String: Any]?, _ key: String) -> Double? {
        item?.num(key)
    }

    private static func text(_ item: [String: Any]?) -> String {
        item?.wearableLatestText ?? "--"
    }

    private static func fmt(_ value: Double?) -> String {
        guard let value else { return "--" }
        if value == value.rounded() { return String(Int(value)) }
        return String(format: "%.1f", value)
    }

    private static func dims(_ sorted: [[String: Any]], unit: String) -> [MetricInsight.Dim] {
        let values = sorted.compactMap { $0.num("value") ?? $0.num("value_num") }
        guard let latest = sorted.last else {
            return [.init(title: "最新", value: "--", status: "暂无数据")]
        }
        let latestValue = latest.num("value") ?? latest.num("value_num")
        let average = values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
        return [
            .init(title: "最新", value: text(latest), status: statusText(latestValue)),
            .init(title: "平均", value: fmt(average), status: ""),
            .init(title: "范围", value: "\(fmt(values.min()))–\(fmt(values.max())) \(unit)", status: ""),
            .init(title: "记录数", value: "\(sorted.count) 条", status: "")
        ]
    }

    private static func statusText(_ value: Double?) -> String {
        guard let value else { return "" }
        return value > 0 ? "已记录" : ""
    }

    private static func noData(_ metric: MetricKey) -> MetricInsight {
        MetricInsight(
            dims: [.init(title: "最新", value: "--", status: "暂无数据")],
            findings: ["该时间段暂无\(metric.title)记录。"],
            suggestions: ["先完成一次设备同步；若设备不支持该指标，以其他测量方式为准。"],
            reference: reference(for: metric),
            notes: notes(for: metric)
        )
    }

    // MARK: - 单值指标

    private static func single(_ metric: MetricKey, _ sorted: [[String: Any]]) -> MetricInsight {
        guard let latest = sorted.last else { return noData(metric) }
        let value = latest.num("value") ?? latest.num("value_num")
        let unit = metric.unit
        var findings: [String] = []
        var suggestions: [String] = []
        var status = ""

        switch metric {
        case .heartRate:
            if let value {
                if value < 50 { status = "偏慢" }
                else if value > 100 { status = "偏快" }
                else { status = "常见范围" }
                findings.append("最新静息心率 \(fmt(value)) bpm，\(status)。")
                if value < 50 { suggestions.append("若无头晕/乏力可复测；持续偏慢或伴症状建议心内科评估。") }
                if value > 100 { suggestions.append("先静息 5 分钟复测；持续偏快建议评估甲状腺、贫血或心律失常。") }
            }
        case .spo2:
            if let value {
                status = value < 90 ? "偏低" : (value < 95 ? "偏低" : "正常")
                findings.append("最新血氧 \(fmt(value))%，\(status)。")
                if value < 90 { suggestions.append("立即复测；若仍低于 90% 或伴呼吸困难，及时就医。") }
                else if value < 95 { suggestions.append("先复测并确认佩戴贴合；持续低于 95% 建议就医。") }
            }
        case .hrv:
            if let value {
                status = value < 20 ? "偏低" : (value > 100 ? "偏高" : "常见范围")
                findings.append("最新 HRV \(fmt(value)) ms，\(status)；HRV 个体差异大，重点看个人趋势。")
                if value < 20 { suggestions.append("结合睡眠/压力看趋势，避免仅凭单次值判断。") }
            }
        case .temperature:
            if let value {
                status = value >= 37.3 ? "偏高" : (value < 36.0 ? "偏低" : "常见范围")
                findings.append("最新体温 \(fmt(value)) ℃，\(status)。")
                if value >= 37.3 { suggestions.append("静息复测；持续 ≥37.3 ℃ 或伴畏寒/咳嗽/乏力，建议就医。") }
                else if value < 36.0 { suggestions.append("注意保暖复测；持续偏低并伴乏力/怕冷建议评估。") }
            }
        case .stress:
            if let value {
                status = value < 30 ? "低" : (value < 60 ? "中" : (value < 80 ? "偏高" : "高"))
                findings.append("最新压力 \(fmt(value)) 分，\(status)。")
                if value >= 60 { suggestions.append("安排 5 分钟腹式呼吸或短暂散步；持续偏高注意睡眠与休息。") }
            }
        default:
            if let value { findings.append("最新\(metric.title) \(fmt(value)) \(unit)。") }
        }

        if findings.isEmpty { findings.append("最新\(metric.title) \(text(latest))。") }
        if suggestions.isEmpty { suggestions.append("继续按同一设备、同一时间段记录，重点看周/月趋势。") }
        return MetricInsight(
            dims: dims(sorted, unit: unit),
            findings: findings,
            suggestions: suggestions,
            reference: reference(for: metric),
            notes: notes(for: metric)
        )
    }

    // MARK: - 血压

    private static func bloodPressure(_ sorted: [[String: Any]],
                                      calibration: BpCalibrationData?) -> MetricInsight {
        let rawPairs: [(sys: Double, dia: Double)] = sorted.compactMap {
            let sys = $0.num("systolic") ?? $0.num("value") ?? 0
            let dia = $0.num("diastolic") ?? 0
            guard sys > 0, dia > 0 else { return nil }
            return (sys, dia)
        }
        let pairs: [(sys: Double, dia: Double)] = rawPairs.map { pair in
            let out = BpCalibrationStore.apply(sys: Int(pair.sys), dia: Int(pair.dia),
                                               calibration: calibration)
            return (Double(out.sys), Double(out.dia))
        }
        guard let latest = pairs.last else { return noData(.bloodPressure) }
        let avgSys = pairs.map { $0.sys }.reduce(0, +) / Double(pairs.count)
        let avgDia = pairs.map { $0.dia }.reduce(0, +) / Double(pairs.count)
        let maxSys = pairs.map { $0.sys }.max() ?? latest.sys
        let minSys = pairs.map { $0.sys }.min() ?? latest.sys
        let status: String
        if latest.sys >= 180 || latest.dia >= 110 { status = "重度高血压范围" }
        else if latest.sys >= 160 || latest.dia >= 100 { status = "中度高血压范围" }
        else if latest.sys >= 140 || latest.dia >= 90 { status = "高血压范围" }
        else if latest.sys >= 120 || latest.dia >= 80 { status = "正常高值" }
        else if latest.sys < 90 || latest.dia < 60 { status = "偏低" }
        else { status = "正常范围" }
        var suggestions: [String] = []
        if latest.sys >= 140 || latest.dia >= 90 {
            suggestions.append("不同日多次静息复测；持续 ≥140/90 mmHg 建议心内科评估。")
        } else if latest.sys >= 120 || latest.dia >= 80 {
            suggestions.append("限盐、规律运动、控制体重，每周复测并记录。")
        } else {
            suggestions.append("保持低盐饮食与规律监测；有头晕/胸闷时及时复测。")
        }
        return MetricInsight(
            dims: [
                .init(title: "最新", value: "\(Int(latest.sys))/\(Int(latest.dia))", status: status),
                .init(title: "平均", value: "\(Int(avgSys.rounded()))/\(Int(avgDia.rounded()))", status: ""),
                .init(title: "收缩范围", value: "\(Int(minSys))–\(Int(maxSys)) mmHg", status: ""),
                .init(title: "记录数", value: "\(pairs.count) 条", status: "")
            ],
            findings: [
                "最新血压 \(Int(latest.sys))/\(Int(latest.dia)) mmHg，\(status)。",
                "腕式/戒指血压为光电估算，不能替代诊室血压；异常请用上臂式血压计复测。"
            ],
            suggestions: suggestions,
            reference: "参考：《中国高血压防治指南（2024 修订版）》诊室血压；家庭血压目标通常 <135/85 mmHg。",
            notes: notes(for: .bloodPressure)
        )
    }

    // MARK: - 睡眠

    private static func sleep(
        _ sorted: [[String: Any]],
        night: Double?,
        nap: Double?,
        kind: String?
    ) -> MetricInsight {
        let latest = sorted.last
        let stageText = latest?.wearableLatestText ?? ""
        let deep = minutes(in: stageText, label: "深睡")
        let light = minutes(in: stageText, label: "浅睡")
        let rem = minutes(in: stageText, label: "快速眼动")
        var findings: [String] = []
        var suggestions: [String] = []
        let nightHours = night ?? (kind == "night" ? latest?.num("value") : nil)
        let napHours = nap ?? (kind == "nap" ? latest?.num("value") : nil)

        if let nightHours, nightHours > 0 {
            findings.append("昨晚整夜睡眠约 \(fmt(nightHours)) 小时。")
            if nightHours < 6 {
                suggestions.append("昨晚整夜不足 6 小时；今晚尽量提前入睡，连续偏短建议评估。")
            } else if nightHours > 9 {
                suggestions.append("整夜睡眠偏长；关注白天困倦、打鼾或睡眠质量问题。")
            }
        } else {
            findings.append("昨晚整夜睡眠还没有完整记录，不能把午睡当成整夜睡眠。")
            suggestions.append("今晚正常佩戴设备入睡，明早同步后再看整夜数据。")
        }
        if let napHours, napHours > 0 {
            findings.append("今天午睡/小睡约 \(fmt(napHours)) 小时，单独记录，不与整夜相加。")
        }
        if let deep, let light, let rem {
            let total = deep + light + rem
            if total > 0 {
                findings.append("结构：深睡 \(Int(deep))m / 浅睡 \(Int(light))m / 快速眼动 \(Int(rem))m。")
                let deepRatio = deep / total * 100
                let remRatio = rem / total * 100
                if deepRatio < 15 { suggestions.append("深睡占比偏低；保持规律作息、睡前减少屏幕与酒精。") }
                if remRatio < 15 { suggestions.append("REM 占比偏低；结合压力与睡眠连续性一起看，单次不作诊断。") }
            }
        }
        if findings.isEmpty { findings.append("该时间段暂无可用睡眠记录。") }
        if suggestions.isEmpty { suggestions.append("保持固定作息；重点看连续多晚的整夜睡眠与结构趋势。") }
        return MetricInsight(
            dims: [
                .init(title: "昨晚整夜", value: nightHours.map { "\(fmt($0)) h" } ?? "--", status: nightHours == nil ? "未完整记录" : ""),
                .init(title: "今日午睡", value: napHours.map { "\(fmt($0)) h" } ?? "--", status: ""),
                .init(title: "最新记录", value: stageText.isEmpty ? "--" : stageText, status: ""),
                .init(title: "记录数", value: "\(sorted.count) 条", status: "")
            ],
            findings: findings,
            suggestions: suggestions,
            reference: "参考：成人每晚 7–9 小时；深睡常见 20–60%，REM 常见 15–25%（随年龄与设备算法变化）。",
            notes: notes(for: .sleep)
        )
    }

    private static func minutes(in text: String, label: String) -> Double? {
        guard let range = text.range(of: label) else { return nil }
        let tail = text[range.upperBound...]
        let digits = tail.prefix { $0.isNumber }
        guard !digits.isEmpty else { return nil }
        return Double(String(digits))
    }

    // MARK: - 累计指标

    private static func cumulative(_ metric: MetricKey, _ sorted: [[String: Any]]) -> MetricInsight {
        guard !sorted.isEmpty else { return noData(metric) }
        var buckets: [String: Double] = [:]
        for item in sorted {
            let key = localDay(item.wearableLatestAt ?? "")
            let value = item.num("value") ?? item.num("value_num") ?? 0
            if value > 0 { buckets[key, default: 0] += value }
        }
        let totals = buckets.keys.sorted().map { buckets[$0] ?? 0 }
        let latestTotal = totals.last ?? 0
        let average = totals.isEmpty ? 0 : totals.reduce(0, +) / Double(totals.count)
        let maxTotal = totals.max() ?? 0
        let minTotal = totals.min() ?? 0
        var findings: [String] = []
        var suggestions: [String] = []
        let unit = metric.unit
        findings.append("最近一天累计 \(fmt(latestTotal)) \(unit)，日均 \(fmt(average)) \(unit)。")
        switch metric {
        case .steps:
            if latestTotal < 3000 { suggestions.append("步数偏少；今天安排 20–30 分钟轻中等活动。") }
            else if latestTotal > 10000 { suggestions.append("步数充足；注意鞋具与膝关节不适。") }
            else { suggestions.append("接近日常活动量；保持每天 6000–8000 步更佳。") }
        case .activeEnergy:
            suggestions.append("活动消耗不含基础代谢；重点看个人周/月趋势，不追求单日高值。")
        case .distance:
            suggestions.append("距离由步数与步幅估算，未佩戴/室内活动可能不计入。")
        default:
            break
        }
        return MetricInsight(
            dims: [
                .init(title: "最近一天", value: "\(fmt(latestTotal)) \(unit)", status: ""),
                .init(title: "日均", value: "\(fmt(average)) \(unit)", status: ""),
                .init(title: "最高/最低", value: "\(fmt(maxTotal)) / \(fmt(minTotal)) \(unit)", status: ""),
                .init(title: "数据天数", value: "\(totals.count) 天", status: "")
            ],
            findings: findings,
            suggestions: suggestions,
            reference: reference(for: metric),
            notes: notes(for: metric)
        )
    }

    /// 后端 start_at 是 UTC 裸时间；按本地时区取日期，避免跨零点把昨晚算进今天。
    private static func localDay(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return "" }
        text = text.replacingOccurrences(of: " ", with: "T")
        if !text.hasSuffix("Z") { text += "Z" }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = iso.date(from: text) ?? ISO8601DateFormatter().date(from: text)
        guard let date else { return String(raw.prefix(10)) }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = .current
        return formatter.string(from: date)
    }

    // MARK: - 参考与口径

    private static func reference(for metric: MetricKey) -> String {
        switch metric {
        case .heartRate: return "参考：成人静息心率常见 60–100 bpm（运动/情绪/发热会影响）。"
        case .bloodPressure: return "参考：《中国高血压防治指南（2024 修订版）》诊室血压。"
        case .spo2: return "参考：静息血氧常见 95–100%；低于 90% 需尽快就医。"
        case .hrv: return "参考：成人静息 HRV 个体差异大，没有统一正常值，只看个人趋势。"
        case .temperature: return "参考：体表/腋下体温常见 36.0–37.2 ℃；发热判断以体温计为准。"
        case .stress: return "参考：压力评分 0–29 低、30–59 中、60–79 偏高、80–100 高（设备算法）。"
        case .sleep: return "参考：成人每晚 7–9 小时；深睡 20–60%，REM 15–25%。"
        case .steps: return "参考：成人每日 6000–8000 步（中国居民膳食指南建议活动量）。"
        case .activeEnergy: return "参考：成人每日身体活动消耗约 300–500 kcal（按活动量调整）。"
        case .distance: return "参考：每日 6000–8000 步约 4–6 km（按步幅差异）。"
        }
    }

    private static func notes(for metric: MetricKey) -> [String] {
        var notes = ["可穿戴设备为光电/体表估算，不是临床测量值；异常请以医院检测为准。"]
        if metric == .temperature {
            notes.append("IZ18 不支持体温；仅支持体温的型号会显示该指标。")
        }
        if metric == .sleep {
            notes.append("睡眠分期由设备算法估算；午睡与整夜分开记录，不能相加。")
        }
        if metric == .bloodPressure {
            notes.append("血压为设备周期估算；需要真实值请用上臂式血压计复测或戒指静息测量。")
        }
        return notes
    }
}
