import SwiftUI

struct AboutView: View {
    @EnvironmentObject private var session: SessionStore

    private var version: String {
        let dict = Bundle.main.infoDictionary
        let short = dict?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = dict?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HeroCard {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(Tokens.purple)
                                .frame(width: 52, height: 52)
                                .overlay(Image(systemName: "leaf.fill").foregroundStyle(.white))
                            VStack(alignment: .leading, spacing: 3) {
                                Text("灵动康养云")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(Tokens.ink)
                                Text("版本 \(version)")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.sub)
                            }
                            Spacer()
                        }
                    }

                    HeroCard {
                        VStack(spacing: 0) {
                            row("安装与更新", "iOS 通过 App Store", destination: AnyView(InstallGuideView()))
                            Divider().background(Tokens.border)
                            row("专业端说明", "运营功能不在本 App", destination: AnyView(ProfessionalNoticeView()))
                            Divider().background(Tokens.border)
                            row("隐私政策", "数据收集与使用", destination: AnyView(LegalView(document: LegalLibrary.privacy)))
                            Divider().background(Tokens.border)
                            row("用户协议", "服务定位与边界", destination: AnyView(LegalView(document: LegalLibrary.terms)))
                            Divider().background(Tokens.border)
                            row(L10n.t("profile.privacy", session.language), "导出 / 删除", destination: AnyView(PrivacyView()))
                            Divider().background(Tokens.border)
                            row("知情同意", "健康咨询授权", destination: AnyView(ConsentView()))
                            Divider().background(Tokens.border)
                            row(L10n.t("profile.monitor", session.language), "久坐与提醒设置", destination: AnyView(MonitorSettingsView()))
                        }
                    }

                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionTitle(title: "关于升级")
                            Text("iOS 版本通过 App Store 更新；安卓/鸿蒙使用各自的应用内更新通道。")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Text("本应用为康养陪伴辅助工具，不提供诊断、处方或替代就诊服务。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
        }
        .navigationTitle("关于")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ title: String, _ subtitle: String, destination: AnyView) -> some View {
        NavigationLink { destination } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 15)).foregroundStyle(Tokens.ink)
                    Text(subtitle).font(.system(size: 11)).foregroundStyle(Tokens.sub)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 11)).foregroundStyle(Tokens.sub.opacity(0.6))
            }
            .padding(.vertical, 12)
        }
        .buttonStyle(.plain)
    }
}
