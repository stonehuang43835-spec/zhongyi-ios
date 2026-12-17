import Foundation

/// 康养关怀（与 Android / Web / Harmony 同一后端契约）。
/// 注意：iOS 侧无法在 Windows 编译，本文件为静态实现，需 Xcode/CI 验证。
struct CareAPI {
    let token: String
    let language: String

    func weeklyStory() async throws -> [String: Any] {
        APIClient.dict(try await APIClient.payload(
            "/api/v1/care/weekly-story?days=7", token: token, language: language))
    }

    func checkIn(type: String) async throws -> [String: Any] {
        APIClient.dict(try await APIClient.payload(
            "/api/v1/care/check-in", method: "POST", body: ["type": type],
            token: token, language: language))
    }

    func messages(limit: Int = 20) async throws -> [[String: Any]] {
        let data = APIClient.dict(try await APIClient.payload(
            "/api/v1/care/messages?limit=\(limit)", token: token, language: language))
        return (data["items"] as? [[String: Any]]) ?? []
    }

    func celebrations() async throws -> [[String: Any]] {
        let data = APIClient.dict(try await APIClient.payload(
            "/api/v1/care/celebrations", token: token, language: language))
        return (data["items"] as? [[String: Any]]) ?? []
    }

    func dialect() async throws -> [String: Any] {
        APIClient.dict(try await APIClient.payload(
            "/api/v1/care/dialect", token: token, language: language))
    }

    func saveDialect(_ value: String) async throws -> [String: Any] {
        APIClient.dict(try await APIClient.payload(
            "/api/v1/care/dialect", method: "PUT", body: ["dialect": value],
            token: token, language: language))
    }

    func burnout() async throws -> [String: Any] {
        APIClient.dict(try await APIClient.payload(
            "/api/v1/care/burnout", token: token, language: language))
    }

    func submitBurnout(answers: [String: Int]) async throws -> [String: Any] {
        APIClient.dict(try await APIClient.payload(
            "/api/v1/care/burnout", method: "POST", body: ["answers": answers],
            token: token, language: language))
    }

    func referral() async throws -> [String: Any] {
        APIClient.dict(try await APIClient.payload(
            "/api/v1/care/referral", token: token, language: language))
    }

    func privacy() async throws -> [String: Any] {
        APIClient.dict(try await APIClient.payload(
            "/api/v1/privacy/status", token: token, language: language))
    }

    func withdrawLocation() async throws -> [String: Any] {
        APIClient.dict(try await APIClient.payload(
            "/api/v1/privacy/withdraw", method: "POST", body: ["kind": "location"],
            token: token, language: language))
    }

    func grantLocation() async throws -> [String: Any] {
        APIClient.dict(try await APIClient.payload(
            "/api/v1/privacy/grant", method: "POST", body: ["kind": "location"],
            token: token, language: language))
    }

    func sos(message: String) async throws -> [String: Any] {
        APIClient.dict(try await APIClient.payload(
            "/api/v1/sos", method: "POST", body: ["message": message],
            token: token, language: language))
    }

    func firstCheck(faceBase64: String, tongueBase64: String) async throws -> [String: Any] {
        APIClient.dict(try await APIClient.payload(
            "/api/v1/first-check/analyze", method: "POST",
            body: [
                "face_image": "data:image/jpeg;base64,\(faceBase64)",
                "tongue_image": "data:image/jpeg;base64,\(tongueBase64)",
            ],
            token: token, language: language))
    }

    func firstCheckHistory() async throws -> [[String: Any]] {
        let data = APIClient.dict(try await APIClient.payload(
            "/api/v1/first-check/history?limit=7", token: token, language: language))
        return (data["items"] as? [[String: Any]]) ?? []
    }

    // 2026-12-16 用户需求：首页按日待办（面检和舌检/三餐/复检）与建档后关注权重。
    func todayTasks(memberId: String) async throws -> [String: Any] {
        APIClient.dict(try await APIClient.payload(
            "/api/v1/records/members/\(memberId)/today-tasks",
            token: token, language: language))
    }

    func focusWeights(memberId: String) async throws -> [String: Any] {
        APIClient.dict(try await APIClient.payload(
            "/api/v1/records/members/\(memberId)/focus-weights",
            token: token, language: language))
    }

    func saveFocusWeights(memberId: String, items: [[String: Any]]) async throws -> [String: Any] {
        APIClient.dict(try await APIClient.payload(
            "/api/v1/records/members/\(memberId)/focus-weights",
            method: "PUT", body: ["items": items],
            token: token, language: language))
    }
}
