import Foundation

/// P0 页面所需的接口封装。路径与 Android/Harmony 完全一致（见 docs/android-full-page-inventory.md）。
/// 复杂结构不写死 Codable：直接返回字典，按字段取值，避免 102 个接口各写一套模型。
struct HealthAPI {
    let token: String
    var language: String = "zh-CN"

    private func get(_ path: String) async throws -> Any {
        try await APIClient.payload(path, token: token, language: language)
    }

    private func post(_ path: String, _ body: [String: Any] = [:]) async throws -> Any {
        try await APIClient.payload(path, method: "POST", body: body, token: token, language: language)
    }

    private func items(_ path: String) async throws -> [[String: Any]] {
        let payload = try await get(path)
        if let dict = payload as? [String: Any] {
            return dict.listOfDicts("items")
        }
        return (payload as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
    }

    // MARK: - 会话 / 档案

    func onboarding() async throws -> [String: Any] { APIClient.dict(try await get("/api/v1/onboarding/status")) }
    func morning() async throws -> [String: Any] { APIClient.dict(try await get("/api/v1/daily-care/morning")) }
    func dossier(memberId: String) async throws -> [String: Any] {
        APIClient.dict(try await get("/api/v1/records/members/\(memberId)"))
    }
    func archive(memberId: String, period: String, refresh: Bool = false) async throws -> [String: Any] {
        let flag = refresh ? "&refresh=true" : ""
        return APIClient.dict(try await get("/api/v1/records/members/\(memberId)/archive?period=\(period)\(flag)"))
    }
    func trends(memberId: String) async throws -> [String: Any] {
        APIClient.dict(try await get("/api/v1/records/members/\(memberId)/trends"))
    }
    func persona(memberId: String) async throws -> [String: Any] {
        APIClient.dict(try await get("/api/v1/records/members/\(memberId)/persona"))
    }

    // MARK: - 健康概览

    func healthOverview(memberId: String, refresh: Bool = false) async throws -> [String: Any] {
        let flag = refresh ? "?refresh=true" : ""
        return APIClient.dict(try await get("/api/v1/records/members/\(memberId)/health-overview\(flag)"))
    }
    func healthOverviewAi(memberId: String) async throws -> [String: Any] {
        APIClient.dict(try await get("/api/v1/records/members/\(memberId)/health-overview/ai?lang=\(language)"))
    }

    // MARK: - 今日

    func dailyGuidance(memberId: String, refresh: Bool = false, slot: Int? = nil) async throws -> [String: Any] {
        var path = "/api/v1/daily-guidance/members/\(memberId)?lang=\(language)"
        if refresh { path += "&refresh=true" }
        if let slot { path += "&slot=\(slot)" }
        return APIClient.dict(try await get(path))
    }
    func remindersToday(memberId: String) async throws -> [String: Any] {
        var path = "/api/v1/reminders/today?lang=\(language)"
        if !memberId.isEmpty { path += "&member_id=\(memberId)" }
        return APIClient.dict(try await get(path))
    }
    func dailyReportToday(memberId: String) async throws -> [String: Any] {
        APIClient.dict(try await get("/api/v1/records/members/\(memberId)/daily-reports/today"))
    }

    // MARK: - 记录

    func checkups(memberId: String) async throws -> [[String: Any]] {
        try await items("/api/v1/records/members/\(memberId)/checkups")
    }
    func documents(memberId: String) async throws -> [[String: Any]] {
        try await items("/api/v1/records/members/\(memberId)/documents")
    }

    /// 重新解析已归档报告（Android `RecordsCenterActivity.reparseReport`）。
    func reparseDocument(id: String) async throws -> [String: Any] {
        APIClient.dict(try await post("/api/v1/records/documents/\(id)/parse"))
    }
    func timeline(memberId: String, limit: Int = 30) async throws -> [[String: Any]] {
        try await items("/api/v1/records/members/\(memberId)/timeline?limit=\(limit)")
    }
    func tongueHistory(page: Int = 1, pageSize: Int = 20) async throws -> [String: Any] {
        APIClient.dict(try await get("/api/v1/tongue/history?page=\(page)&page_size=\(pageSize)"))
    }

    // MARK: - 穿戴

    func wearableSummary(memberId: String, days: Int = 1) async throws -> [String: Any] {
        APIClient.dict(try await get("/api/v1/members/\(memberId)/wearables/summary?days=\(days)"))
    }
    func wearableMetrics(memberId: String, days: Int = 1, limit: Int = 300,
                         metricType: String? = nil) async throws -> [[String: Any]] {
        var path = "/api/v1/members/\(memberId)/wearables/metrics?days=\(days)&limit=\(limit)"
        if let metricType, !metricType.isEmpty,
           let encoded = metricType.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            path += "&metric_type=\(encoded)"
        }
        return try await items(path)
    }
    func wearableDaily(memberId: String, metricType: String, days: Int = 1) async throws -> [[String: Any]] {
        try await items("/api/v1/members/\(memberId)/wearables/daily?metric_type=\(metricType)&days=\(days)")
    }

    // MARK: - 目标 / 任务 / 设备 / 会员

    func goals(memberId: String) async throws -> [[String: Any]] {
        try await items("/api/v1/records/members/\(memberId)/goals")
    }
    func tasks(memberId: String) async throws -> [[String: Any]] {
        try await items("/api/v1/records/members/\(memberId)/tasks")
    }
    func devices(memberId: String) async throws -> [[String: Any]] {
        try await items("/api/v1/devices?member_id=\(memberId)")
    }
    func membershipStatus() async throws -> [String: Any] {
        APIClient.dict(try await get("/api/v1/membership/status"))
    }

    func membershipPlans() async throws -> [String: Any] {
        APIClient.dict(try await get("/api/v1/membership/plans"))
    }
}
