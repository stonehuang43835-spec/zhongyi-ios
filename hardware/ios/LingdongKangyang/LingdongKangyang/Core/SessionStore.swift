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

    /// 账号角色（对齐 Android `SessionStore.saveRole`）：`user` = 康养用户，`coach` = 康养师。
    ///
    /// 2026-12-13 iOS 一致性：Android 登录页有「康养师登录」入口，成功后进入
    /// `CoachMainActivity` 工作台；iOS 此前没有角色概念，等于专业端整体缺失。
    @Published var role: String = "user" {
        didSet { defaults.set(role, forKey: Keys.role) }
    }

    var isCoach: Bool { role == "coach" }

    var isLoggedIn: Bool { token?.isEmpty == false }
    var api: HealthAPI { HealthAPI(token: token ?? "", language: language) }

    /// 2026-12-15（第 140 轮）：通过家庭邀请码注册、等待创建者审核。
    /// 为真时 RootView 只显示 PendingApprovalView（对齐 Android
    /// `SessionStore.setFamilyApprovalPending`）。
    @Published var familyApprovalPending: Bool = false

    private let defaults = UserDefaults.standard
    private enum Keys {
        static let token = "session.token"
        static let memberId = "session.member_id"
        static let familyId = "session.family_id"
        static let language = "session.language"
        static let conversationId = "session.conversation_id"
        static let role = "session.role"
        // 2026-12-15（第 140 轮）：家庭邀请注册待审核标记
        static let familyApprovalPending = "session.family_approval_pending"
    }

    private init() {
        token = defaults.string(forKey: Keys.token)
        memberId = defaults.string(forKey: Keys.memberId)
        familyId = defaults.string(forKey: Keys.familyId)
        conversationId = defaults.string(forKey: Keys.conversationId)
        language = defaults.string(forKey: Keys.language) ?? "zh-CN"
        role = defaults.string(forKey: Keys.role) ?? "user"
        familyApprovalPending = defaults.bool(forKey: Keys.familyApprovalPending)
        if DemoMode.isEnabled {
            token = "demo"
            memberId = DemoMode.memberId
            familyId = DemoMode.familyId
            // 2026-12-14 XCUITest 实测发现的严重串味 bug：
            // `-demoRoute coachworkbench` 把 role 设为 coach 后会被持久化，
            // 后续 `-demoRoute medication` 启动时仍读到 coach，
            // 于是**用户端页面被渲染成了专业端工作台**
            // （可访问性树实证：medication 路由下出现「李静/已认证/工作台概览」）。
            //
            // 修法：demo 模式下 role **完全由当前路由决定**，不读持久化值。
            role = (DemoMode.route?.hasPrefix("coach") == true) ? "coach" : "user"
        }
    }

    /// 康养师登录（对齐 Android `LoginActivity` 的 coach 分支）。
    ///
    /// 后端契约：`POST /api/v1/professional/login`，请求体是 `UserLogin`（字段 **email** + password），
    /// 响应用 `AuthResponse`；随后 `GET /api/v1/professional/me` 取 `real_name`。
    /// 与 Android 一致：拉 me 失败也允许进入工作台，由工作台自行处理 401。
    func loginAsCoach(account: String, password: String) async throws {
        let payload = try await APIClient.payload(
            "/api/v1/professional/login",
            method: "POST",
            body: ["email": account, "password": password],
            language: language)
        let data = APIClient.dict(payload)
        let accessToken = data.str("access_token") ?? data.str("token") ?? ""
        guard !accessToken.isEmpty else {
            throw APIClient.Failure.payload(
                L10n.t("coach.login.noToken", language))
        }
        token = accessToken
        role = "coach"
        defaults.set(accessToken, forKey: Keys.token)
        defaults.set("coach", forKey: Keys.role)

        if let me = try? await APIClient.payload(
            "/api/v1/professional/me", token: accessToken, language: language) {
            let profile = APIClient.dict(me)
            let realName = profile.str("real_name") ?? profile.str("username") ?? account
            displayName = realName.isEmpty ? account : realName
        } else {
            displayName = account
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
        try await adoptToken(accessToken)
    }

    /// 保存登录凭证并拉取成员信息。
    ///
    /// 2026-12-15（第 129 轮）：从 `performLogin` 抽出，
    /// 供短信验证码登录（`/api/v1/users/sms/login`）复用，避免两处逻辑漂移。
    func adoptToken(_ accessToken: String) async throws {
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


    /// 设置/清除「家庭邀请注册待审核」标记（对齐 Android
    /// `SessionStore.setFamilyApprovalPending`）。
    func setFamilyApprovalPending(_ pending: Bool) {
        familyApprovalPending = pending
        defaults.set(pending, forKey: Keys.familyApprovalPending)
    }

    func logout() {
        token = nil
        familyApprovalPending = false
        memberId = nil
        familyId = nil
        conversationId = nil
        role = "user"
        defaults.removeObject(forKey: Keys.token)
        defaults.removeObject(forKey: Keys.memberId)
        defaults.removeObject(forKey: Keys.familyId)
        defaults.removeObject(forKey: Keys.conversationId)
        defaults.removeObject(forKey: Keys.role)
        defaults.removeObject(forKey: Keys.familyApprovalPending)
    }
}
