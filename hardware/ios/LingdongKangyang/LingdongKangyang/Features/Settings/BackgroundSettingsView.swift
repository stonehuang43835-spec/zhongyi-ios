import SwiftUI
import UserNotifications
#if canImport(UIKit)
import UIKit
#endif

/// 后台监测与自启动（iOS）——对齐 Android `BackgroundSettingsActivity`（190 行）。
///
/// **平台差异（必须如实说明，不得照抄 Android 文案）**：
/// Android 的「自启动 / 电池优化白名单 / 厂商自启动管理」在 iOS **没有对应机制**：
/// iOS 用「后台 App 刷新 + 定位权限（始终）+ 蓝牙后台模式」来保证穿戴同步与位置上报。
/// 因此本页保留 Android 的**信息结构与三段引导**，但把每一步换成 iOS 真实可行的动作，
/// 并明确告知「iOS 不支持自启动」，避免给出无法执行的指引。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct BackgroundSettingsView: View {
    @EnvironmentObject private var session: SessionStore
    @AppStorage("sedentary_reminder_enabled") private var sedentaryEnabled = true
    @AppStorage("sedentary_voice_enabled") private var sedentaryVoice = false

    @State private var notificationsAllowed = false
    @State private var backgroundRefresh = false

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(
                        eyebrow: L10n.t("background.eyebrow", session.language),
                        title: L10n.t("background.title", session.language),
                        subtitle: L10n.t("background.intro", session.language))

                    HeroCard {
                        VStack(alignment: .leading, spacing: 6) {
                            statusLine(L10n.t("background.notifications", session.language),
                                       notificationsAllowed
                                       ? L10n.t("background.allowed", session.language)
                                       : L10n.t("background.notAllowed", session.language))
                            statusLine(L10n.t("background.bgRefresh", session.language),
                                       backgroundRefresh
                                       ? L10n.t("background.allowed", session.language)
                                       : L10n.t("background.notAllowed", session.language))
                            statusLine(L10n.t("background.autoStart", session.language),
                                       L10n.t("background.autoStartUnsupported", session.language))

                            Divider().overlay(Tokens.border).padding(.vertical, 4)

                            // 久坐提醒（对齐 Android SedentaryReminder 两个开关）
                            Text(L10n.t("background.sedentary.desc", session.language))
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                            Toggle(L10n.t("background.sedentary.enabled", session.language),
                                   isOn: $sedentaryEnabled)
                                .font(.system(size: 13))
                                .tint(Tokens.purple)
                            Toggle(L10n.t("background.sedentary.voice", session.language),
                                   isOn: $sedentaryVoice)
                                .font(.system(size: 13))
                                .tint(Tokens.purple)
                                .disabled(!sedentaryEnabled)

                            Divider().overlay(Tokens.border).padding(.vertical, 4)

                            // 三段引导（iOS 真实动作）
                            Text(L10n.t("background.step1", session.language))
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                            PrimaryButton(title: L10n.t("background.openNotifications",
                                                        session.language)) {
                                openNotificationSettings()
                            }

                            Text(L10n.t("background.step2", session.language))
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                            PrimaryButton(title: L10n.t("background.openBackgroundRefresh",
                                                        session.language)) {
                                openAppSettings()
                            }

                            Text(L10n.t("background.step3", session.language))
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                            GhostButton(title: L10n.t("background.openLocationSettings",
                                                      session.language),
                                        icon: "location") {
                                openAppSettings()
                            }

                            Text(L10n.t("background.tips", session.language))
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.muted)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 6)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle(L10n.t("background.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { refreshStatus() }
    }

    private func statusLine(_ label: String, _ value: String) -> some View {
        Text(label + "：" + value)
            .font(.system(size: 12))
            .foregroundStyle(Tokens.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// 读取真实状态（通知授权 / 后台刷新），不使用假值。
    private func refreshStatus() {
        // 后台 App 刷新：系统级开关无法直接读取，用 UIApplication 的可用性 + 本地记录近似。
        backgroundRefresh = UIApplication.shared.backgroundRefreshStatus == .available
        // 通知授权：异步查询，未授权时如实显示「未允许」。
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            Task { @MainActor in
                notificationsAllowed = settings.authorizationStatus == .authorized
                    || settings.authorizationStatus == .provisional
            }
        }
    }

    private func openNotificationSettings() {
        guard let url = URL(string: UIApplication.openNotificationSettingsURLString) else {
            openAppSettings()
            return
        }
        UIApplication.shared.open(url)
    }

    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
