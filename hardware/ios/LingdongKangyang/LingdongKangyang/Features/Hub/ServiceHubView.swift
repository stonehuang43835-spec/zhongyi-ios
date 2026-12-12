import SwiftUI

struct ServiceHubView: View {
    @EnvironmentObject private var session: SessionStore
    /// 当前 tab（用于「我的康养」页内的「去问询」跳转；0=首页 1=记录 2=问询 3=我的）。
    @State private var tab: Int = 0

    private var groups: [(String, [(String, String, AnyView)])] {
        [
            ("我的康养", [
                // 2026-12-13：MyCareView 此前写好但全仓 0 引用（死页），
                // 补入口后与 Android MyCareActivity 对齐。
                ("我的康养", "heart.circle", AnyView(MyCareView(tab: $tab, onVoice: {}))),
                ("健康状态", "heart.text.square", AnyView(HealthStatusLoaderView())),
                ("完整档案", "archivebox", AnyView(HealthArchiveView())),
                ("记录中心", "list.bullet.rectangle", AnyView(RecordsCenterView())),
                ("舌象记录", "camera.macro", AnyView(TongueView())),
                ("康养关怀", "heart.text.square", AnyView(CareHubView())),
                ("今日首检", "camera.viewfinder", AnyView(FirstCheckView())),
                ("目标与任务", "target", AnyView(GoalsTasksView())),
                ("今日日报", "doc.plaintext", AnyView(DailyReportView())),
                ("今日方案", "list.clipboard", AnyView(DailyGuidanceView()))
            ]),
            ("问询与康养", [
                ("康养教练", "stethoscope", AnyView(CoachesView())),
                ("我的咨询", "bubble.left.and.bubble.right", AnyView(CoachConsultationsView())),
                ("临床工具", "cross.case", AnyView(ClinicalToolsView())),
                ("专业会诊", "person.2.badge.gearshape", AnyView(EscalationsView())),
                ("女性健康", "heart.text.square", AnyView(WomenHealthView())),
                ("家庭", "person.2", AnyView(FamilyView())),
                ("预警", "bell", AnyView(AlertsView()))
            ]),
            ("安全与隐私", [
                ("会员与额度", "crown", AnyView(MembershipView())),
                ("设备与数据", "externaldrive", AnyView(DevicesView())),
                ("隐私与数据", "lock.shield", AnyView(PrivacyView())),
                ("后台监测", "bell.badge", AnyView(MonitorSettingsView())),
                ("知情同意", "checkmark.shield", AnyView(ConsentView())),
                ("关于", "info.circle", AnyView(AboutView()))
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
                                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                                    ForEach(Array(group.1.enumerated()), id: \.offset) { _, item in
                                        NavigationLink { item.2 } label: {
                                            VStack(spacing: 6) {
                                                IconCircle(systemName: item.1)
                                                Text(item.0)
                                                    .font(.system(size: 12))
                                                    .foregroundStyle(Tokens.ink)
                                                    .lineLimit(1)
                                            }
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
