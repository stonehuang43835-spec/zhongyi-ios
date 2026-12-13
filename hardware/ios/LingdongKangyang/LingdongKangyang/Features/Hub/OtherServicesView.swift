import SwiftUI

/// 「我的 → 其他」二级菜单（iOS）——逐字对齐 Android `OtherServicesActivity`（138 行）。
///
/// Android 结构：4 个分区（照护与家人 / 健康与记录 / 语音与辅助 / 设置与授权）+ 14 个入口，
/// 每个入口是「图标圆 + 标题 + 说明 + chevron」卡片。本页 1:1 复刻分区与文案。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct OtherServicesView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var showSafetyBoundary = false
    @State private var showEmergency = false
    @State private var childMode = false

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    PageHeader(
                        eyebrow: L10n.t("other.eyebrow", session.language),
                        title: L10n.t("other.title", session.language))
                    Text(L10n.t("other.subtitle", session.language))
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)

                    // 分区 1：照护与家人
                    section(L10n.t("other.section.care", session.language))
                    row(.init(icon: "square.and.arrow.up", tint: Tokens.hermes,
                              title: "other.shareCard.title", desc: "other.shareCard.desc")) {
                        PushRoute(ShareCardView())
                    }
                    row(.init(icon: "heart.text.square", tint: Tokens.hermes,
                              title: "other.scripts.title", desc: "other.scripts.desc")) {
                        PushRoute(CaregiverScriptsView())
                    }
                    row(.init(icon: "shield.lefthalf.filled", tint: Tokens.purple,
                              title: "other.burnout.title", desc: "other.burnout.desc")) {
                        PushRoute(BurnoutView())
                    }
                    row(.init(icon: "person.2.fill", tint: Tokens.green,
                              title: "other.familyCare.title", desc: "other.familyCare.desc")) {
                        PushRoute(FamilyCareView())
                    }
                    row(.init(icon: "phone.badge.waveform", tint: Tokens.hermes,
                              title: "other.emergency.title", desc: "other.emergency.desc")) {
                        showEmergency = true
                    }
                    // 2026-12-13：补齐 Android `UserEscalationActivity`（求助 / 转人工）
                    row(.init(icon: "person.badge.shield.checkmark", tint: Tokens.purple,
                              title: "escalate.title", desc: "escalate.subtitle")) {
                        PushRoute(UserEscalationView())
                    }

                    // 分区 2：健康与记录
                    section(L10n.t("other.section.health", session.language))
                    row(.init(icon: "hand.raised.fill", tint: Tokens.hermes,
                              title: "other.privacy.title", desc: "other.privacy.desc")) {
                        PushRoute(PrivacyView())
                    }
                    row(.init(icon: "chart.bar.doc.horizontal.fill", tint: Tokens.purple,
                              title: "other.weekly.title", desc: "other.weekly.desc")) {
                        PushRoute(WeeklyStoryView())
                    }
                    row(.init(icon: "checkmark.seal.fill", tint: Tokens.green,
                              title: "other.checkIn.title", desc: "other.checkIn.desc")) {
                        PushRoute(CheckInView())
                    }

                    // 分区 3：语音与辅助
                    section(L10n.t("other.section.voice", session.language))
                    row(.init(icon: "bubble.left.and.bubble.right.fill", tint: Tokens.purple,
                              title: "other.dialect.title", desc: "other.dialect.desc")) {
                        PushRoute(DialectView())
                    }
                    row(.init(icon: "figure.child", tint: Tokens.hermes,
                              title: "other.childMode.title",
                              desc: childMode ? "other.childMode.on" : "other.childMode.off")) {
                        toggleChildMode()
                    }

                    // 分区 4：设置与授权
                    section(L10n.t("other.section.settings", session.language))
                    row(.init(icon: "shield.checkerboard", tint: Tokens.hermes,
                              title: "other.safety.title", desc: "other.safety.desc")) {
                        showSafetyBoundary = true
                    }
                    row(.init(icon: "doc.text.magnifyingglass", tint: Tokens.purple,
                              title: "other.consent.title", desc: "other.consent.desc")) {
                        PushRoute(ConsentView())
                    }
                    row(.init(icon: "gearshape.fill", tint: Tokens.purple,
                              title: "other.background.title", desc: "other.background.desc")) {
                        PushRoute(BackgroundSettingsView())
                    }
                    // 2026-12-13：补齐 Android `YcCapabilityProbeActivity`（只读能力探测）
                    row(.init(icon: "antenna.radiowaves.left.and.right", tint: Tokens.purple,
                              title: "probe.title", desc: "probe.intro")) {
                        PushRoute(DeviceCapabilityProbeView())
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
        }
        .navigationTitle(L10n.t("other.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { childMode = ChildModeStore.isEnabled }
        // 安全边界说明（对齐 Android showSafetyBoundary）
        .alert(L10n.t("other.safety.title", session.language),
               isPresented: $showSafetyBoundary) {
            Button(L10n.t("common.confirm", session.language), role: .cancel) {}
        } message: {
            Text(L10n.t("other.safety.body", session.language))
        }
        // 紧急求助（对齐 Android EmergencyActions.show）
        .confirmationDialog(L10n.t("other.emergency.title", session.language),
                            isPresented: $showEmergency, titleVisibility: .visible) {
            Button(L10n.t("other.emergency.call120", session.language), role: .destructive) {
                if let url = URL(string: "tel://120") { UIApplication.shared.open(url) }
            }
            Button(L10n.t("other.emergency.shareLocation", session.language)) {
                session.pendingChatPrompt = L10n.t("other.emergency.sharePrompt", session.language)
            }
            Button(L10n.t("common.cancel", session.language), role: .cancel) {}
        } message: {
            Text(L10n.t("other.emergency.message", session.language))
        }
    }

    // MARK: 分区标题（对齐 Android section()：11pt bold muted、上 18 下 8）

    private func section(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(Tokens.muted)
            .padding(.leading, 4)
            .padding(.top, 18)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: 行（对齐 Android row()：图标圆 + 标题 13 bold + 说明 10 sub + chevron）

    private struct RowSpec {
        let icon: String
        let tint: Color
        let title: String
        let desc: String
    }

    @ViewBuilder
    private func row<Destination: View>(_ spec: RowSpec,
                                        @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink {
            destination()
        } label: {
            rowLabel(spec)
        }
        .buttonStyle(.plain)
        .padding(.bottom, 8)
    }

    /// 无导航目标的行（开关类 / 弹窗类）。
    private func row(_ spec: RowSpec, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            rowLabel(spec)
        }
        .buttonStyle(.plain)
        .padding(.bottom, 8)
    }

    private func rowLabel(_ spec: RowSpec) -> some View {
        HeroCard {
            HStack(spacing: 12) {
                IconCircle(systemName: spec.icon, tint: spec.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t(spec.title, session.language))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                    Text(L10n.t(spec.desc, session.language))
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.muted)
            }
        }
    }

    /// 儿童模式开关（对齐 Android ChildModeStore.setEnabled + recreate）。
    private func toggleChildMode() {
        let next = !ChildModeStore.isEnabled
        ChildModeStore.isEnabled = next
        childMode = next
    }
}

/// 轻量导航包装：让「行」可以携带目的地而不必在每个 row 里写 NavigationLink。
struct PushRoute<Content: View>: View {
    let content: Content
    init(_ content: Content) { self.content = content }
    var body: some View { content }
}
