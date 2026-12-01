import SwiftUI

struct LegalDocument: Identifiable {
    let id: String
    let title: String
    let sections: [(String, String)]
}

enum LegalLibrary {
    static let privacy = LegalDocument(
        id: "privacy",
        title: "隐私政策（摘要）",
        sections: [
            ("我们收集什么", "康养必需信息：称呼、性别、出生日期、身高体重、城市，以及你主动上传的体检/检查报告与舌象照片。"),
            ("我们怎么用", "生成个性化康养方案、健康概览与随访提醒；不做广告推送，不向第三方出售数据。"),
            ("健康数据", "默认仅本人与家庭成员可见；AI 解读在服务端生成，传输使用 HTTPS。"),
            ("你的权利", "可在「隐私与数据」页导出或申请删除；删除后跨端一并清除，不可恢复。"),
            ("留存期限", "账户存续期间保留；申请删除后按服务端策略清理备份。"),
            ("联系我们", "完整文本与联系方式以官网公告为准。")
        ]
    )

    static let terms = LegalDocument(
        id: "terms",
        title: "用户协议（摘要）",
        sections: [
            ("服务定位", "灵动康养云是康养陪伴与健康管理辅助工具，不提供诊断、处方或替代就诊。"),
            ("使用边界", "出现胸痛、呼吸困难、意识不清等急症请立即拨打 120 或前往急诊。"),
            ("账号", "一人一号，家庭成员共享家庭空间；请妥善保管登录凭证。"),
            ("AI 生成内容", "AI 建议基于你的档案与数据生成，可能存在偏差，需结合医生意见判断。"),
            ("付费与额度", "iOS 端数字内容通过 Apple 内购提供，退款遵循 Apple 政策。"),
            ("变更", "条款更新会在应用内提示，继续使用视为接受。")
        ]
    )
}

struct LegalView: View {
    let document: LegalDocument

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(document.sections.enumerated()), id: \.offset) { _, section in
                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(section.0)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Tokens.ink)
                                Text(section.1)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    Text("以上为摘要，正式文本以官网发布版本为准。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
        }
        .navigationTitle(document.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
