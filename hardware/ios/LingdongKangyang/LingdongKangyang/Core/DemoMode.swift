import Foundation

/// 演示模式：仅用于 CI 截图与本地预览（启动参数 `-demoSession`）。
/// 只拦截接口返回，不改业务逻辑；正式包不传参数就不会进入。
enum DemoMode {
    static var isEnabled: Bool {
        ProcessInfo.processInfo.arguments.contains("-demoSession")
    }

    static var initialTab: Int {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-demoTab"), index + 1 < args.count,
           let value = Int(args[index + 1]) {
            return max(0, min(3, value))
        }
        return 0
    }

    /// 二级页面直达（仅演示/截图用）：metric/health/tongue/membership/family/device/records/coach
    static var route: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-demoRoute"), index + 1 < args.count else { return nil }
        let value = args[index + 1]
        return value.isEmpty ? nil : value
    }

    static let memberId = "demo-member"
    static let familyId = "demo-family"

    /// 命中返回演示数据；未命中返回 nil（走真实请求）。
    static func payload(for path: String) -> Any? {
        guard isEnabled else { return nil }
        // 2026-12-14 诊断：App 启动即崩溃且疑似 Dictionary 重复 key trap。
        // 用 NSLog 而非 print —— print 只写 stdout，CI 采集的是 os_log，
        // 之前用 print 的诊断信息在 uitest-app.log 里完全看不到。
        NSLog("[DemoMode] path=%@", path)
        return payloadInner(for: path)
    }

    /// 实际分发（与 `payload` 分离，便于上面的诊断打印不影响逻辑）。
    private static func payloadInner(for path: String) -> Any? {
        if path.contains("/onboarding/status") {
            return ["member_id": memberId, "family_id": familyId, "completed": true]
        }
        if path.contains("/daily-care/morning") {
            return [
                "greeting": "早上好，王阿姨",
                "sleep_label": "昨夜睡眠 6.8 小时",
                "advice": "晨起测血压、按医嘱服药"
            ]
        }
        if path.contains("/daily-guidance/") {
            return [
                "headline": "今天先把血压记下来",
                "advice": "早饭后半小时测一次血压，记在今日上报里",
                "meals": "早餐：小米粥 + 鸡蛋 + 拌菠菜；午餐：糙米饭 + 清蒸鱼 + 西兰花",
                "activity": "上午慢走 20 分钟，下午做 5 分钟踝泵",
                "avoid": "少盐，腌制品今天先别吃",
                "monitor": "午后若头晕，先坐下休息并记录"
            ]
        }
        if path.contains("/wearables/summary") {
            return ["types": [
                "heart_rate": ["value": 72],
                "blood_pressure": ["value_text": "128/82"],
                "spo2": ["value": 97],
                "hrv": ["value": 42],
                "temperature": ["value": 36.5],
                "stress": ["value": 32],
                "sleep": ["value": 6.8],
                "steps": ["value": 3820],
                "active_energy": ["value": 210],
                "distance": ["value": 2.6]
            ]]
        }
        if path.contains("/health-overview/ai") {
            return ["summary": "整体状态平稳。睡眠略短、血压在正常高值，建议固定作息并每天记录血压。"]
        }
        if path.contains("/health-overview") {
            // 2026-12-14 截图核对：原 demo 给 `score: 78 / 良好`，
            // 却同时带 `risk_cap: "59"` 和「近 30 天有 1 份高风险报告」。
            // 按 AGENTS.md 评分口径：近 730 天有 high 风险报告 → **封顶 59**、
            // 标签「高风险优先处理」。78 与 risk_cap 59 互相矛盾，截图会误导审查。
            return [
                "score": 59,
                "score_label": "高风险优先处理",
                "risk_cap": "59",
                "risk_evidence": "近 30 天有 1 份高风险检查报告",
                "score_delta_note": "近 30 天有 1 份高风险报告，评分按风险优先封顶。",
                "data_adequacy": "较完整",
                "dimensions": [
                    ["name": "睡眠", "value": "6.8h", "comment": "略短，建议 7 小时以上"],
                    ["name": "活动", "value": "3820 步", "comment": "接近目标"],
                    ["name": "血压", "value": "128/82", "comment": "正常高值，继续监测"]
                ],
                "weaknesses": [
                    "缺少过敏史：补充后可避免用药与饮食建议偏差",
                    "缺少用药清单：影响药物-食物相互作用提示",
                    "近期体检报告不足 2 份：趋势判断置信度偏低"
                ],
                "types": [
                    "heart_rate": ["value": 72, "latest_at": "2026-12-01T09:00:00Z"],
                    "blood_pressure": ["value_text": "128/82", "latest_at": "2026-12-01T08:40:00Z"],
                    "spo2": ["value": 97, "latest_at": "2026-12-01T09:00:00Z"],
                    "hrv": ["value": 42, "latest_at": "2026-12-01T09:00:00Z"],
                    "temperature": ["value": 36.5, "latest_at": "2026-12-01T07:20:00Z"],
                    "stress": ["value": 32, "latest_at": "2026-12-01T09:00:00Z"],
                    "sleep": ["value": 6.8, "latest_at": "2026-12-01T06:30:00Z"],
                    "steps": ["value": 3820, "latest_at": "2026-12-01T09:00:00Z"]
                ],
                "advice": "固定作息；每天固定时间测血压；按计划复查。"
            ]
        }
        if path.contains("/wearables/metrics") {
            // 2026-12-14 截图核对：原 demo 的 10 个点全在同一天（12-01 的 0–9 点），
            // 切到「周」视图后 x 轴只跨 9 小时，标称「周」却无周跨度，前后矛盾。
            // 改为跨 7 天分布，让「日/周/月」切换在截图里都自洽。
            let values = [72.0, 74, 71, 76, 73, 70, 75, 72, 78, 74, 73, 76, 71, 77]
            return ["items": values.enumerated().map { index, value in
                let day = 1 + (index % 7)
                let hour = 7 + (index % 4) * 2
                return ["metric_type": "heart_rate", "value": value,
                        "measured_at": String(format: "2026-12-%02dT%02d:00:00Z", day, hour)]
            }]
        }
        if path.contains("/daily-reports/today") {
            return [
                "date": "2026-12-01",
                "summary": "今天完成晨起血压记录，步数接近目标。",
                "sleep": "6.8 小时",
                "meals": "三餐规律，盐偏多",
                "exercise": "慢走 20 分钟"
            ]
        }
        if path.contains("/records/members/") && path.contains("/checkups") {
            return ["items": [
                ["title": "2026 年度体检", "date": "2026-06-12", "summary": "乙肝病毒DNA 低于检测下限", "risk_level": "low", "doc_type": "exam"],
                ["title": "腹部超声", "date": "2026-06-12", "summary": "肝囊肿，建议随访", "risk_level": "medium", "doc_type": "report"]
            ]]
        }
        if path.contains("/records/members/") && path.contains("/documents") {
            return ["items": [
                ["title": "处方：氨氯地平", "date": "2026-11-20", "doc_type": "prescription", "summary": "每日 1 次，每次 5mg"],
                ["title": "出院小结", "date": "2026-05-08", "doc_type": "discharge", "summary": "按医嘱复诊"]
            ]]
        }
        if path.contains("/records/members/") && path.contains("/timeline") {
            return ["items": [
                ["title": "上传体检报告", "date": "2026-06-12", "summary": "已解析 23 项指标"],
                ["title": "完成今日上报", "date": "2026-12-01", "summary": "早餐、血压已记录"]
            ]]
        }
        if path.contains("/goals") {
            return ["items": [["title": "每天走 5000 步", "progress": 76, "target_text": "今日 3820 步"]]]
        }
        if path.contains("/tasks") {
            return ["items": [
                ["id": "t1", "title": "小年前复查乙肝 DNA", "status": "pending", "due_at": "2026-12-29"],
                ["id": "t2", "title": "每日服药打卡", "status": "completed", "due_at": "2026-12-01"]
            ]]
        }
        if path == "/api/v1/devices" || path.contains("/devices?") {
            return ["items": [["id": "demo-device", "display_name": "IZ18 智能戒指", "profile_id": "veepoo_iz18", "status": "active", "external_id": "EA:53:FE:52:50:28"]]]
        }
        if path.contains("/membership/plans") {
            return [
                "items": [
                    ["name": "个人会员 · 99 元/年", "audience": "personal", "price": 99, "period": "year", "tokens": 148, "ai_cost_budget": 69.3],
                    ["name": "家庭会员 · 199 元/年", "audience": "family", "price": 199, "period": "year", "tokens": 398, "ai_cost_budget": 139.3]
                ]
            ]
        }
        if path.contains("/membership/status") {
            return [
                "plan_name": "个人会员", "status": "active", "expires_at": "2027-11-30",
                "days_left": 365, "plan_price": 99, "ai_cost_budget": 69.3,
                "token_balance": 280, "member_name": "王阿姨", "phone": "13800001234",
                "quotas": [
                    "ai_chat": ["used": 0, "remaining": 148, "total": 148],
                    "ai_report": ["used": 0, "remaining": 39, "total": 39],
                    "ai_analysis": ["used": 1, "remaining": 49, "total": 50]
                ]
            ]
        }
        if path.contains("/tongue/history") {
            return ["items": [
                [
                    "analyzed_at": "2026-11-30T08:12:00Z",
                    "tongue_color": "淡红",
                    "tongue_shape": "齿痕、裂纹",
                    "coating_color": "白",
                    "coating_texture": "腻",
                    "syndrome_hints": "气虚、脾虚湿困",
                    "analysis_summary": "舌体淡红，整体润泽，舌面可见明显纵向裂纹，舌边有清晰齿痕；苔色以白为主、苔质偏腻，无明显黄染或剥脱。"
                ]
            ]]
        }
        if path.contains("/conversations/me") {
            return ["items": [["id": "c1", "title": "最近睡不好怎么办", "message_count": 4, "updated_at": "2026-11-30T21:12:00Z"]]]
        }
        if path.contains("/coaches") && !path.contains("consultations") {
            return ["items": [["id": "coach1", "name": "李教练", "title": "高级康养师", "specialties": "慢病随访 · 饮食调理"]]]
        }
        if path.contains("/coach-consultations") {
            return ["items": [["id": "cc1", "coach_name": "李教练", "status": "answered", "question": "血压最近偏高怎么办", "created_at": "2026-11-28T10:00:00Z"]]]
        }
        if path.contains("/referral/summary") {
            return ["code": "LDK-8F2A", "share_url": "https://tend.ldityun.com/r/LDK-8F2A", "invited_count": 3, "rewarded_count": 2, "rewarded_tokens": 60, "pending_count": 1, "points": 60]
        }
        if path.contains("/referral/invitees") {
            return ["items": [["name": "女儿", "status": "rewarded"]]]
        }
        if path.contains("/family-alerts") {
            return ["items": [["level": "medium", "title": "血压偏高提醒", "message": "今日晨起血压 146/92", "created_at": "2026-12-01T07:30:00Z"]]]
        }
        if path.contains("/clinical/escalations") {
            // 2026-12-14 第 4 版：**完全不用字典字面量**。
            //
            // 前三版都让 App 启动即崩溃（`Dictionary literal contains duplicate keys`），
            // 但编译期完全正常。为彻底排除风险，这里全部改为
            // `var d: [String: Any] = [:]` + 逐键赋值 —— 键重复只会覆盖，不会 trap。
            if path.contains("/stats") {
                var byStatus: [String: Any] = [:]
                byStatus["open"] = 1
                byStatus["in_progress"] = 1
                byStatus["closed"] = 1

                var stats: [String: Any] = [:]
                stats["total"] = 3
                stats["open"] = 1
                stats["in_progress"] = 1
                stats["closed"] = 1
                stats["overdue"] = 1
                stats["by_status"] = byStatus
                return stats
            }
            if path.contains("/demo-ticket-") {
                var note1: [String: Any] = [:]
                note1["text"] = "已电话联系用户，约定明早复测血压。"
                note1["created_at"] = "2026-11-29T10:20:00Z"

                var detail: [String: Any] = [:]
                detail["id"] = "demo-ticket-1"
                detail["status"] = "open"
                detail["level"] = "urgent"
                detail["reason"] = "用户连续三天反馈静息血压偏高，且晨起头晕，建议人工介入核实。"
                detail["contact"] = "138****8000"
                detail["assignee"] = ""
                detail["created_at"] = "2026-11-29T09:00:00Z"
                detail["sla_deadline"] = "2026-11-29T17:00:00Z"
                detail["overdue"] = true
                var noteList: [[String: Any]] = []
                noteList.append(note1)
                detail["notes"] = noteList
                return detail
            }

            var t1: [String: Any] = [:]
            t1["id"] = "demo-ticket-1"
            t1["status"] = "open"
            t1["level"] = "urgent"
            t1["reason"] = "用户连续三天反馈静息血压偏高，且晨起头晕，建议人工介入核实。"
            t1["contact"] = "138****8000"
            t1["assignee"] = ""
            t1["created_at"] = "2026-11-29T09:00:00Z"
            t1["sla_deadline"] = "2026-11-29T17:00:00Z"
            t1["overdue"] = true

            var t2: [String: Any] = [:]
            t2["id"] = "demo-ticket-2"
            t2["status"] = "in_progress"
            t2["level"] = "crisis"
            t2["reason"] = "问询中出现心理危机信号，已转人工跟进。"
            t2["contact"] = "139****9000"
            t2["assignee"] = "李静"
            t2["created_at"] = "2026-11-28T15:10:00Z"
            t2["sla_deadline"] = "2026-11-28T23:00:00Z"
            t2["overdue"] = false

            var t3: [String: Any] = [:]
            t3["id"] = "demo-ticket-3"
            t3["status"] = "closed"
            t3["level"] = "urgent"
            t3["reason"] = "家属反馈老人夜间外出未归，已确认安全到家。"
            t3["contact"] = "137****7000"
            t3["assignee"] = "李静"
            t3["created_at"] = "2026-11-26T20:30:00Z"
            t3["sla_deadline"] = ""
            t3["overdue"] = false

            var items: [[String: Any]] = []
            items.append(t1)
            items.append(t2)
            items.append(t3)

            var list: [String: Any] = [:]
            list["items"] = items
            list["total"] = 3
            return list
        }
        if path.contains("/records/members/") && !path.contains("/archive") && !path.contains("/checkups") && !path.contains("/documents") && !path.contains("/timeline") && !path.contains("/wearables") {
            return [
                "name": "王阿姨",
                "role_label": "创建者",
                "member": ["name": "王阿姨", "age": 68],
                "profile": [
                    "basic_info": ["age": 68, "gender": "女", "birth_date": "1957-04-12"],
                    "medications": "氨氯地平 5mg 每日一次",
                    "past_history": "高血压 8 年",
                    "lifestyle": "步行为主，睡眠 6-7 小时"
                ]
            ]
        }
        if path.contains("/invites/requests") {
            return ["items": [["id": "r1", "name": "张叔叔", "created_at": "2026-11-30T12:00:00Z"]]]
        }
        if path.contains("/records/families/demo-family") {
            return [
                "name": "我的家庭",
                "members": [
                    ["id": "demo-member", "name": "王阿姨", "role_label": "创建者", "is_creator": true, "relation": "本人", "gender": "女", "age": 68]
                ],
                "member_count": 1,
                "member_limit": 20
            ]
        }
        if path.contains("/records/families") {
            return [["id": "demo-family", "name": "我的家庭"]]
        }
        if path.contains("/archive") {
            // 2026-12-14 截图核对：原 demo 数据自相矛盾 ——
            // `score: 100 / 状态良好` 却同时写「睡眠 5.5 小时、步数 89 步」并建议
            // 「补睡眠」「加活动」。按 AGENTS.md「健康评分口径（service/score_guard.py）」：
            // 睡眠 <6h、步数严重不足属数据不足/风险优先，只能给「数据不足，待完善」且 ≤55。
            // 截图是布局证据，数字必须与文案自洽，否则会误导审查。
            return [
                "score": 52,
                "score_label": "数据不足，待完善",
                "score_insufficient": true,
                "summary": "平均睡眠约 5.5 小时；步数 89 步；心率 59 bpm；健康事件 18 条。",
                "suggestions": [
                    "睡眠不足：今晚优先补足 7 小时，睡前减少屏幕和咖啡因",
                    "活动量偏少：每天增加 20–30 分钟快走或八段锦"
                ],
                "health_events": 18,
                "checkup_count": 0,
                "document_count": 0
            ]
        }
        // 2026-12-14：专业端 6 页此前**完全没有 demo 数据**，截图只能显示空态，
        // 无法验证「有数据时」的布局（四统计卡是否填数、工单行是否完整等）。
        // 这里按后端 `serialize_profile` 的真实字段补齐。
        if path.contains("/professional/profile") {
            return [
                "id": "demo-coach",
                "account_id": "demo-account",
                "real_name": "李静",
                "phone": "13800138000",
                "gender": "female",
                "city": "杭州",
                "avatar_url": "",
                "years_experience": 8,
                "specialties": ["慢病管理", "营养指导", "睡眠调理"],
                "introduction": "三甲医院护理背景，专注老年慢病与术后康复管理，累计服务 300+ 家庭。",
                "experience": [],
                "awards": [],
                "cases": [],
                "certifications": [],
                "status": "approved",
                "rejection_reason": "",
                "rating": 4.8,
                "consultation_count": 326,
                "is_online": true,
                "onboarding_completed": true,
            ]
        }
        if path.contains("/professional/consultations") {
            return [
                "items": [
                    [
                        "id": "demo-consult-1",
                        "status": "pending",
                        "user_name": "王阿姨",
                        "topic": "最近夜里总醒，想问问怎么调",
                        "created_at": "2026-12-14T01:20:00Z",
                        "unread": 1,
                    ],
                    [
                        "id": "demo-consult-2",
                        "status": "in_progress",
                        "user_name": "张叔叔",
                        "topic": "血压 150/95 要不要加药",
                        "created_at": "2026-12-13T09:05:00Z",
                        "unread": 0,
                    ],
                    [
                        "id": "demo-consult-3",
                        "status": "closed",
                        "user_name": "刘奶奶",
                        "topic": "术后饮食注意什么",
                        "created_at": "2026-12-11T03:40:00Z",
                        "unread": 0,
                    ],
                ],
                "total": 3,
            ]
        }
        return [:]
    }
}
