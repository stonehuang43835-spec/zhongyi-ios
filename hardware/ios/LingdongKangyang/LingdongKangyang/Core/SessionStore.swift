import Foundation

/// 会话与账号语言。TODO(上线前)：token 改存 Keychain。
@MainActor
final class SessionStore: ObservableObject {
    static let shared = SessionStore()

    @Published var token: String?
    @Published var memberId: String?
    @Published var familyId: String?
    @Published var displayName: String = ""
    @Published var language: String = "zh-CN"
    /// 当前问询会话 id：持久化，冷启动/视图重建后仍能带上下文。
    @Published var conversationId: String? {
        didSet {
            if let conversationId, !conversationId.isEmpty {
                defaults.set(conversationId, forKey: Keys.conversationId)
            } else {
                defaults.removeObject(forKey: Keys.conversationId)
            }
        }
    }
    /// 跨页跳转：指标详情等页面把问题交给问询页。
    @Published var pendingChatPrompt: String?

    var isLoggedIn: Bool { token?.isEmpty == false }
    var api: HealthAPI { HealthAPI(token: token ?? "", language: language) }

    private let defaults = UserDefaults.standard
    private enum Keys {
        static let token = "session.token"
        static let memberId = "session.member_id"
        static let familyId = "session.family_id"
        static let language = "session.language"
        static let conversationId = "session.conversation_id"
    }

    private init() {
        token = defaults.string(forKey: Keys.token)
        memberId = defaults.string(forKey: Keys.memberId)
        familyId = defaults.string(forKey: Keys.familyId)
        conversationId = defaults.string(forKey: Keys.conversationId)
        language = defaults.string(forKey: Keys.language) ?? "zh-CN"
        if DemoMode.isEnabled {
            token = "demo"
            memberId = DemoMode.memberId
            familyId = DemoMode.familyId
        }
    }

    func login(phone: String, password: String) async throws {
        var attempt = 0
        while true {
            do {
                try await performLogin(phone: phone, password: password)
                return
            } catch let error as URLError where attempt < 2 && Self.retryableURLError(error) {
                attempt += 1
                try? await Task.sleep(nanoseconds: UInt64(attempt) * 1_200_000_000)
            } catch let APIClient.Failure.http(code, _) where attempt < 2 && (502...504).contains(code) {
                attempt += 1
                try? await Task.sleep(nanoseconds: UInt64(attempt) * 1_200_000_000)
            }
        }
    }

    private static func retryableURLError(_ error: URLError) -> Bool {
        switch error.code {
        case .timedOut, .networkConnectionLost, .cannotConnectToHost, .notConnectedToInternet:
            return true
        default:
            return false
        }
    }

    private func performLogin(phone: String, password: String) async throws {
        let payload = try await APIClient.payload(
            "/api/v1/users/login",
            method: "POST",
            body: ["phone": phone, "password": password],
            language: language
        )
        let data = APIClient.dict(payload)
        guard let accessToken = data.str("access_token"), !accessToken.isEmpty else {
            throw APIClient.Failure.payload(data.str("message") ?? "登录失败，服务未返回登录凭证")
        }
        token = accessToken
        defaults.set(accessToken, forKey: Keys.token)

        let onboarding = APIClient.dict(try await APIClient.payload(
            "/api/v1/onboarding/status", token: accessToken, language: language))
        memberId = onboarding.str("member_id")
        familyId = onboarding.str("family_id")
        defaults.set(memberId, forKey: Keys.memberId)
        defaults.set(familyId, forKey: Keys.familyId)

        if memberId?.isEmpty != false {
            throw APIClient.Failure.payload("账号还没有康养成员档案，请先在安卓/鸿蒙端完成建档")
        }
    }

    func setLanguage(_ code: String) {
        language = code
        defaults.set(code, forKey: Keys.language)
    }

    /// 建档/换机后刷新成员信息。
    func refreshMember() async {
        guard let token, !token.isEmpty else { return }
        guard let payload = try? await APIClient.payload(
            "/api/v1/onboarding/status", token: token, language: language) else { return }
        let data = APIClient.dict(payload)
        memberId = data.str("member_id") ?? memberId
        familyId = data.str("family_id") ?? familyId
        defaults.set(memberId, forKey: Keys.memberId)
        defaults.set(familyId, forKey: Keys.familyId)
    }

    func logout() {
        token = nil
        memberId = nil
        familyId = nil
        conversationId = nil
        defaults.removeObject(forKey: Keys.token)
        defaults.removeObject(forKey: Keys.memberId)
        defaults.removeObject(forKey: Keys.familyId)
        defaults.removeObject(forKey: Keys.conversationId)
    }
}
