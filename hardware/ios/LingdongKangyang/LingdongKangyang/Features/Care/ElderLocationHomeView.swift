import SwiftUI

/// 外出定位入口（iOS）——逐字对齐 Android `ElderLocationHomeActivity`（109 行）。
///
/// 2026-12-06 用户要求：我的 → 外出定位 → 两个菜单（外出设置 / 外出记录），
/// 记录要能按日期看轨迹，而不是只有「离家多少米」。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct ElderLocationHomeView: View {
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    PageHeader(
                        eyebrow: L10n.t("loc.home.eyebrow", session.language),
                        title: L10n.t("loc.home.title", session.language))

                    Text(L10n.t("loc.home.intro", session.language))
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 12)

                    HeroCard {
                        VStack(spacing: 0) {
                            row(icon: "mappin.and.ellipse", tint: Tokens.purple,
                                title: "loc.home.settings", desc: "loc.home.settings.desc",
                                destination: AnyView(ElderLocationSettingsView()))
                            Divider().overlay(Tokens.border)
                            row(icon: "point.topleft.down.to.point.bottomright.curvepath",
                                tint: Tokens.green,
                                title: "loc.home.records", desc: "loc.home.records.desc",
                                destination: AnyView(ElderLocationRecordsView()))
                        }
                    }
                    .padding(.top, 4)

                    Text(L10n.t("loc.home.note", session.language))
                        .font(.system(size: 9))
                        .foregroundStyle(Tokens.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 12)
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
        }
        .navigationTitle(L10n.t("loc.home.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// 行：图标圆（40×40、lavender 底）+ 标题 13 bold + 说明 9 sub + chevron 16。
    private func row(icon: String, tint: Color, title: String, desc: String,
                     destination: AnyView) -> some View {
        NavigationLink {
            destination
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundStyle(tint)
                    .frame(width: 40, height: 40)
                    .background(Tokens.lavender)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t(title, session.language))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                    Text(L10n.t(desc, session.language))
                        .font(.system(size: 9))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.muted)
            }
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
