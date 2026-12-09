import SwiftUI

/// 我的 · 全功能搜索：按名字/分类过滤，解决 30+ 行菜单靠滚动找入口的问题。
struct ProfileSearchView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var query = ""
    @AppStorage("profile_search_recent") private var recentRaw = ""

    private struct Entry: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let icon: String
        let category: String
        let destination: AnyView
    }

    private var entries: [Entry] {
        let base: [Entry] = [
            Entry(id: "membership", title: "会员充值", subtitle: "套餐与额度", icon: "crown", category: "账号与权益",
                  destination: AnyView(MembershipView())),
            Entry(id: "tokens", title: "额度中心", subtitle: "AI 对话 / 解析 / 解读", icon: "gauge.with.dots.needle.50percent", category: "账号与权益",
                  destination: AnyView(TokenCenterView())),
            Entry(id: "referral", title: "推荐有礼", subtitle: "分享得积分", icon: "gift.fill", category: "账号与权益",
                  destination: AnyView(ReferralView())),

            Entry(id: "archive", title: "健康档案", subtitle: "概览 / 趋势 / 记录", icon: "doc.text.fill", category: "健康档案与计划",
                  destination: AnyView(HealthArchiveView())),
            Entry(id: "records", title: "记录中心", subtitle: "报告 / 文档 / 时间线", icon: "folder.fill", category: "健康档案与计划",
                  destination: AnyView(RecordsCenterView())),
            Entry(id: "disease", title: "我的慢病策略", subtitle: "指标 / 复查 / 红旗", icon: "heart.text.square.fill", category: "健康档案与计划",
                  destination: AnyView(DiseaseStrategyView())),
            Entry(id: "followup", title: "复检计划", subtitle: "复查建议与时间", icon: "calendar.badge.clock", category: "健康档案与计划",
                  destination: AnyView(FollowUpPlanView())),
            Entry(id: "medicine", title: "用药咨询", subtitle: "药名 / 剂量 / 相互作用", icon: "pills.fill", category: "健康档案与计划",
                  destination: AnyView(MedicineConsultView())),
            Entry(id: "kb", title: "我的知识库", subtitle: "私库资料 / 提问", icon: "tray.full.fill", category: "健康档案与计划",
                  destination: AnyView(PrivateKbView())),
            Entry(id: "weekly", title: "本周小结", subtitle: "身体与睡眠回顾", icon: "chart.bar.doc.horizontal.fill", category: "健康档案与计划",
                  destination: AnyView(WeeklyStoryView())),

            Entry(id: "morning", title: "每日问候语", subtitle: "语音开关与时段", icon: "sparkles", category: "语音与设备",
                  destination: AnyView(MorningGreetingSettingsView())),
            Entry(id: "voice", title: "语音机器人", subtitle: "音色 / 离线包 / 唤醒词", icon: "waveform.circle.fill", category: "语音与设备",
                  destination: AnyView(VoiceRobotView())),
            Entry(id: "voiceHistory", title: "语音记录", subtitle: "识别结果 / 转成提醒", icon: "waveform", category: "语音与设备",
                  destination: AnyView(VoiceHistoryView())),
            Entry(id: "dialect", title: "语音与方言", subtitle: "选择更熟悉的说话方式", icon: "globe.asia.australia.fill", category: "语音与设备",
                  destination: AnyView(DialectView())),
            Entry(id: "devices", title: "设备与数据", subtitle: "绑定 / 同步 / 能力", icon: "externaldrive.fill", category: "语音与设备",
                  destination: AnyView(DevicesView())),
            Entry(id: "xiaozhi", title: "语音设备绑定", subtitle: "小智设备配对码", icon: "dot.radiowaves.left.and.right", category: "语音与设备",
                  destination: AnyView(XiaozhiBindView())),
            Entry(id: "robot", title: "灵动机器人", subtitle: "已绑定设备 / 配对扫描", icon: "hifispeaker.fill", category: "语音与设备",
                  destination: AnyView(RobotBindView())),

            Entry(id: "sos", title: "紧急求助", subtitle: "通知家人并拨 120", icon: "exclamationmark.triangle.fill", category: "家人与安全",
                  destination: AnyView(SosView())),
            Entry(id: "checkin", title: "报个平安", subtitle: "起床 / 出门 / 回来 / 平安", icon: "hand.thumbsup.fill", category: "家人与安全",
                  destination: AnyView(CheckInView())),
            Entry(id: "location", title: "老人外出定位", subtitle: "65+ / 每 30 分钟 / 家庭提醒", icon: "location.fill", category: "家人与安全",
                  destination: AnyView(ElderLocationSettingsView())),
            Entry(id: "locationRecords", title: "外出记录", subtitle: "最近 7 天位置与查询", icon: "map.fill", category: "家人与安全",
                  destination: AnyView(ElderLocationRecordsView())),
            Entry(id: "geofence", title: "电子围栏", subtitle: "安全区域与进出提醒", icon: "circle.dashed", category: "家人与安全",
                  destination: AnyView(GeofenceView())),
            Entry(id: "live", title: "家人位置", subtitle: "最近位置 / 实时请求", icon: "location.fill", category: "家人与安全",
                  destination: AnyView(LiveLocationView())),
            Entry(id: "burnout", title: "照护者状态", subtitle: "几道题看看自己累不累", icon: "figure.stand", category: "家人与安全",
                  destination: AnyView(BurnoutView())),
            Entry(id: "scripts", title: "照护话术卡", subtitle: "可以这样说 / 别这样说", icon: "text.bubble.fill", category: "家人与安全",
                  destination: AnyView(CaregiverScriptsView())),

            Entry(id: "consent", title: "知情同意与安全", subtitle: "健康咨询授权", icon: "checkmark.shield.fill", category: "设置与帮助",
                  destination: AnyView(ConsentView())),
            Entry(id: "services", title: "全部服务", subtitle: "工具与入口", icon: "square.grid.2x2.fill", category: "设置与帮助",
                  destination: AnyView(ServiceHubView())),
            Entry(id: "about", title: "关于", subtitle: "版本与政策", icon: "info.circle.fill", category: "设置与帮助",
                  destination: AnyView(AboutView()))
        ]
        return base.map { entry in
            Entry(
                id: entry.id,
                title: ProfileSearchL10n.text("entry.\(entry.id).title", session.language, fallback: entry.title),
                subtitle: ProfileSearchL10n.text("entry.\(entry.id).subtitle", session.language, fallback: entry.subtitle),
                icon: entry.icon,
                category: ProfileSearchL10n.text("cat.\(categoryKey(entry.category))", session.language, fallback: entry.category),
                destination: entry.destination
            )
        }
    }

    private func categoryKey(_ category: String) -> String {
        switch category {
        case "账号与权益": return "account"
        case "健康档案与计划": return "health"
        case "语音与设备": return "voice"
        case "家人与安全": return "family"
        case "设置与帮助": return "settings"
        default: return "other"
        }
    }

    private var filtered: [Entry] {
        let key = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return entries }
        return entries.filter {
            $0.title.localizedCaseInsensitiveContains(key)
                || $0.subtitle.localizedCaseInsensitiveContains(key)
                || $0.category.localizedCaseInsensitiveContains(key)
        }
    }

    var body: some View {
        List {
            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !recent.isEmpty {
                Section(L10n.t("profile.search.recent", session.language)) {
                    ForEach(recent, id: \.self) { entryId in
                        if let item = entries.first(where: { $0.id == entryId }) {
                            NavigationLink {
                                item.destination
                            } label: {
                                Text(item.title)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(Tokens.ink)
                            }
                        }
                    }
                }
            }
            if filtered.isEmpty {
                Section {
                    Text(L10n.t("profile.search.empty", session.language))
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                }
            }
            ForEach(Array(Dictionary(grouping: filtered, by: \.category).keys.sorted()), id: \.self) { category in
                Section(category) {
                    ForEach(filtered.filter { $0.category == category }) { item in
                        NavigationLink {
                            item.destination
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 15))
                                    .foregroundStyle(Tokens.purple)
                                    .frame(width: 30, height: 30)
                                    .background(Tokens.lavender)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(Tokens.ink)
                                    Text(item.subtitle)
                                        .font(.system(size: 11))
                                        .foregroundStyle(Tokens.sub)
                                }
                            }
                        }
                        .simultaneousGesture(TapGesture().onEnded { record(item.id) })
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(L10n.t("profile.search", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: L10n.t("profile.search.hint", session.language))
    }

    private var recent: [String] {
        recentRaw.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
    }

    private func record(_ entryId: String) {
        var items = recent.filter { $0 != entryId }
        items.insert(entryId, at: 0)
        recentRaw = Array(items.prefix(5)).joined(separator: "\n")
    }
}
