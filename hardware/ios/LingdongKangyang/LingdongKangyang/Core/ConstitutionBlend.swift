import Foundation

/// 体质评分：每日上报关键词佐证 + 四情形加权混合。
///
/// 2026-12-15（第 175 轮）：补第 7 个缺口。
/// Android `HealthAnalysisActivity` 里有两段 iOS 完全没有的逻辑：
///
/// 1. `computeDailyScores()`（第 390-414 行）——
///    把**近 7 天每日上报**的文字按症状关键词打分，作为「第二佐证」（权重低于舌象）；
/// 2. `buildConstitution()` 里的**加权混合**（第 1174-1198 行）——
///    按「是否有量表分」「是否有每日上报」分四种情形取不同权重。
///
/// iOS 改前：全仓零症状关键词，体质结论完全不看每日上报。
///
/// ## 忠实移植的边界
///
/// 本文件只做**纯计算**（关键词匹配与加权），不做 IO、不碰视图。
/// 视图侧接入在下一轮：需要先确认 iOS 现有体质区块用的各分项输入。
///
/// ⚠️ Windows 无 Xcode，编译结论只能来自 CI。
enum ConstitutionBlend {

    /// 九种体质，顺序与 Android `CONSTITUTIONS` 一致。
    /// 下标：0 平和 / 1 气虚 / 2 阳虚 / 3 阴虚 / 4 痰湿 /
    ///       5 湿热 / 6 血瘀 / 7 气郁 / 8 特禀
    static let types = ["平和", "气虚", "阳虚", "阴虚", "痰湿",
                        "湿热", "血瘀", "气郁", "特禀"]

    static let typeCount = 9

    // MARK: - 每日上报关键词 → 分数（对齐 `computeDailyScores`）

    /// 关键词组与对应的体质加分。每组是「任一命中即整组生效」。
    private static let dailyRules: [(keywords: [String], weights: [Int: Int])] = [
        // 腹胀/便溏/腹泻/食欲差/乏力/气短/没胃口 → 气虚 +40、痰湿 +30
        (["腹胀", "便溏", "腹泻", "食欲差", "乏力", "气短", "没胃口"],
         [1: 40, 4: 30]),
        // 怕冷/手脚凉/畏寒/受凉 → 阳虚 +45
        (["怕冷", "手脚凉", "畏寒", "受凉"], [2: 45]),
        // 口干/盗汗/失眠/多梦/心烦/燥热 → 阴虚 +30、气郁 +20
        (["口干", "盗汗", "失眠", "多梦", "心烦", "燥热"], [3: 30, 7: 20]),
        // 口苦/长痘/大便黏/小便黄/口臭 → 湿热 +40
        (["口苦", "长痘", "大便黏", "小便黄", "口臭"], [5: 40]),
        // 情绪低落/焦虑/胸闷/叹气/郁闷/心烦 → 气郁 +45
        (["情绪低落", "焦虑", "胸闷", "叹气", "郁闷", "心烦"], [7: 45]),
        // 过敏/喷嚏/皮疹/荨麻疹 → 特禀 +45
        (["过敏", "喷嚏", "皮疹", "荨麻疹"], [8: 45]),
        // 刺痛/瘀/固定痛 → 血瘀 +40
        (["刺痛", "瘀", "固定痛"], [6: 40]),
        // 睡眠差/易醒/入睡难 → 气郁 +25、阴虚 +20
        (["睡眠差", "易醒", "入睡难"], [7: 25, 3: 20]),
    ]

    /// 每日上报文本 → 九种体质分数（每项上限 100）。
    static func dailyScores(from text: String) -> [Int] {
        var scores = [Int](repeating: 0, count: typeCount)
        guard !text.isEmpty else { return scores }
        for rule in dailyRules {
            let hit = rule.keywords.contains { text.contains($0) }
            guard hit else { continue }
            for (index, weight) in rule.weights where index < typeCount {
                scores[index] += weight
            }
        }
        for i in 0..<typeCount { scores[i] = min(100, scores[i]) }
        return scores
    }

    // MARK: - 舌象 → 分数（对齐 `computeTongueScores`）

    /// 舌象关键字组与加分。
    private static let tongueRules: [(keywords: [String], weights: [Int: Int])] = [
        (["脾", "湿", "痰", "齿痕", "腻", "胖大"], [4: 70, 1: 35]),
        (["阳虚", "淡白", "白滑", "畏寒", "怕冷"], [2: 70]),
        (["阴虚", "少苔", "裂纹", "燥", "剥苔"], [3: 70]),
        (["湿热", "黄腻", "口苦", "苔黄"], [5: 70]),
        (["血瘀", "紫暗", "瘀", "舌下"], [6: 70]),
        (["肝郁", "气滞", "郁闷", "情志"], [7: 70]),
        (["过敏", "特禀"], [8: 70]),
    ]

    /// 舌象文本 → 九种体质分数（每项上限 100）。
    ///
    /// 文本由调用方拼好：舌色 + 舌形 + 苔色 + 苔质 + syndrome_hints
    /// + analysis + analysis_summary + model_summary（与 Android 同序）。
    static func tongueScores(from text: String) -> [Int] {
        var scores = [Int](repeating: 0, count: typeCount)
        guard !text.isEmpty else { return scores }
        for rule in tongueRules {
            let hit = rule.keywords.contains { text.contains($0) }
            guard hit else { continue }
            for (index, weight) in rule.weights where index < typeCount {
                scores[index] += weight
            }
        }
        // 平和质：淡红+薄白、且没有任何异常提示、且其它体质尚未得分
        let balancedHint = text.contains("淡红") || text.contains("薄白")
        let anyAbnormal = ["腻", "黄", "裂纹", "齿痕"].contains { text.contains($0) }
        if balancedHint && !anyAbnormal && scores.allSatisfy({ $0 == 0 }) {
            scores[0] += 70
        }
        for i in 0..<typeCount { scores[i] = min(100, scores[i]) }
        return scores
    }

    // MARK: - 档案 + 穿戴 → 分数（对齐 `computeConstitutionScores`）

    /// 数据分的输入。缺哪个就传 nil（与 Android 的「取不到就跳过」一致）。
    struct DataInput {
        var archiveText: String = ""
        var conditionsText: String = ""
        var bmi: Double?
        var sleepHours: Double?
        var steps: Int?
        var heartRate: Double?
        var spo2: Double?
        var temperature: Double?

        init() {}
    }

    /// 档案文本 + 穿戴数据 → 九种体质分数（**基线全部 30**）。
    static func dataScores(_ input: DataInput) -> [Int] {
        var scores = [Int](repeating: 30, count: typeCount)
        let text = (input.archiveText + " " + input.conditionsText).trimmingCharacters(in: .whitespaces)

        if containsAny(text, ["气虚", "乏力", "气短", "中气下陷"]) { scores[1] += 26 }
        if containsAny(text, ["阳虚", "畏寒", "怕冷", "寒"]) { scores[2] += 26 }
        if containsAny(text, ["阴虚", "盗汗", "口干", "五心"]) { scores[3] += 22 }
        if containsAny(text, ["痰湿", "湿", "肥胖", "苔腻", "脾虚"]) { scores[4] += 24 }
        if containsAny(text, ["湿热", "口苦", "苔黄", "化热"]) { scores[5] += 20 }
        if containsAny(text, ["血瘀", "瘀", "刺痛"]) { scores[6] += 20 }
        if containsAny(text, ["肝郁", "气郁", "情志", "抑郁", "郁"]) { scores[7] += 26 }
        if containsAny(text, ["特禀", "过敏"]) { scores[8] += 26 }
        if containsAny(text, ["平和", "正常"]) { scores[0] += 20 }

        if let sleep = input.sleepHours, sleep > 0, sleep < 6 {
            scores[1] += 7; scores[2] += 5; scores[7] += 4
        }
        if let sleep = input.sleepHours, sleep > 9 { scores[4] += 4 }

        if let steps = input.steps {
            if steps >= 0 && steps < 3000 { scores[1] += 5; scores[4] += 4 }
            if steps >= 8000 { scores[0] += 5 }
        }

        if let heart = input.heartRate {
            if heart > 90 { scores[3] += 4; scores[5] += 3 }
            if heart > 0 && heart < 55 { scores[2] += 5 }
        }

        if let spo2 = input.spo2, spo2 > 0, spo2 < 95 { scores[1] += 4; scores[4] += 3 }

        if let temp = input.temperature, temp > 0, temp < 36.0 { scores[2] += 5 }

        if let bmi = input.bmi {
            if bmi >= 24 { scores[4] += 8 }
            if bmi >= 28 { scores[4] += 6 }
        }

        for i in 0..<typeCount { scores[i] = min(100, scores[i]) }
        return scores
    }

    private static func containsAny(_ text: String, _ words: [String]) -> Bool {
        guard !text.isEmpty else { return false }
        return words.contains { text.contains($0) }
    }

    // MARK: - 摘要文案（对齐 `dailySummaryShort`）

    /// 摘要里关心的关键词（比打分用的词表窄，只挑最能说明问题的几个）。
    private static let summaryKeywords = ["腹胀", "便溏", "乏力", "怕冷", "口干", "失眠",
                                          "口苦", "情绪低落", "焦虑", "过敏", "刺痛"]

    /// 近 7 天上报摘要。与 Android 同文案。
    static func dailySummaryShort(from text: String, reportDays: Int) -> String {
        guard reportDays > 0 else { return "" }
        let words = summaryKeywords.filter { text.contains($0) }
        if words.isEmpty {
            return "近 7 天有 \(reportDays) 天上报，无明显不适关键词"
        }
        return "近 7 天：" + words.joined(separator: "、")
    }

    // MARK: - 加权混合（对齐 `buildConstitution` 的四情形）

    /// 四情形加权混合。
    ///
    /// | 有量表分 | 有每日上报 | 权重 |
    /// |---|---|---|
    /// | 是 | 是 | 舌象 0.4 + 每日 0.2 + 量表 0.25 + 数据 0.15 |
    /// | 是 | 否 | 舌象 0.5 + 量表 0.3 + 数据 0.2 |
    /// | 否 | 是 | 舌象 0.5 + 每日 0.25 + 数据 0.25 |
    /// | 否 | 否 | 舌象 0.6 + 数据 0.4 |
    ///
    /// - Parameters:
    ///   - tongue: 舌象分（9 项）
    ///   - data: 穿戴/档案数据分（9 项）
    ///   - scale: 27 题量表分；为 nil 表示没有
    ///   - daily: 每日上报分；仅当 `hasDaily` 为 true 时参与
    ///   - hasDaily: 近 7 天是否有每日上报
    static func blend(tongue: [Int], data: [Int], scale: [Int]?,
                      daily: [Int], hasDaily: Bool) -> [Int] {
        var out = [Int](repeating: 0, count: typeCount)
        let hasScale = (scale?.count == typeCount)
        for i in 0..<typeCount {
            let t = double(tongue, i)
            let d = double(data, i)
            let sc = hasScale ? double(scale!, i) : 0
            let dy = hasDaily ? double(daily, i) : 0
            let value: Double
            if hasScale {
                if hasDaily {
                    value = t * 0.4 + dy * 0.2 + sc * 0.25 + d * 0.15
                } else {
                    value = t * 0.5 + sc * 0.3 + d * 0.2
                }
            } else {
                if hasDaily {
                    value = t * 0.5 + dy * 0.25 + d * 0.25
                } else {
                    value = t * 0.6 + d * 0.4
                }
            }
            out[i] = Int(value.rounded())
        }
        return out
    }

    /// 主倾向与兼夹（对齐 Android：primary=最大值；兼夹 ≥55 且最多 2 个，按分降序）。
    static func primaryAndSecondary(_ scores: [Int]) -> (primary: Int, secondary: [Int]) {
        guard scores.count == typeCount else { return (0, []) }
        var primary = 0
        for i in 1..<typeCount where scores[i] > scores[primary] { primary = i }
        var secondary = (0..<typeCount).filter { $0 != primary && scores[$0] >= 55 }
        secondary.sort { scores[$0] > scores[$1] }
        if secondary.count > 2 { secondary = Array(secondary.prefix(2)) }
        return (primary, secondary)
    }

    private static func double(_ arr: [Int], _ i: Int) -> Double {
        i < arr.count ? Double(arr[i]) : 0
    }

    // MARK: - 脏腑分数（对齐 `organScores`）

    /// 脏腑顺序与 Android `ORGAN_LABELS` 一致（**6 项，含胆**）。
    static let organs = ["肝", "心", "脾", "肺", "肾", "胆"]

    /// 脏腑分数的输入（与 `DataInput` 同源，另加 conditions 已含在 archiveText 里）。
    ///
    /// 基线 82，按关键词与穿戴逐项扣分，最后 clamp 到 [40, 95]。
    static func organScores(archiveText: String, conditionsText: String,
                            sleepHours: Double?, heartRate: Double?,
                            spo2: Double?, temperature: Double?) -> [Int] {
        var scores = [Int](repeating: 82, count: 6)   // 肝 心 脾 肺 肾 胆
        let text = (archiveText + " " + conditionsText).trimmingCharacters(in: .whitespaces)

        func hit(_ words: [String]) -> Bool {
            guard !text.isEmpty else { return false }
            return words.contains { text.contains($0) }
        }

        if hit(["脾", "湿", "痰"]) { scores[2] -= 12; scores[5] -= 4 }
        if hit(["肝", "郁", "气滞"]) { scores[0] -= 12; scores[5] -= 6 }
        if hit(["肾", "阳虚", "阴虚"]) { scores[4] -= 12 }
        if hit(["心", "血虚", "失眠"]) { scores[1] -= 10 }
        if hit(["肺", "气短", "咳"]) { scores[3] -= 10 }
        if hit(["热"]) { scores[0] -= 4; scores[5] -= 6 }
        if hit(["血瘀"]) { scores[0] -= 6; scores[1] -= 4 }
        if hit(["高血压"]) { scores[0] -= 4; scores[1] -= 4 }
        if hit(["冠心病", "心脏"]) { scores[1] -= 8 }
        if hit(["高脂"]) { scores[2] -= 6; scores[0] -= 4 }
        if hit(["乙肝", "肝脏"]) { scores[0] -= 6 }
        if hit(["甲减", "甲状腺"]) { scores[4] -= 6; scores[2] -= 4 }
        if hit(["胃"]) { scores[2] -= 6 }

        if let sleep = sleepHours, sleep > 0, sleep < 6 {
            scores[0] -= 4; scores[1] -= 4
        }
        if let spo2, spo2 > 0, spo2 < 95 { scores[3] -= 6 }
        if let heart = heartRate, heart > 90 { scores[1] -= 5 }
        if let temp = temperature, temp > 37.3 { scores[3] -= 5 }

        for i in 0..<scores.count {
            scores[i] = max(40, min(95, scores[i]))
        }
        return scores
    }

}
