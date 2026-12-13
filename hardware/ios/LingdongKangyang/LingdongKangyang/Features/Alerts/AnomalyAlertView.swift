import SwiftUI

/// 健康异常强提醒（iOS）——逐字对齐 Android `AnomalyAlertActivity`（119 行）。
///
/// Android 用 `setShowWhenLocked` + `setTurnScreenOn` 让页面在锁屏上弹出；
/// iOS 的对应做法是 **本地通知 + `.criticalAlert`/`.timeSensitive` 打断**，再由用户点通知进入本页。
/// 本页承载 Android 的展示内容：eyebrow / 标题 / 风险徽标 / 大数值 / 说明 / 免责 / 两个动作。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct AnomalyAlertView: View {
    let metric: String
    let label: String
    let value: String
    let message: String
    let level: String

    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss

    /// 风险等级配色（对齐 Android `RiskStyle.fromLevelText` + `textColor`）。
    private var riskTone: Color {
        let text = level.lowercased()
        if text.contains("重度") || text.contains("严重") || text.contains("severe") {
            return Tokens.hermes
        }
        if text.contains("中度") || text.contains("中") || text.contains("moderate") {
            return Tokens.hermes
        }
        if text.contains("轻度") || text.contains("偏") || text.contains("mild") {
            return Tokens.purpleDeep
        }
        return Tokens.ink
    }

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 0)
                Text(L10n.t("anomaly.eyebrow", session.language))
                    .font(.system(size: 12, weight: .bold))
                    .tracking(2.4)
                    .foregroundStyle(riskTone)
                Text(L10n.t("anomaly.title", session.language) + " · " + label)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(riskTone)
                    .padding(.top, 12)
                    .fixedSize(horizontal: false, vertical: true)

                if !level.trimmingCharacters(in: .whitespaces).isEmpty {
                    Text(level)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(riskTone)
                        .clipShape(Capsule())
                        .padding(.top, 6)
                }

                Text(value)
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(riskTone)
                    .padding(.top, 12)
                    .fixedSize(horizontal: false, vertical: true)

                Text(message)
                    .font(.system(size: 16))
                    .foregroundStyle(Color(hex: 0x4A4A5A))
                    .lineSpacing(6)
                    .padding(.top, 12)
                    .fixedSize(horizontal: false, vertical: true)

                Text(L10n.t("anomaly.note", session.language))
                    .font(.system(size: 12))
                    .foregroundStyle(Color(hex: 0x8A87A0))
                    .padding(.top, 24)
                    .fixedSize(horizontal: false, vertical: true)

                PrimaryButton(title: L10n.t("anomaly.ack", session.language)) {
                    dismiss()
                }
                .padding(.top, 24)

                GhostButton(title: L10n.t("anomaly.detail", session.language),
                            icon: "chart.line.uptrend.xyaxis") {
                    openDetail()
                }
                .padding(.top, 12)

                Spacer(minLength: 0)
            }
            .padding(24)
        }
        .interactiveDismissDisabled(false)
    }

    /// 对齐 Android：关闭当前提醒后再进入指标详情。
    private func openDetail() {
        // iOS 侧通过 NavigationLink 承载；此处以草稿提示转交问询页，避免嵌套导航冲突。
        session.pendingChatPrompt = L10n.t("anomaly.detailPrompt", session.language) + label + " " + value
        dismiss()
    }
}
