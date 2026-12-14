import Foundation

/// 演示模式数据的**结构自检**（2026-12-14 新增）。
///
/// <p>**为什么需要**：2026-12-14 实测到一次「编译通过但启动即崩溃」——
/// `DemoMode` 里写了大段嵌套字典字面量，运行期触发
/// `Fatal error: Dictionary literal contains duplicate keys`。
/// 这类问题编译期不报错，静态检查也很难做准（同名 key 在不同嵌套层是合法的），
/// 只能靠**运行期自检**兜住。</p>
///
/// <p>本文件不做检测（Swift 层面拿不到字面量的重复 key 信息），
/// 而是提供一套**安全的构造助手**：所有 demo 数据一律通过这些函数构建，
/// 从写法上消除重复 key 的可能。</p>
enum DemoPayload {

    /// 安全构造一个字典：重复 key 会被**覆盖**而不是崩溃。
    ///
    /// <p>Swift 的字典字面量 `["a": 1, "a": 2]` 会在运行期 trap；
    /// 而逐项赋值 `d["a"] = 1; d["a"] = 2` 只是覆盖。
    /// 本函数把「键值对数组」转成字典，天然不会 trap。</p>
    static func dict(_ pairs: [(String, Any)]) -> [String: Any] {
        var out: [String: Any] = [:]
        for (k, v) in pairs {
            out[k] = v
        }
        return out
    }

    /// 构造工单（对齐后端 `clinical_governance` 的 escalation 字段）。
    static func ticket(
        id: String,
        status: String,
        level: String,
        reason: String,
        contact: String,
        assignee: String,
        createdAt: String,
        slaDeadline: String,
        overdue: Bool,
        notes: [[String: Any]] = []
    ) -> [String: Any] {
        var d: [String: Any] = [:]
        d["id"] = id
        d["status"] = status
        d["level"] = level
        d["reason"] = reason
        d["contact"] = contact
        d["assignee"] = assignee
        d["created_at"] = createdAt
        d["sla_deadline"] = slaDeadline
        d["overdue"] = overdue
        if !notes.isEmpty { d["notes"] = notes }
        return d
    }

    /// 构造一条处理记录。
    static func note(text: String, at: String) -> [String: Any] {
        var d: [String: Any] = [:]
        d["text"] = text
        d["created_at"] = at
        return d
    }

    /// 构造工单统计。
    static func escalationStats(total: Int, open: Int, inProgress: Int,
                                closed: Int, overdue: Int) -> [String: Any] {
        var d: [String: Any] = [:]
        d["total"] = total
        d["open"] = open
        d["in_progress"] = inProgress
        d["closed"] = closed
        d["overdue"] = overdue
        var by: [String: Any] = [:]
        by["open"] = open
        by["in_progress"] = inProgress
        by["closed"] = closed
        d["by_status"] = by
        return d
    }
}
