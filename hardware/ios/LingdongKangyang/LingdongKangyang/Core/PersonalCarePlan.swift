import Foundation

/// 档案驱动的日常活动与一日三餐建议（iOS 移植）—— 对齐 Android `PersonalCarePlan`（197 行）。
///
/// <p>**2026-12-15 新增**：iOS 端原本**完全没有**任何养生方案能力
/// （全仓搜索 `推拿/食疗/膳食调养/养生方案/少碰/tuina/regimen` 全部无命中），
/// 而 Android 的 `HealthAnalysisActivity`（1841 行）有完整的 7 区块养生方案。</p>
///
/// <p>**设计原则（与 Android 一致）**：只做日常康养参考 ——
/// 根据年龄、BMI、慢病/既往史、用药与中医体质，
/// 给出「适合做什么活动」和「三餐更适合哪些食材」，**不诊断、不处方**。</p>
///
/// <p>本类是**纯本地推导**（不依赖网络），因此两端逻辑必须逐条一致，
/// 否则同一个用户会在 Android 和 iOS 上看到不同的膳食建议。</p>
struct PersonalCarePlan {
    var activityLines: [String] = []
    var mealLines: [String] = []
    var avoidLines: [String] = []
    var basisLines: [String] = []
    var disclaimer = "仅作日常康养参考，具体饮食与运动方案请以医生或营养师意见为准；出现不适及时就医。"

    /// 档案上下文（对齐 Android `HealthContext` 中本类用到的字段）。
    struct Context {
        var age: Int = 0
        var bmi: Double = 0
        var constitution: String = ""
        var conditions: [String] = []
        var allergies: [String] = []
        var tags: [String] = []

        static let empty = Context()

        /// 慢病/既往史全文（用于「湿/寒」等关键词判断）。
        var conditionText: String { conditions.joined(separator: " ") }

        private func has(_ keywords: [String]) -> Bool {
            let all = conditionText
            return keywords.contains { all.contains($0) }
        }

        var hasHypertension: Bool { has(["高血压", "血压高"]) }
        var hasHyperlipidemia: Bool { has(["高血脂", "血脂高", "血脂异常", "胆固醇高"]) }
        var hasHepatitis: Bool { has(["肝炎", "肝功能", "脂肪肝"]) }
        var hasGout: Bool { has(["痛风", "尿酸高", "高尿酸"]) }
        var hasKidneyIssue: Bool { has(["肾病", "肾功能", "肾衰", "肾炎"]) }
        var hasGastricIssue: Bool { has(["胃炎", "胃溃疡", "胃病", "反酸", "胃食管"]) }
        var hasDiabetes: Bool { has(["糖尿病", "血糖高"]) }
        var hasHeartDisease: Bool { has(["冠心病", "心脏病", "心梗", "心律", "心衰"]) }
        var hasSleepIssue: Bool { has(["失眠", "睡眠差", "睡不着", "早醒"]) }
        var overweight: Bool { bmi >= 28 }
    }

    /// 档案驱动的养生方案（逐条对齐 Android `PersonalCarePlan.build`）。
    static func build(_ ctx: Context) -> PersonalCarePlan {
        var plan = PersonalCarePlan()
        let all = ctx.conditionText + " " + ctx.constitution
        let hyper = ctx.hasHypertension
        let lipid = ctx.hasHyperlipidemia
        let liver = ctx.hasHepatitis
        let gout = ctx.hasGout
        let kidney = ctx.hasKidneyIssue
        let gastric = ctx.hasGastricIssue
        let diabetes = ctx.hasDiabetes
        let heart = ctx.hasHeartDisease
        let sleep = ctx.hasSleepIssue
        let damp = all.contains("湿") || all.contains("脾虚")
        let cold = all.contains("阳虚") || all.contains("畏寒") || all.contains("寒")

        // ---------------- 活动 ----------------
        if hyper || heart {
            plan.activityLines.append(
                "快走或八段锦 20–30 分钟/天，每周 5 天；"
                + "运动前先静坐测血压，避免憋气、突然发力和头低脚高动作。")
        } else if liver {
            plan.activityLines.append(
                "八段锦、太极或快走 20–30 分钟/天，以不疲劳、能正常说话为度；"
                + "避免空腹和熬夜后剧烈运动。")
        } else if gastric {
            plan.activityLines.append("饭后 30 分钟慢走 15–20 分钟，避免刚吃完就躺下或剧烈运动。")
        } else {
            plan.activityLines.append(
                "快走 20–30 分钟/天 + 八段锦 10–15 分钟，微微出汗、能正常说话即可。")
        }
        if damp {
            plan.activityLines.append("饭后慢走 10 分钟，帮助脾胃运化；久坐每小时起身活动 2 分钟。")
        }
        if ctx.age >= 65 {
            plan.activityLines.append("起身先坐 30 秒再站，扶稳再走，防跌倒。")
        }
        if ctx.bmi > 0 && ctx.bmi >= 28 && !hyper {
            plan.activityLines.append("体重管理期每周累计 150–300 分钟中等强度活动，从每次 10 分钟开始。")
        }

        // ---------------- 三餐 ----------------
        let breakfast: String
        if gastric {
            breakfast = "小米南瓜粥 + 蒸蛋 + 软烂青菜"
        } else if diabetes {
            breakfast = "杂粮粥半碗 + 水煮蛋 + 焯青菜（先吃菜和蛋）"
        } else {
            breakfast = "小米山药粥 + 水煮蛋 + 焯青菜"
        }
        plan.mealLines.append("早餐：" + breakfast)

        let lunch: String
        if gout {
            lunch = "杂粮饭 + 鸡蛋/鸡胸肉 + 西兰花（少喝肉汤）"
        } else if liver {
            lunch = "杂粮饭 + 清蒸鱼/鸡胸肉 + 西兰花"
        } else if lipid {
            lunch = "杂粮饭 + 深海鱼/豆腐 + 绿叶菜"
        } else {
            lunch = "杂粮饭 + 清蒸鱼/鸡胸肉 + 绿叶菜"
        }
        plan.mealLines.append("午餐：" + lunch)

        let dinner: String
        if gastric {
            dinner = "小米南瓜粥 + 蒸蛋 + 软烂青菜"
        } else if diabetes {
            dinner = "杂粮饭半碗 + 豆腐 + 菌菇青菜"
        } else {
            dinner = "南瓜小米粥 + 豆腐 + 菌菇青菜"
        }
        plan.mealLines.append("晚餐：" + dinner)

        // ---------------- 少碰 ----------------
        if hyper { plan.avoidLines.append("咸菜、腊肉、香肠、卤味、火锅和重口味外卖") }
        if lipid || heart { plan.avoidLines.append("油炸食品、肥肉、动物内脏、奶油点心") }
        if liver { plan.avoidLines.append("酒精（白酒/啤酒/红酒）、生腌海鲜和霉变食物") }
        if gout { plan.avoidLines.append("海鲜、动物内脏、浓肉汤和啤酒") }
        if diabetes { plan.avoidLines.append("奶茶、含糖饮料、甜点和糖果") }
        if gastric { plan.avoidLines.append("辣椒、浓茶、咖啡、生冷和过酸食物") }
        if damp || cold { plan.avoidLines.append("冰饮、生冷沙拉和过多寒凉水果") }
        if kidney { plan.avoidLines.append("过咸食物及高钾食物（香蕉、橙子、土豆、紫菜等，按肾科医嘱）") }
        if sleep { plan.avoidLines.append("下午后的浓茶、咖啡和酒精，避免影响睡眠") }
        if !ctx.allergies.isEmpty {
            plan.avoidLines.append("已知过敏原：" + ctx.allergies.joined(separator: "、"))
        }
        if plan.avoidLines.isEmpty {
            plan.avoidLines.append("过多盐、油炸食品和含糖饮料")
        }

        // ---------------- 依据 ----------------
        var basis: [String] = []
        var seen = Set<String>()
        for tag in ctx.tags {
            let t = tag.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty, !seen.contains(t) else { continue }
            seen.insert(t)
            basis.append(t)
            if basis.count >= 4 { break }
        }
        if !ctx.constitution.isEmpty && !ctx.constitution.contains("null") {
            let c = brief(ctx.constitution, limit: 26)
            if !c.isEmpty && !seen.contains(c) {
                seen.insert(c)
                basis.append(c)
            }
        }
        if !ctx.conditions.isEmpty && basis.isEmpty {
            for c in ctx.conditions {
                let t = c.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !t.isEmpty else { continue }
                basis.append(brief(t, limit: 18))
                if basis.count >= 3 { break }
            }
        }
        if basis.isEmpty {
            plan.basisLines.append("档案信息还不完整，先按通用清淡饮食与规律活动执行")
        } else {
            plan.basisLines.append("依据：" + basis.joined(separator: " · "))
        }

        return plan
    }

    /// 截断到指定长度（对齐 Android `DisplayText.brief`）。
    private static func brief(_ text: String, limit: Int) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > limit else { return trimmed }
        return String(trimmed.prefix(limit)) + "…"
    }
}
