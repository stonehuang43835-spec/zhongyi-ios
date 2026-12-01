import SwiftUI

struct InstallGuideView: View {
    @Environment(\.openURL) private var openURL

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
                        VStack(alignment: .leading, spacing: 8) {
                            Text("安装与更新")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(Tokens.ink)
                            Text("当前版本 \(version)")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                        }
                    }
                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(title: "iOS 更新方式")
                            bullet("iOS 版本通过 App Store 更新，不提供应用内 APK/HAP 下载。")
                            bullet("打开 App Store 后，在「账户 → 更新」里可以看到新版本。")
                            bullet("安卓与鸿蒙使用各自的应用内更新通道，包体与签名互不通用。")
                        }
                    }
                    GhostButton(title: "打开 App Store", icon: "arrow.up.forward.app") {
                        if let url = URL(string: "https://apps.apple.com/") {
                            openURL(url)
                        }
                    }
                    Text("正式上架后这里会替换为该 App 的商店链接。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
        }
        .navigationTitle("安装与更新")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle().fill(Tokens.purple).frame(width: 6, height: 6).padding(.top, 6)
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct ProfessionalNoticeView: View {
    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HeroCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("专业端与运营功能")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(Tokens.ink)
                        Text("模型配置、知识采集、专业员登录与工单管理属于运营/专业端功能，安卓与鸿蒙也只在专用客户端提供，不在老人使用的 iOS App 内。")
                            .font(.system(size: 14))
                            .foregroundStyle(Tokens.sub)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                HeroCard {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionTitle(title: "iOS 端提供的能力")
                        bullet("家庭与成员、健康档案、指标与趋势")
                        bullet("AI 问询、语音对话、每日准则与日报")
                        bullet("体检/检查报告上传与解读、舌象记录")
                        bullet("教练咨询、专业会诊查看、预警")
                        bullet("会员额度展示（购买走 Apple 内购）")
                    }
                }
                Spacer()
            }
            .padding(16)
        }
        .navigationTitle("专业端说明")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle().fill(Tokens.purple).frame(width: 6, height: 6).padding(.top, 6)
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
