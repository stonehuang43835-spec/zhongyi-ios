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

    /// 2026-12-13（IDENT-003）PATCH：成员/档案的局部更新。
    /// 与 Android（`api.patch`）、Harmony（`patchMember`）同一后端契约。
    private func patch(_ path: String, _ body: [String: Any] = [:]) async throws -> Any {
        try await APIClient.payload(path, method: "PATCH", body: body, token: token, language: language)
    }

    /// 2026-12-13（IDENT-003）更新成员个人信息。
    ///
    /// - Parameter idNo: 身份证号**原文**。服务端会做 18 位 + GB11643 校验码校验、
    ///   全局唯一性校验，然后只存加盐哈希与脱敏值，**不回传、不写日志**。
    ///   传 nil 表示不改身份证。
    /// - Parameter nationality: 国籍（CN / CN-HMT / OTHER），nil 表示不改。
    /// - Parameter city: 常驻地城市，nil 表示不改。
    ///
    /// 身份证是身份的**唯一主键**（手机号可变、身份证不变），换手机号时
    /// 只要身份证一致就仍是同一人的数据。
    func updateMember(
        memberId: String,
        name: String? = nil,
        relation: String? = nil,
        gender: String? = nil,
        birthDate: String? = nil,
        phone: String? = nil,
        bloodType: String? = nil,
        idNo: String? = nil,
        nationality: String? = nil,
        city: String? = nil
    ) async throws -> [String: Any] {
        var body: [String: Any] = [:]
        if let v = name { body["name"] = v }
        if let v = relation { body["relation"] = v }
        if let v = gender { body["gender"] = v }
        if let v = birthDate { body["birth_date"] = v }
        if let v = phone { body["phone"] = v }
        if let v = bloodType { body["blood_type"] = v }
        if let v = idNo, !v.isEmpty { body["id_no"] = v.uppercased() }
        if let v = nationality { body["nationality"] = v }
        if let v = city { body["city"] = v }
        return APIClient.dict(try await patch("/api/v1/records/members/\(memberId)", body))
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
    func healthOverviewAi(memberId: String, refresh: Bool = false) async throws -> [String: Any] {
        let flag = refresh ? "&refresh=true" : ""
        return APIClient.dict(try await get("/api/v1/records/members/\(memberId)/health-overview/ai?lang=\(language)\(flag)"))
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
