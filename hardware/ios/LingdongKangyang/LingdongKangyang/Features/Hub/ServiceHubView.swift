import SwiftUI

/// 全部服务：对齐 Android `ServiceHubActivity`（用户端统一入口）。
///
/// 2026-12-15（第 91 轮）：
/// Android 的 `buildUser()` 分 4 个分组、12 项服务，每项「名称 + 描述」两行。
/// 原 iOS 实现只有名称、3 个分组；本轮补齐描述、拆出「健康管理」分组，
/// 并按 Android 命名对齐（会员中心 / 需要支持与转接 / 邀请家人 / 舌象观察 / 计划与任务）。
///
/// 康养师端（Android `buildCoach()` 的 4 项）不在 iOS 用户端 App 内，故不展示。
struct ServiceHubView: View {
    @EnvironmentObject private var session: SessionStore
    /// 当前 tab（用于「我的康养」页内的「去问询」跳转；0=首页 1=记录 2=问询 3=我的）。
    @State private var tab: Int = 0

    /// (分组名, [(名称, 图标, 描述, 目标视图)])
    private var groups: [(String, [(String, String, String, AnyView)])] {
        [
            ("我的康养", [
                ("我的康养", "heart.circle", "今日状态、关怀与快捷入口",
                 AnyView(MyCareView(tab: $tab, onVoice: {}))),
                ("完善资料", "person.crop.circle.badge.plus",
                 "向导式补齐个人 / 家庭 / 健康信息", AnyView(OnboardingView())),
                ("健康状态", "heart.text.square", "健康分与各项指标解读",
                 AnyView(HealthStatusLoaderView())),
                ("完整档案", "archivebox", "健康档案、指标与时间线",
                 AnyView(HealthArchiveView())),
                ("记录中心", "list.bullet.rectangle",
                 "家庭成员、体检、报告与档案完善", AnyView(RecordsCenterView())),
                ("康养关怀", "heart.text.square", "关怀、节气与随访建议",
                 AnyView(CareHubView())),
                ("面检和舌检", "camera.viewfinder", "每日首次健康自查",
                 AnyView(FirstCheckView())),
                ("关注权重", "target", "设置最需要关注的 6 项指标",
                 AnyView(FocusWeightView(memberId: session.memberId ?? ""))),
                ("今日日报", "doc.plaintext", "今日健康数据汇总",
                 AnyView(DailyReportView())),
                ("今日方案", "list.clipboard", "按时段生成的康养方案",
                 AnyView(DailyGuidanceView())),
                ("会员中心", "crown", "查看套餐、权益与升级",
                 AnyView(MembershipView()))
            ]),
            ("问询与康养", [
                ("舌象观察", "camera.macro",
                 "拍一张舌面照片，生成日常调养参考", AnyView(TongueView())),
                ("康养教练", "stethoscope", "待接咨询、会话与用户档案",
                 AnyView(CoachesView())),
                ("我的咨询", "bubble.left.and.bubble.right",
                 "进入咨询会话并结束咨询", AnyView(CoachConsultationsView())),
                ("临床工具", "cross.case", "分诊、用药、量表与问询",
                 AnyView(ClinicalToolsView())),
                ("需要支持与转接", "person.2.badge.gearshape",
                 "递交转人工 / 安全求助申请", AnyView(EscalationsView())),
                ("女性健康", "heart.text.square", "生理期记录与筛查建议",
                 AnyView(WomenHealthView())),
                ("邀请家人", "person.2", "分享家庭邀请，按人数核定名额",
                 AnyView(FamilyView())),
                ("预警", "bell", "异常指标与风险提醒", AnyView(AlertsView()))
            ]),
            ("健康管理", [
                ("计划与任务", "target", "健康目标、每日任务与完成情况",
                 AnyView(GoalsTasksView())),
                ("设备与数据", "externaldrive", "手环连接、同步与数据",
                 AnyView(DevicesView())),
                ("灵动机器人", "bubble.left.and.text.bubble.right",
                 "扫码绑定、家庭语音设备", AnyView(VoiceRobotView()))
            ]),
            ("安全与隐私", [
                ("隐私与数据", "lock.shield", "导出或删除我的数据",
                 AnyView(PrivacyView())),
                ("后台监测", "bell.badge", "久坐提醒、每日问候与预警",
                 AnyView(MonitorSettingsView())),
                ("知情同意", "checkmark.shield", "查看、接受或撤回同意",
                 AnyView(ConsentView())),
                ("关于", "info.circle", "版本、更新与说明", AnyView(AboutView()))
            ])
        ]
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    PageHeader(eyebrow: "ALL SERVICES", title: "全部服务",
                               subtitle: "健康档案、设备、家庭与专业服务入口。")
                    ForEach(groups, id: \.0) { group in
                        HeroCard {
                            VStack(alignment: .leading, spacing: 12) {
                                SectionTitle(title: group.0)
                                LazyVGrid(columns: [GridItem(.flexible()),
                                                    GridItem(.flexible())],
                                          spacing: 10) {
                                    ForEach(Array(group.1.enumerated()),
                                            id: \.offset) { _, item in
                                        NavigationLink { item.3 } label: {
                                            VStack(spacing: 5) {
                                                IconCircle(systemName: item.1)
                                                Text(item.0)
                                                    .font(.system(size: 12, weight: .medium))
                                                    .foregroundStyle(Tokens.ink)
                                                    .lineLimit(1)
                                                Text(item.2)
                                                    .font(.system(size: 9))
                                                    .foregroundStyle(Tokens.sub)
                                                    .multilineTextAlignment(.center)
                                                    .lineLimit(2)
                                                    .fixedSize(horizontal: false,
                                                               vertical: true)
                                            }
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 6)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
        .navigationTitle("全部服务")
        .navigationBarTitleDisplayMode(.inline)
    }
}
