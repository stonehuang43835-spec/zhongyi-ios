import Foundation

/// 检验趋势与复查计划 —— 对齐 Android `CareTrendPlanner`（368 行）。
///
/// 2026-12-15（第 150 轮）：补齐第 128 轮登记的最后 1 个真实功能缺口。
/// Android 这一页能**按复检计划自动创建「提前一天/提前七天」提醒**，
/// 而 iOS 只展示医生给的 `follow_up` 文本，不会落地成提醒。
///
/// ## 为什么要移植而不是简化
///
/// 提醒的 `source_id` 是服务端去重键。Android 用
/// `"followup:" + cat + ":" + name.hashCode() + ":" + latest.date`
/// 生成，若 iOS 用 Swift 的 `hashValue`（每次启动都变），
/// 同一账号在两个平台会生成**不同 source_id → 重复提醒**。
///
/// 所以这里实现 **Java 的 String.hashCode**
/// （`s[0]*31^(n-1) + s[1]*31^(n-2) + …`，32 位有符号溢出），
/// 保证两端算出的 id 完全一致。
///
/// ## 覆盖范围（如实说明）
///
/// 已移植：`otherPlans` 主路径 —— 结构化指标的趋势、复查月数、科室建议、
/// 「提前 7 天」提醒日期、`source_id`、notes、排序、上限 4 条。
///
/// **未移植**：Android 的 `hbvPlan`（乙肝病毒 DNA 专项）与
/// `addRawObservations`（从报告原文正则兜底抓 ANA/RF/ESR/血脂）。
/// 这两块依赖 Android 侧特有的原文清洗与正则；
/// 缺它们只会让「乙肝/原文未抽出指标」少几条计划，不会产生错误提醒。
///
/// ⚠️ Windows 无 Xcode，本文件为静态实现，编译结论只能来自 CI。
struct CareFollowUpPlan {
    var key: String
    var title: String
    var summary: String
    var nextDateLabel: String
    var nextDateIso: String
    var reminderDateIso: String
    var sourceId: String
    var notes: String
    var priority: String = "medium"
    var controlled: Bool = false
    var trendText: String = ""
}

enum CareTrendPlanner {

    // MARK: - 对外入口

    /// 从体检/检查报告列表生成复查计划（最多 4 条）。
    static func plans(from checkups: [[String: Any]]) -> [CareFollowUpPlan] {
        var byName: [String: [Obs]] = [:]
        var order: [String] = []
        var category: [String: String] = [:]

        for checkup in checkups {
            let date = parseDate(clean(checkup.str("checkup_date") ?? ""))
                ?? parseDate(clean(checkup.str("created_at") ?? ""))
            guard let date else { continue }
            for item in (checkup["items"] as? [[String: Any]]) ?? [] {
                let name = clean(item.str("item_name") ?? "")
                guard let cat = categoryFor(name) else { continue }
                var valueText = clean(item.str("value_text") ?? "")
                if valueText.isEmpty, let num = item.num("value_num") {
                    valueText = num == num.rounded() && abs(num) < 1e15
                        ? String(Int(num))
                        : String(num)
                }
                guard let obs = parseObs(date: date, valueText: valueText,
                                         reference: clean(item.str("reference") ?? ""),
                                         abnormal: item.flag("abnormal")) else { continue }
                if byName[name] == nil { order.append(name) }
                byName[name, default: []].append(obs)
                category[name] = cat
            }
        }

        var result: [CareFollowUpPlan] = []
        for name in order {
            guard var list = byName[name], !list.isEmpty else { continue }
            list.sort { $0.date < $1.date }
            let latest = list[list.count - 1]
            let prior: Obs? = list.count >= 2 ? list[list.count - 2] : nil
            let priorAbnormal = prior?.abnormal ?? false
            // 最新与前一次都正常 → 不需要复查计划
            if !latest.abnormal && !priorAbnormal { continue }
            // 乙肝 DNA 由 Android 的 hbvPlan 专项处理，这里跳过避免重复
            if name.contains("乙肝病毒DNA") || name.contains("HBV-DNA") { continue }

            let cat = category[name] ?? ""
            let months = (cat == "rheum") ? 3 : ((cat == "lipid" || cat == "tumor") ? 6 : 3)
            let controlled = !latest.abnormal && priorAbnormal

            var plan = CareFollowUpPlan(
                key: cat + ":" + name, title: name, summary: "",
                nextDateLabel: "", nextDateIso: "", reminderDateIso: "",
                sourceId: "", notes: "")
            plan.controlled = controlled
            plan.priority = latest.abnormal ? "high" : "medium"

            var trend = ""
            if let prior { trend += monthDay(prior.date) + " " + prior.display + " → " }
            trend += monthDay(latest.date) + " " + latest.display
            plan.trendText = trend

            var s = name + "："
            if let prior {
                s += monthDay(prior.date) + " " + prior.display + " → "
                    + monthDay(latest.date) + " " + latest.display + "。"
            } else {
                s += monthDay(latest.date) + " " + latest.display + "。"
            }

            var next = addMonths(latest.date, months)
            let overdue = next < today()
            if controlled {
                s += "最新结果已回到参考范围，说明这项在好转，不用过度担心；仍建议按时复查确认。"
            } else if overdue {
                s += "最新报告仍提示异常，已经超过建议复查时间，建议这两周内尽快到"
                if cat == "rheum" { s += "风湿免疫科" }
                else if cat == "lipid" { s += "心内科或全科" }
                s += "复查，具体以医生意见为准。"
            } else {
                s += "最新报告仍提示异常，建议 \(months) 个月内复查"
                if cat == "rheum" { s += "风湿免疫科" }
                s += "，具体以医生意见为准。"
            }
            if overdue { next = addDays(today(), 14) }

            plan.summary = s
            plan.nextDateIso = isoString(next)
            plan.nextDateLabel = monthDay(next) + "（" + isoString(next) + "）"

            // Android AND-008：提醒**提前 7 天**生成；
            // 若已过期（提醒日不在今天之后）则取明天，避免历史计划一次性弹出。
            var remind = addDays(next, -7)
            if remind <= today() { remind = addDays(today(), 1) }
            plan.reminderDateIso = isoString(remind) + "T10:00:00"

            plan.sourceId = "followup:" + cat + ":"
                + String(javaHashCode(name)) + ":" + isoString(latest.date)
            plan.notes = "复查" + name + "。计划日期 " + isoString(next)
                + "；带上近期报告；具体复查时间以医生意见为准。"

            result.append(plan)
        }

        // controlled 排后面（与 Android 一致）
        result.sort { a, b in
            if a.controlled == b.controlled { return false }
            return !a.controlled && b.controlled
        }
        return Array(result.prefix(4))
    }

    /// 创建「复查提醒」待办（对齐 Android `FollowUpReminder`）。
    ///
    /// 双重幂等：
    /// ① 先拉 `status=pending` 的任务，按 `source_id` 去重
    /// ② 本地记录已创建过的 `source_id`
    /// 读失败也继续建（避免用户收不到提醒），与 Android 一致。
    /// - Returns: (新建数, 已存在数, 失败数)
    static func syncReminders(memberId: String, plans: [CareFollowUpPlan],
                              token: String?, language: String) async -> (Int, Int, Int) {
        guard !memberId.isEmpty, !plans.isEmpty else { return (0, 0, 0) }

        var existing = Set<String>()
        if let raw = try? await APIClient.payload(
            "/api/v1/records/members/\(memberId)/tasks?status=pending",
            token: token, language: language) {
            for item in APIClient.dict(raw).listOfDicts("items") {
                if let sid = item.str("source_id"), !sid.isEmpty { existing.insert(sid) }
            }
        }

        let doneKey = "followup_reminders_done_" + memberId
        let done = Set(UserDefaults.standard.stringArray(forKey: doneKey) ?? [])
        var doneSet = done
        var created = 0, skipped = 0, failed = 0

        for plan in plans {
            if existing.contains(plan.sourceId) || done.contains(plan.sourceId) {
                skipped += 1
                continue
            }
            let body: [String: Any] = [
                "title": "明天记得复查" + plan.title,
                "task_type": "followup",
                "frequency": "once",
                "due_at": plan.reminderDateIso,
                "priority": plan.priority == "high" ? "high" : "medium",
                "notes": "计划复查日期：" + plan.nextDateIso + "。" + plan.notes
                    + "\n这是提前一天的复查提醒；具体时间以医生安排为准。",
                "source": "followup",
                "source_id": plan.sourceId,
            ]
            do {
                _ = try await APIClient.payload(
                    "/api/v1/records/members/\(memberId)/tasks",
                    method: "POST", body: body, token: token, language: language)
                doneSet.insert(plan.sourceId)
                created += 1
            } catch {
                failed += 1
            }
        }
        UserDefaults.standard.set(Array(doneSet), forKey: doneKey)
        return (created, skipped, failed)
    }

    // MARK: - 指标分类（对齐 Android `categoryFor`）

    static func categoryFor(_ name: String) -> String? {
        if name.isEmpty { return nil }
        if name.contains("抗核抗体") || name.contains("ANA") || name.contains("类风湿")
            || name.contains("RF") || name.contains("血沉") || name.contains("ESR") {
            return "rheum"
        }
        if name.contains("低密度脂蛋白") || name.contains("LDL") || name.contains("总胆固醇")
            || name.contains("甘油三酯") {
            return "lipid"
        }
        if name.contains("尿酸") { return "uric" }
        if name.contains("肌酐") { return "renal" }
        if name.contains("谷丙") || name.contains("ALT")
            || name.contains("谷草") || name.contains("AST") { return "liver" }
        if name.contains("糖化") || name.contains("空腹血糖") || name.contains("血糖") {
            return "glucose"
        }
        if name.contains("甲胎蛋白") || name.contains("癌胚抗原") || name.contains("肿瘤标志") {
            return "tumor"
        }
        return nil
    }

    // MARK: - 观测值

    private struct Obs {
        var date: Date
        var display: String
        var number: Double?
        var abnormal: Bool
    }

    private static let valuePattern = try! NSRegularExpression(
        pattern: "([<>≤≥]?)\\s*(\\d+(?:\\.\\d+)?(?:[EeE][+-]?\\d+)?)")

    /// 对齐 Android `parseObs`：抓数值与前缀符号；参考区间是 `<x` 时按阈值判异常。
    private static func parseObs(date: Date, valueText: String,
                                 reference: String, abnormal: Bool) -> Obs? {
        let text = clean(valueText)
        if text.isEmpty { return nil }
        let ns = text as NSString
        guard let m = valuePattern.firstMatch(in: text,
                                              range: NSRange(location: 0, length: ns.length))
        else { return nil }
        let op = m.range(at: 1).length > 0 ? ns.substring(with: m.range(at: 1)) : ""
        let numText = ns.substring(with: m.range(at: 2))
        let number = Double(numText)
        var obs = Obs(date: date, display: op + numText, number: number, abnormal: abnormal)

        if !abnormal, let n = number, !reference.isEmpty {
            let refNs = reference as NSString
            if let r = valuePattern.firstMatch(in: reference,
                                               range: NSRange(location: 0, length: refNs.length)) {
                let rop = r.range(at: 1).length > 0 ? refNs.substring(with: r.range(at: 1)) : ""
                if rop == "<" || rop == "≤",
                   let bound = Double(refNs.substring(with: r.range(at: 2))) {
                    obs.abnormal = n > bound
                }
            }
        }
        return obs
    }

    // MARK: - 工具

    private static let isoFormat: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func clean(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parseDate(_ text: String) -> Date? {
        guard text.count >= 10 else { return nil }
        return isoFormat.date(from: String(text.prefix(10)))
    }

    private static func isoString(_ date: Date) -> String { isoFormat.string(from: date) }

    /// 只取「日」这一层，避免时分秒影响比较。
    static func today() -> Date {
        let cal = Calendar.current
        return cal.startOfDay(for: Date())
    }

    private static func addDays(_ date: Date, _ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: days, to: date) ?? date
    }

    private static func addMonths(_ date: Date, _ months: Int) -> Date {
        Calendar.current.date(byAdding: .month, value: months, to: date) ?? date
    }

    /// 对齐 Android `monthDay`：`M月d日`。
    private static func monthDay(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.month, .day], from: date)
        return "\(c.month ?? 0)月\(c.day ?? 0)日"
    }

    /// Java `String.hashCode()` 的等价实现。
    ///
    /// `h = 31*h + s[i]`（UTF-16 码元，32 位有符号溢出）。
    /// **必须用它而不是 Swift 的 `hashValue`**：后者每次进程启动都不同，
    /// 会让 `source_id` 变化、跨启动去重失效。
    static func javaHashCode(_ s: String) -> Int32 {
        var h: Int32 = 0
        for u in s.utf16 {
            h = 31 &* h &+ Int32(bitPattern: UInt32(u))
        }
        return h
    }
}
