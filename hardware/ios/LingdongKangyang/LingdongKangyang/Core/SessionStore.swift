import Foundation

/// 最小会话存储。TODO(上线前)：token/refresh_token 改存 Keychain，不能留在 UserDefaults。
@MainActor
final class SessionStore: ObservableObject {
    static let shared = SessionStore()

    @Published var token: String?
    @Published var memberId: String?
    @Published var familyId: String?
    @Published var displayName: String = ""

    private let defaults = UserDefaults.standard
    private enum Keys {
        static let token = "session.token"
        static let memberId = "session.member_id"
        static let familyId = "session.family_id"
    }

    private nonisolated init() {
        token = defaults.string(forKey: Keys.token)
        memberId = defaults.string(forKey: Keys.memberId)
        familyId = defaults.string(forKey: Keys.familyId)
    }

    func login(phone: String, password: String, language: String = "zh-CN") async throws {
        let data = try await APIClient.request(
            "/api/v1/users/login",
            method: "POST",
            body: ["phone": phone, "password": password],
            language: language
        )
        let response = try APIClient.decode(LoginResponse.self, from: data)
        token = response.access_token
        defaults.set(response.access_token, forKey: Keys.token)

        if let onboardingData = try? await APIClient.request(
            "/api/v1/onboarding/status",
            token: response.access_token,
            language: language
        ) {
            let status = try? APIClient.decode(OnboardingStatus.self, from: onboardingData)
            memberId = status?.member_id
            familyId = status?.family_id
            defaults.set(status?.member_id, forKey: Keys.memberId)
            defaults.set(status?.family_id, forKey: Keys.familyId)
        }
        if memberId == nil || memberId?.isEmpty == true {
            throw APIError.envelope("账号还没有康养成员档案，请先在安卓/鸿蒙端完成建档")
        }
    }

    func logout() {
        token = nil
        memberId = nil
        familyId = nil
        defaults.removeObject(forKey: Keys.token)
        defaults.removeObject(forKey: Keys.memberId)
        defaults.removeObject(forKey: Keys.familyId)
    }
}
