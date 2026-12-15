import SwiftUI

/// 对照 Android 登录页：品牌标 + 主标题 + 引导文案 + WELCOME BACK 卡（账号/密码/进入按钮/注册入口）+ 页脚说明。
struct LoginView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var phone = ""
    @State private var password = ""
    @State private var loading = false
    @State private var errorText: String?
    @State private var showPassword = false

    private var canSubmit: Bool {
        phone.count >= 6 && password.count >= 6 && !loading
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    brand
                    hero
                    loginCard
                    registerLink
                    footer
                }
                .padding(20)
            }
        }
    }

    private var brand: some View {
        VStack(spacing: 8) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 30))
                .foregroundStyle(.white)
                .frame(width: 72, height: 72)
                .background(Tokens.purple)
                .clipShape(Circle())
            Text("灵动康养云")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Tokens.ink)
            Text("CARE CLOUD")
                .font(.system(size: 11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Tokens.sub)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 24)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("慢慢来，\n今天想聊什么？")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tokens.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("你的康养陪伴空间。记录身体、睡眠与心情，也记录被照顾的每一天。")
                .font(.system(size: 13))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 8)
    }

    private var loginCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("WELCOME BACK")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(Tokens.purple)
                Text("回到你的康养日常")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                TextField("手机号 / 邮箱", text: $phone)
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                    .padding(12)
                    .background(Tokens.background)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                HStack(spacing: 8) {
                    Group {
                        if showPassword {
                            TextField("密码", text: $password)
                        } else {
                            SecureField("密码", text: $password)
                        }
                    }
                    .textContentType(.password)
                    Button {
                        showPassword.toggle()
                    } label: {
                        Image(systemName: showPassword ? "eye.slash" : "eye")
                            .font(.system(size: 15))
                            .foregroundStyle(Tokens.sub)
                    }
                }
                .padding(12)
                .background(Tokens.background)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                if let errorText {
                    Text(errorText)
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.hermes)
                        .fixedSize(horizontal: false, vertical: true)
                }
                PrimaryButton(title: loading ? "登录中…" : L10n.t("login.enter", session.language), enabled: canSubmit) {
                    submit()
                }
            }
        }
    }

    private var registerLink: some View {
        VStack(spacing: 10) {
            NavigationLink {
                RegisterView()
            } label: {
                Text(L10n.t("login.register", session.language))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Tokens.purple)
            }
            // 2026-12-15（第 129 轮）：Android SmsAuthActivity 的「用手机验证码登录 ›」入口。
            // 第 128 轮 84 页功能判定里，短信验证码登录是 3 个真实缺口之一。
            NavigationLink {
                SmsAuthView()
            } label: {
                Text("用手机验证码登录 ›")
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.purpleDeep)
            }
            // 2026-12-13 iOS 一致性：补齐 Android 的「康养师登录」分支
            // （成功后进入 CoachWorkbenchView，对应 Android `CoachMainActivity`）。
            NavigationLink {
                CoachLoginView()
            } label: {
                Text(L10n.t("coach.login.title", session.language))
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.sub)
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("你的数据只用于日常康养陪伴")
            Text("不替代专业判断；如有紧急不适请及时求助")
        }
        .font(.system(size: 11))
        .foregroundStyle(Tokens.sub)
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
        .padding(.top, 6)
    }

    private func submit() {
        errorText = nil
        loading = true
        Task {
            defer { loading = false }
            do {
                try await session.login(phone: phone, password: password)
            } catch {
                errorText = error.localizedDescription
            }
        }
    }
}
