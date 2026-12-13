import SwiftUI

/// 自定义唤醒词（iOS）——逐字对齐 Android `WakePhraseActivity`（131 行）。
///
/// 内容：说明 → 唤醒守护提示 → 「重新锁定唤醒」→ 自定义唤醒词 → 自定义结束语 →
/// 「恢复默认」→ 「保存唤醒词」。
///
/// 关键规则（来自根 AGENTS.md P0-5）：
/// 语音说「结束/退下」**只结束本轮对话，不关闭常驻唤醒**；
/// 唤醒只能在通知栏或本页显式操作关闭。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct WakePhraseView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var wake = ""
    @State private var end = ""
    @State private var status = ""
    @State private var statusIsError = false

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    PageHeader(
                        eyebrow: L10n.t("wake.eyebrow", session.language),
                        title: L10n.t("wake.title", session.language))

                    Text(status.isEmpty
                         ? L10n.t("wake.intro", session.language)
                         : status)
                        .font(.system(size: 12))
                        .foregroundStyle(statusIsError ? Tokens.hermes : Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)
                        .padding(.bottom, 8)

                    // 唤醒守护（P0：语音结束语不得关闭常驻唤醒）
                    Text(L10n.t("wake.guard", session.language))
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.purple)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 6)

                    GhostButton(title: L10n.t("wake.relock", session.language),
                                icon: "lock.shield") {
                        relock()
                    }

                    fieldLabel(L10n.t("wake.wake.label", session.language),
                               L10n.t("wake.wake.hint", session.language))
                    InputField(placeholder: L10n.t("wake.wake.default", session.language),
                               text: $wake)

                    fieldLabel(L10n.t("wake.end.label", session.language),
                               L10n.t("wake.end.hint", session.language))
                    InputField(placeholder: L10n.t("wake.end.default", session.language),
                               text: $end)

                    GhostButton(title: L10n.t("wake.reset", session.language),
                                icon: "arrow.counterclockwise") {
                        wake = WakePhraseStore.defaultWake
                        end = WakePhraseStore.defaultEnd
                    }
                    .padding(.top, 10)

                    PrimaryButton(title: L10n.t("wake.save", session.language)) {
                        Task { await savePhrase() }
                    }
                    .padding(.top, 16)
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle(L10n.t("wake.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            wake = WakePhraseStore.shared.wake
            end = WakePhraseStore.shared.end
            await WakePhraseStore.shared.syncFromServer(token: session.token,
                                                        language: session.language)
            wake = WakePhraseStore.shared.wake
            end = WakePhraseStore.shared.end
        }
    }

    /// 字段标签（对齐 Android `fieldLabel`：标题 + 换行提示，13 bold，上 14 下 6）。
    private func fieldLabel(_ title: String, _ hint: String) -> some View {
        Text(title + "\n" + hint)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(Tokens.ink)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 14)
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 重新锁定唤醒（对齐 Android `applyWakeLockPolicy` + `setEnabled(true)` + `ensureStarted`）。
    private func relock() {
        WakeWordService.shared.startIfPossible()
        status = L10n.t("wake.relocked", session.language)
        statusIsError = false
    }

    /// 保存（校验：唤醒词/结束语各至少 2 个字）。
    private func savePhrase() async {
        let wakeValue = wake.trimmingCharacters(in: .whitespacesAndNewlines)
        let endValue = end.trimmingCharacters(in: .whitespacesAndNewlines)
        guard wakeValue.count >= 2 else {
            status = L10n.t("wake.wakeTooShort", session.language)
            statusIsError = true
            return
        }
        guard endValue.count >= 2 else {
            status = L10n.t("wake.endTooShort", session.language)
            statusIsError = true
            return
        }
        WakePhraseStore.shared.save(wake: wakeValue, end: endValue)
        await WakePhraseStore.shared.saveToServer(token: session.token,
                                                   language: session.language)
        status = L10n.t("wake.saved", session.language)
            + "：" + L10n.t("wake.wake.label", session.language) + "「" + WakePhraseStore.shared.wake + "」"
            + "，" + L10n.t("wake.end.label", session.language) + "「" + WakePhraseStore.shared.end + "」"
        statusIsError = false
    }
}
