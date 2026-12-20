import Foundation

/// 2 小时 AI 时段工具：槽位 0...11 对应 00-02 ... 22-24。
enum AiSlot {
    static func current(at date: Date = Date()) -> Int {
        let hour = Calendar.current.component(.hour, from: date)
        return max(0, min(11, hour / 2))
    }

    static func next(after date: Date = Date()) -> Int {
        (current(at: date) + 1) % 12
    }

    static func nextBoundary(after date: Date = Date()) -> Date {
        let cal = Calendar.current
        let hour = cal.component(.hour, from: date)
        let boundaryHour = (hour / 2 + 1) * 2
        let start = cal.startOfDay(for: date)
        if boundaryHour >= 24 {
            return cal.date(byAdding: .day, value: 1, to: start) ?? date
        }
        return cal.date(byAdding: .hour, value: boundaryHour, to: start) ?? date
    }
}

extension Notification.Name {
    /// 2 小时边界到达：已预取下一时段，页面从缓存切换。
    static let aiSlotChanged = Notification.Name("ai.slot.changed")
}

enum AiSlotKind: String {
    case guidance
    case healthOverview = "health_overview"
    case healthOverviewAi = "health_overview_ai"
    case morning
}

/// iOS AI 时段缓存（UserDefaults 存 JSON 字典，按 member + language + slot 隔离）。
/// 与 Android AiSlotCache / Harmony last_known_cache 同语义：当前时段有快照就展示，
/// 不用 10 分钟新鲜度重复触发 AI。
@MainActor
final class AiSlotCache {
    static let shared = AiSlotCache()
    private let defaults = UserDefaults.standard
    private init() {}

    private func key(_ kind: AiSlotKind, _ memberId: String, _ language: String, _ slot: Int) -> String {
        "ai_slot_\(kind.rawValue)_\(memberId)_\(language)_\(slot)"
    }

    func save(_ value: [String: Any], kind: AiSlotKind, memberId: String, language: String, slot: Int) {
        guard !memberId.isEmpty,
              let data = try? JSONSerialization.data(withJSONObject: value) else { return }
        defaults.set(data, forKey: key(kind, memberId, language, slot))
    }

    func get(kind: AiSlotKind, memberId: String, language: String, slot: Int) -> [String: Any]? {
        guard !memberId.isEmpty,
              let data = defaults.data(forKey: key(kind, memberId, language, slot)),
              let obj = try? JSONSerialization.jsonObject(with: data),
              let dict = obj as? [String: Any] else { return nil }
        return dict
    }

    func current(kind: AiSlotKind, memberId: String, language: String,
                 at date: Date = Date()) -> [String: Any]? {
        get(kind: kind, memberId: memberId, language: language, slot: AiSlot.current(at: date))
    }
}
