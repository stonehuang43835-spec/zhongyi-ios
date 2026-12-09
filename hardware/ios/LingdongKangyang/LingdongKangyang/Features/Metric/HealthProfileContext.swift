import Foundation

/// iOS 指标详情的健康档案上下文（对齐 Android HealthContext 的核心标签/个性化提示）。
struct HealthProfileContext {
    let age: Int
    let gender: String
    let bmi: Double?
    let constitution: String
    let conditions: [String]
    let medications: [String]
    let allergies: [String]
    let tags: [String]

    static func parse(_ data: [String: Any]) -> HealthProfileContext {
        let member = data.obj("member")
        let profile = data.obj("profile")
        let basic = profile.obj("basic_info")
        let age = member.integer("age") ?? basic.integer("age") ?? 0
        let gender = member.str("gender") ?? basic.str("gender") ?? ""
        let height = basic.num("height_cm") ?? 0
        let weight = basic.num("weight_kg") ?? 0
        let heightM = height / 100.0
        let bmi = (heightM > 0 && weight > 0) ? weight / (heightM * heightM) : nil
        let constitution = profile.str("constitution") ?? ""

        let conditionRows = profile.listOfDicts("past_history")
        let conditions = conditionRows.compactMap {
            let name = $0.str("condition") ?? $0.str("name") ?? ""
            return name.isEmpty ? nil : name
        }
        let medicationRows = profile.listOfDicts("medications")
        let medications = medicationRows.compactMap {
            let name = $0.str("name") ?? $0.str("drug") ?? ""
            return name.isEmpty ? nil : name
        }
        var allergyRows = profile.listOfDicts("allergies")
        if allergyRows.isEmpty { allergyRows = profile.listOfDicts("allergy_history") }
        let allergies = allergyRows.compactMap {
            let name = $0.str("allergen") ?? $0.str("name") ?? ""
            return name.isEmpty || name == "无" || name == "未知" || name == "暂无" ? nil : name
        }

        var tags: [String] = []
        if age > 0 {
            let sex = gender.lowercased() == "female" ? "女" : "男"
            tags.append("\(age) 岁·\(sex)")
        }
        if let bmi {
            var label = String(format: "BMI %.1f", bmi)
            if bmi >= 28 { label += " 肥胖" }
            else if bmi >= 24 { label += " 超重" }
            tags.append(label)
        }
        let all = conditions.joined(separator: " ") + " " + constitution
        if all.contains("高血压") { tags.append("高血压") }
        if all.contains("糖尿病") { tags.append("糖尿病") }
        if all.contains("冠心病") || all.contains("心律失常") || all.contains("心衰") { tags.append("心脏疾病") }
        if all.contains("甲减") || all.contains("甲状腺功能减退") { tags.append("甲状腺功能减退") }
        if all.contains("高血脂") || all.contains("血脂") { tags.append("高血脂") }
        if all.contains("胃炎") || all.contains("胃溃疡") || all.contains("胃肠") { tags.append("胃肠敏感") }
        if all.contains("乙肝") || all.contains("肝功能") { tags.append("肝脏相关") }
        if all.contains("失眠") || all.contains("睡眠差") || all.contains("多梦") || all.contains("易醒") {
            tags.append("睡眠不佳")
        }
        if constitution.contains("脾虚") || constitution.contains("湿") { tags.append("脾虚湿困") }
        if constitution.contains("肝郁") { tags.append("肝郁") }
        if constitution.contains("阳虚") || constitution.contains("寒") { tags.append("阳虚/畏寒") }
        if !medications.isEmpty { tags.append("长期用药 \(medications.count) 种") }
        if !allergies.isEmpty { tags.append("过敏 \(allergies.count) 项") }

        return HealthProfileContext(
            age: age, gender: gender, bmi: bmi, constitution: constitution,
            conditions: conditions, medications: medications, allergies: allergies, tags: tags
        )
    }

    /// 按指标追加档案相关提示；没有命中返回空数组，页面不显示空卡。
    func personalized(metric: MetricKey) -> [String] {
        let all = conditions.joined(separator: " ") + " " + constitution
        var lines: [String] = []
        if all.contains("高血压") {
            if metric == .bloodPressure {
                lines.append("有高血压史：家庭血压目标通常 <135/85 mmHg，建议固定时间复测并记录。")
            } else {
                lines.append("有高血压史：血压与心率/睡眠一起看，持续异常建议复诊。")
            }
        }
        if all.contains("糖尿病") {
            if metric == .steps || metric == .activeEnergy {
                lines.append("有糖尿病史：餐后轻中等活动有助于血糖管理，避免空腹剧烈运动。")
            } else if metric == .bloodPressure {
                lines.append("有糖尿病史：血压管理目标通常更严格，建议按医生设定的目标复测。")
            }
        }
        if all.contains("冠心病") || all.contains("心律失常") || all.contains("心衰") {
            if metric == .heartRate {
                lines.append("有心脏疾病史：静息心率持续偏快/偏慢或伴胸闷心悸，建议心内科评估。")
            }
            if metric == .hrv {
                lines.append("有心脏疾病史：HRV 仅作趋势参考，不能替代心电图/动态心电监测。")
            }
        }
        if all.contains("甲减") || all.contains("甲状腺功能减退") {
            if metric == .heartRate {
                lines.append("有甲减史：静息心率偏慢可能与甲状腺功能相关，结合复查结果看。")
            }
            if metric == .temperature {
                lines.append("有甲减史：怕冷/体温偏低可与甲状腺功能相关，持续明显建议复查。")
            }
        }
        if medications.contains(where: { $0.contains("洛尔") }) && metric == .heartRate {
            lines.append("正在使用 β 受体阻滞剂：静息心率可能被药物压低，解读时以医生目标为准。")
        }
        if let bmi, bmi >= 24 {
            if metric == .steps || metric == .activeEnergy {
                lines.append("BMI 偏高：从每天多走 1000–2000 步开始，循序渐进。")
            }
            if metric == .bloodPressure {
                lines.append("BMI 偏高：减重、限盐和规律运动有助于血压管理。")
            }
        }
        if all.contains("失眠") || all.contains("睡眠差") {
            if metric == .sleep {
                lines.append("档案有睡眠不佳：固定起床时间、睡前减少屏幕/咖啡因，连续两周仍差建议评估。")
            }
        }
        if all.contains("脾虚") || all.contains("湿") {
            if metric == .steps || metric == .activeEnergy {
                lines.append("体质偏脾虚湿：运动以微汗、次日不疲劳为度，避免突然大强度。")
            }
        }
        return lines
    }
}
