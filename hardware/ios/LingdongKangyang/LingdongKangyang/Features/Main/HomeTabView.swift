import SwiftUI
import Combine

enum MetricKey: String, CaseIterable {
    case heartRate = "heart_rate"
    case bloodPressure = "blood_pressure"
    case spo2
    case hrv
    case temperature
    case stress
    case sleep
    case steps
    case activeEnergy = "active_energy"
    case distance

    var title: String {
        switch self {
        case .heartRate: return "心率"
        case .bloodPressure: return "血压"
        case .spo2: return "血氧"
        case .hrv: return "HRV"
        case .temperature: return "体温"
        case .stress: return "压力"
        case .sleep: return "睡眠"
        case .steps: return "步数"
        case .activeEnergy: return "卡路里"
        case .distance: return "距离"
        }
    }

    var unit: String {
        switch self {
        case .heartRate: return "bpm"
        case .bloodPressure: return "mmHg"
        case .spo2: return "%"
        case .hrv: return "ms"
        case .temperature: return "℃"
        case .sleep: return "h"
        case .steps: return "步"
        case .activeEnergy: return "kcal"
        case .distance: return "km"
        case .stress: return "分"
        default: return ""
        }
    }

    var icon: String {
        switch self {
        case .heartRate: return "heart.fill"
        case .bloodPressure: return "heart.text.square.fill"
        case .spo2: return "drop.fill"
        case .hrv: return "waveform.path.ecg"
        case .temperature: return "thermometer"
        case .stress: return "bolt.fill"
        case .sleep: return "moon.zzz.fill"
        case .steps: return "figure.walk"
        case .activeEnergy: return "flame.fill"
        case .distance: return "location.fill"
        }
    }

    var tint: Color {
        switch self {
        case .heartRate, .bloodPressure: return Tokens.hermes
        case .spo2: return Tokens.purple
        case .hrv, .sleep: return Tokens.purple
        case .temperature, .stress: return Tokens.hermes
        default: return Tokens.green
        }
    }
}

struct MetricValue {
    let text: String
    let latestAt: String?
    var kind: String? = nil
}

/// 首页健康数据格的一项：10 个固定指标复用 MetricKey，其余走 ExtraMetricCatalog。
struct HomeMetric: Identifiable {
    let id: String
    let title: String
    let unit: String
    let icon: String
    let tint: Color
    let metricKey: MetricKey?
}

struct DemoRoute: Identifiable {
    let id: String
}

struct MainTabView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var tab: Int = DemoMode.initialTab
    @State private var showVoice = false
    @State private var demoRoute: DemoRoute?

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $tab) {
                HomeTabView(tab: $tab) { showVoice = true }
                    .tabItem { Label(L10n.t("tab.today", session.language), systemImage: "house.fill") }.tag(0)
                ChatTabView()
                    .tabItem { Label(L10n.t("tab.chat", session.language), systemImage: "bubble.left.fill") }.tag(1)
                ArchiveTabView()
                    .tabItem { Label(L10n.t("tab.archive", session.language), systemImage: "doc.text.fill") }.tag(2)
                ProfileTabView()
                    .tabItem { Label(L10n.t("tab.profile", session.language), systemImage: "person.fill") }.tag(3)
            }
            .tint(Tokens.purple)
            .onChange(of: session.pendingChatPrompt) { prompt in
                if prompt != nil { tab = 1 }
            }

            if tab != 1 {
                Button {
                    showVoice = true
                } label: {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .background(Tokens.purple)
                        .clipShape(Circle())
                        .shadow(color: Tokens.purple.opacity(0.35), radius: 10, y: 5)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 20)
                .padding(.bottom, 78)
            }
        }
        // 2026-12-13 iOS 一致性：全屏语音问询改用 `VoiceFullView`
        // （对齐 Android `VoiceActivity`：麦克风脉冲 + 快捷建议 + 流式回答 + 播报 +
        //  结束语 + 120 快捷 + 文字模式）。`VoiceSheet` 仅保留实时语音长连接的旧形态。
        .sheet(isPresented: $showVoice) {
            NavigationStack { VoiceFullView() }
        }
        .onReceive(NotificationCenter.default.publisher(for: WakeWordService.triggeredNotification)) { _ in
            showVoice = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .dshOpenRealtimeVoice)) { _ in
            showVoice = true
        }
        .onChange(of: showVoice) { shown in
            if shown {
                WakeWordService.shared.pause()
            } else {
                WakeWordService.shared.resumeIfEnabled()
            }
        }
        .fullScreenCover(item: $demoRoute) { route in
            NavigationStack {
                demoDestination(route.id)
            }
        }
        .task {
            if let value = DemoMode.route, demoRoute == nil {
                demoRoute = DemoRoute(id: value)
            }
        }
    }

    @ViewBuilder
    private func demoDestination(_ route: String) -> some View {
        switch route {
        case "metric": MetricDetailView(metric: .heartRate)
        case "health": HealthStatusLoaderView()
        case "focusweight": FocusWeightView(memberId: DemoMode.memberId)
        case "realtimevoice": VoiceSheet()
        case "unifieduser": ProfileTabView()
        case "voicerobot": VoiceRobotView()
        case "smsauth": SmsAuthView()
        case "permissionsetup": PermissionSetupView()
        case "mycare": MyCareView(tab: .constant(0), onVoice: {})
        case "login": LoginView()
        case "followupplan": FollowUpPlanView()
        case "devicepwdsetup": DevicePwdSetupView(mac: "", deviceId: "demo", deviceName: "演示设备", force: false)
        case "coachregistration": CoachRegistrationView()
        case "diseasestrategy": DiseaseStrategyView()
        case "tongue": TongueView()
        case "membership": MembershipView()
        case "tokens": TokenCenterView()
        case "voicehistory": VoiceHistoryView()
        case "privatekb": PrivateKbView()
        case "medicine": MedicineConsultView()
        case "xiaozhibind": XiaozhiBindView()
        case "pending": PendingApprovalView()
        case "capabilities": DeviceCapabilitiesView()
        case "weekly": WeeklyStoryView()
        case "scripts": CaregiverScriptsView()
        case "dialect": DialectView()
        case "sos": SosView()
        case "checkin": CheckInView()
        case "burnout": BurnoutView()
        case "locationrecords": ElderLocationRecordsView()
        case "geofence": GeofenceView()
        case "livelocation": LiveLocationView()
        case "robotbind": RobotBindView()
        case "family": FamilyView()
        case "device": DevicesView()
        case "records": RecordsCenterView()
        case "coach": CoachesView()
        case "guide": DailyGuidanceView()
        case "register": RegisterView()
        case "onboarding": OnboardingView()
        case "report": DailyReportView()
        case "goals": GoalsTasksView()
        case "join": JoinFamilyView()
        // 2026-12-15（第 170 轮）：就医转介单在 iOS 由 CareHubView 承担，
        // Android 的 ReferralActivity 实际是这个页面（不是「推荐有礼」）。
        case "careHub": CareHubView()
        case "referral": ReferralView()
        case "share": ShareCardView()
        case "history": ConversationHistoryView()
        case "clinical": ClinicalToolsView()
        case "constitutiontest": ConstitutionTestView()
        case "ecg": EcgMeasureView()
        case "firstcheck": FirstCheckView()
        case "women": WomenHealthView()
        case "alerts": AlertsView()
        case "privacy": PrivacyView()
        case "privacysettings": PrivacyConsentView()
        case "monitor": MonitorSettingsView()
        case "voicecommand": VoiceCommandView()
        case "escalations": EscalationsView()
        case "about": AboutView()
        case "hub": ServiceHubView()
        case "avatar": AvatarView()
        case "legal": LegalView(document: LegalLibrary.privacy)
        case "install": InstallGuideView()
        case "archive": HealthArchiveView()
        case "voice": VoiceFullView()
        case "consent": ConsentView()

        // 2026-12-14：本轮新增 19 页的截图路由（供 CI `-demoRoute` 驱动，
        // 否则这些页面永远没有布局证据）。命名与 CI workflow 的 ROUTES 一一对应。
        case "medication": MedicationRecordView()
        // 2026-12-15：提醒设置（全程序 14 类提醒，语音/文字可选）
        case "remindersettings": ReminderSettingsView()
        case "consultationchat": ConsultationChatView(mode: "user", consultationId: "demo-c1")
        case "extrametric": ExtraMetricDetailView(metricType: "met", metricLabel: "MET", metricUnit: "MET")
        case "wearable": WearableNativeView()
        case "otherservices": OtherServicesView()
        case "familycare": FamilyCareView()
        case "background": BackgroundSettingsView()
        case "userescalation": UserEscalationView()
        case "elderlocationhome": ElderLocationHomeView()
        case "anomaly": AnomalyAlertView(metric: "blood_pressure", label: "血压",
                                         value: "168/102", message: "静息复测仍偏高，建议尽快就医评估。",
                                         level: "2 级（中度）")
        case "wakephrase": WakePhraseView()
        case "capabilityprobe": DeviceCapabilityProbeView()
        case "coachlogin": CoachLoginView()
        case "coachworkbench": CoachWorkbenchView()
        case "coachconsultations": CoachConsultationsWorkbenchView()
        case "coachescalations": CoachEscalationsManageView()
        case "coachprofile": CoachProfileEditView()

        default: EmptyState(icon: "questionmark.circle", title: "未知演示页面")
        }
    }
}

/// 首页严格对照 Android `HomeFragment`（careOnly=false，1.5.38x 现行版）：
/// 问候头（头像 / 问候 / 副标题 / 全部服务 / 提醒）→ 天气卡 → 「我的康养」入口
/// → 健康数据卡（电量 / 体质分析 / 更新时间 / 10 项指标 / 提示 / 健康分按钮）→ 今日情况上报卡 → 免责声明。
/// AI 康养 hero、场景 chips、快捷入口属于「我的康养」页（careOnly=true），不在首页重复。
struct HomeTabView: View {
    @Binding var tab: Int
    var onVoice: () -> Void

    @EnvironmentObject private var session: SessionStore

    @State private var morning: [String: Any] = [:]
    @State private var metrics: [String: MetricValue] = [:]
    @State private var supportedMetricIDs: [String] = MetricKey.allCases.map(\.rawValue)
    @State private var metricsExpanded = false
    @State private var dossier: [String: Any] = [:]
    @State private var report: [String: Any] = [:]
    @State private var weather: WeatherInfo?
    @State private var memberName = ""
    @State private var loading = false
    @State private var failure: String?
    @State private var updatedAt = ""
    /// 完整 `types` 字典（供「更多指标」网格，对齐 Android `renderExtraMetrics`）。
    @State private var extraMetricTypes: [String: Any] = [:]
    @State private var batteryText = "--"

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        header
                        HomeWeatherCard(weather: weather, loading: loading)
                        sleepSpotlight
                        homeHero
                        metricsCard
                        TodayTasksView(memberId: session.memberId ?? "")
                        reportCard
                        familyDeviceCard
                        if let failure { Banner(text: failure) }
                        Text("内容用于日常康养参考，不替代专业判断\n如有紧急不适，请立即联系急救或身边可信任的人")
                            .font(.system(size: 9))
                            .foregroundStyle(Tokens.muted)
                            .lineSpacing(3)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 4)
                    }
                    .padding(16)
                    .padding(.bottom, 120)
                }
                .refreshable { await reload(force: true) }
            }
            .toolbar(.hidden, for: .navigationBar)
            .task { await reload(force: false) }
            .onReceive(NotificationCenter.default.publisher(for: .aiSlotChanged)) { _ in
                guard let memberId = session.memberId, !memberId.isEmpty,
                      let cached = AiSlotCache.shared.get(kind: .morning, memberId: memberId,
                                                           language: session.language,
                                                           slot: AiSlot.current()) else { return }
                morning = cached
            }
        }
    }

    // MARK: - 问候头

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(String(memberName.prefix(1)).isEmpty ? "灵" : String(memberName.prefix(1)))
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Tokens.purpleDeep)
                .frame(width: 46, height: 46)
                .background(Tokens.lavender)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(greeting)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            NavigationLink { ServiceHubView() } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16))
                    .foregroundStyle(Tokens.ink)
                    .frame(width: 42, height: 42)
                    .background(Tokens.card)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Tokens.border, lineWidth: 1))
            }
            NavigationLink { GoalsTasksView() } label: {
                Image(systemName: "bell")
                    .font(.system(size: 16))
                    .foregroundStyle(Tokens.ink)
                    .frame(width: 42, height: 42)
                    .background(Tokens.card)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Tokens.border, lineWidth: 1))
            }
        }
    }

    // MARK: - 康养问询 hero（对齐 Android fragment_home heroCard）
    @Environment(\.openURL) private var openURL

    private var scenarioChips: [String] { ["报告看不懂", "身体不舒服", "睡不着", "想找人说说", "测体质", "紧急 · 拨 120"] }

    private var homeHero: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("每日康养")
                .font(.system(size: 11, weight: .medium))
                .tracking(1.3)
                .foregroundStyle(Tokens.purpleDeep)
            Text("今天，想调养\n哪里？")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Tokens.ink)
                .padding(.top, 8)
            Text("看得懂报告 · 判断轻重 · 给居家办法 · 听您说说")
                .font(.system(size: 15))
                .foregroundStyle(Tokens.ink)
                .padding(.top, 8)
            Text("我不开药、不下诊断；急症请拨 120，关键判断听医生的。")
                .font(.system(size: 11))
                .foregroundStyle(Tokens.sub)
                .padding(.top, 6)
            Text("睡眠、饮食、情绪或身体的小不适，说一件就好，我们按康养节奏一步步来。")
                .font(.system(size: 14))
                .foregroundStyle(Tokens.ink)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
            Button {
                session.pendingChatPrompt = "我想做一次康养问询"
                tab = 1
            } label: {
                Text("开始今日康养问询")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .frame(minHeight: 48)
                    .background(Tokens.purple)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 16)
            HStack(spacing: 16) {
                NavigationLink {
                    DailyGuidanceView()
                } label: {
                    Text("查看今日康养方案")
                }
                Button("紧急情况，拨打 120") {
                    if let url = URL(string: "tel://120") { openURL(url) }
                }
            }
            .font(.system(size: 12))
            .foregroundStyle(Tokens.purpleDeep)
            .padding(.top, 6)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(scenarioChips, id: \.self) { chip in
                        Button {
                            if chip.contains("120") {
                                if let url = URL(string: "tel://120") { openURL(url) }
                            } else {
                                session.pendingChatPrompt = chip
                                tab = 1
                            }
                        } label: {
                            Text(chip)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(chip.contains("120") ? Tokens.hermes : Tokens.purpleDeep)
                                .padding(.horizontal, 16)
                                .frame(minHeight: 44)
                                .background(Tokens.card)
                                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Tokens.chipBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.top, 12)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    quickTile("语音问询", icon: "mic.fill") { onVoice() }
                    quickTile("健康档案", icon: "doc.text.fill") { tab = 2 }
                    NavigationLink { GoalsTasksView() } label: { quickTileLabel("今日提醒", icon: "bell.fill") }
                        .buttonStyle(.plain)
                    NavigationLink { FamilyView() } label: { quickTileLabel("家庭", icon: "person.2.fill") }
                        .buttonStyle(.plain)
                    NavigationLink { ServiceHubView() } label: { quickTileLabel("全部服务", icon: "square.grid.2x2.fill") }
                        .buttonStyle(.plain)
                }
            }
            .padding(.top, 14)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [Tokens.card, Tokens.lavender.opacity(0.55)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: Tokens.radius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Tokens.radius, style: .continuous).stroke(Tokens.border, lineWidth: 1))
    }

    private func quickTileLabel(_ title: String, icon: String) -> some View {
        VStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 19))
                .foregroundStyle(Tokens.purple)
                .frame(width: 40, height: 40)
                .background(Tokens.lavender)
                .clipShape(Circle())
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(Tokens.ink)
        }
        .frame(width: 98, height: 100)
        .background(Tokens.card)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Tokens.border, lineWidth: 1))
    }

    private func quickTile(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            quickTileLabel(title, icon: icon)
        }
        .buttonStyle(.plain)
    }


    // MARK: - 健康数据

    @ViewBuilder
    private var sleepSpotlight: some View {
        if let sleep = metrics["sleep"] {
            NavigationLink {
                MetricDetailView(metric: .sleep)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "moon.zzz.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Tokens.purple)
                        .frame(width: 40, height: 40)
                        .background(Tokens.lavender)
                        .clipShape(Circle())
                    VStack(alignment: .leading, spacing: 3) {
                        Text(sleep.kind == "nap" ? L10n.t("sleep.nap", session.language)
                             : (sleep.kind == "night" ? L10n.t("sleep.night", session.language)
                                : L10n.t("sleep.none", session.language)))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Tokens.ink)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(sleep.text)
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(Tokens.ink)
                            Text("h")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                            if let at = sleep.latestAt, !at.isEmpty {
                                Text(Self.shortTime(at))
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.muted)
                            }
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.muted)
                }
                .padding(14)
                .background(Tokens.card)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Tokens.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    private var familyDeviceCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "家人与设备")
                HStack(spacing: 10) {
                    NavigationLink { FamilyView() } label: {
                        statusLink(icon: "person.2.fill", title: "家庭空间", subtitle: "家人 / 邀请 / 位置")
                    }
                    .buttonStyle(.plain)
                    NavigationLink { DevicesView() } label: {
                        statusLink(icon: "externaldrive.fill", title: "设备与数据",
                                   subtitle: batteryText == "--" ? "连接 / 同步 / 电量" : "电量 \(batteryText)")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func statusLink(icon: String, title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.purple)
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tokens.ink)
            }
            Text(subtitle)
                .font(.system(size: 10))
                .foregroundStyle(Tokens.sub)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Tokens.lavender)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var metricsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center) {
                    Text("健康数据")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    Text("电量 \(batteryText)")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.purpleDeep)
                }
                HStack(spacing: 8) {
                    NavigationLink { ConstitutionAnalysisView() } label: {
                        Text("体质分析")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Tokens.purpleDeep)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 28)
                            .background(Tokens.card)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Tokens.chipBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    // 2026-12-13：ConstitutionTestView 此前写好但全仓 0 引用（死页），
                    // 补入口后与 Android ConstitutionTestActivity 对齐。
                    NavigationLink { ConstitutionTestView() } label: {
                        Text("测体质")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Tokens.purpleDeep)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 28)
                            .background(Tokens.card)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Tokens.chipBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Text(updatedAt.isEmpty ? "等待同步" : updatedAt)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.muted)
                        .lineLimit(1)
                }
                if loading && metrics.isEmpty {
                    LoadingBar()
                } else {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(visibleHomeMetrics) { item in
                            NavigationLink {
                                metricDestination(item)
                            } label: {
                                metricTile(item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    if homeMetrics.count > 15 {
                        Button {
                            metricsExpanded.toggle()
                        } label: {
                            HStack(spacing: 4) {
                                Text(L10n.t(metricsExpanded ? "home.metrics.collapse" : "home.metrics.expand",
                                            session.language))
                                Image(systemName: metricsExpanded ? "chevron.up" : "chevron.down")
                            }
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Tokens.purpleDeep)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 40)
                            .background(Tokens.card)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Tokens.chipBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
                Text("戴上手环/戒指并同步后，这里会自动展示全部常规健康指标")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                // 2026-12-13 iOS 一致性：补齐 Android `HomeFragment.renderExtraMetrics()`
                // 的「更多指标」区域（MET/血糖/EDA/体脂/体水分/肌肉量/骨量/蛋白质/
                // 呼吸率/睡眠呼吸暂停/心电），iOS 此前完全没有入口。
                // 已被动态指标网格吸收的类型不再重复展示；心电等仍保留在额外网格。
                ExtraMetricGrid(types: extraMetricTypes.filter { !dynamicMetricIDs.contains($0.key) })
                NavigationLink { HealthStatusLoaderView() } label: {
                    Text("查看健康分与 AI 解读（详细版）")
                        .font(.system(size: 14))
                        .foregroundStyle(Tokens.purpleDeep)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 46)
                        .background(Tokens.card)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Tokens.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var homeMetrics: [HomeMetric] {
        supportedMetricIDs.compactMap { Self.homeMetric($0, language: session.language) }
    }

    private var visibleHomeMetrics: [HomeMetric] {
        metricsExpanded ? homeMetrics : Array(homeMetrics.prefix(15))
    }

    /// 已纳入动态网格的指标 id（含折叠中的），额外网格需剔除以免重复。
    private var dynamicMetricIDs: Set<String> {
        Set(supportedMetricIDs)
    }

    @ViewBuilder
    private func metricDestination(_ item: HomeMetric) -> some View {
        if let key = item.metricKey {
            MetricDetailView(metric: key)
        } else {
            ExtraMetricDetailView(metricType: item.id,
                                  metricLabel: item.title,
                                  metricUnit: item.unit)
        }
    }

    private func metricTile(_ item: HomeMetric) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: item.icon)
                    .font(.system(size: 13))
                    .foregroundStyle(item.tint)
                    .frame(width: 28, height: 28)
                    .background(item.tint.opacity(0.12))
                    .clipShape(Circle())
                Text(item.title)
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.sub)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(metrics[item.id]?.text ?? "--")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                Text(item.unit)
                    .font(.system(size: 9))
                    .foregroundStyle(Tokens.muted)
            }
            .padding(.top, 8)
            if item.id == "sleep", let kind = metrics[item.id]?.kind, !kind.isEmpty {
                Text(kind == "nap" ? L10n.t("sleep.nap", session.language)
                     : (kind == "night" ? L10n.t("sleep.night", session.language)
                        : L10n.t("sleep.none", session.language)))
                    .font(.system(size: 8))
                    .foregroundStyle(Tokens.muted)
                    .padding(.top, 2)
            }
            if let time = metrics[item.id]?.latestAt, !time.isEmpty {
                Text(Self.shortTime(time))
                    .font(.system(size: 8))
                    .foregroundStyle(Tokens.muted)
                    .padding(.top, 3)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tokens.tileFill)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Tokens.tileBorder, lineWidth: 1))
    }

    private static func shortTime(_ raw: String) -> String {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = iso.date(from: raw) ?? ISO8601DateFormatter().date(from: raw)
        guard let date else { return String(raw.prefix(16)) }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    // MARK: - 今日情况上报

    private var reportCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text("今日情况上报")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    if reported {
                        Text("今日已上报")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Tokens.green)
                            .clipShape(Capsule())
                    }
                }
                Text(reported && !reportSummary.isEmpty ? reportSummary : "吃了什么、活动了多少、身体有没有不舒服")
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                NavigationLink { DailyReportFormView() } label: {
                    Text(reported ? "继续补充" : "去上报")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 46)
                        .background(Tokens.purple)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: Tokens.radius, style: .continuous)
                .strokeBorder(reported ? Color.clear : Tokens.hermes, lineWidth: reported ? 0 : 1)
        )
    }

    // MARK: - 文案

    private var greeting: String {
        let base = morning.str("greeting") ?? "早上好"
        let name = memberName.isEmpty ? "" : "，\(memberName)"
        return name.isEmpty || base.contains(memberName) ? base : base + name
    }

    private var subtitle: String {
        let parts = [morning.str("sleep_label"), morning.str("advice")].compactMap { $0 }.filter { !$0.isEmpty }
        if parts.isEmpty { return "AI 康养师 · 结合昨夜数据安排今天" }
        return parts.joined(separator: " · ")
    }

    private var reported: Bool {
        !reportSummary.isEmpty
    }

    private var reportSummary: String {
        report.str("summary") ?? report.str("note") ?? ""
    }

    private var city: String? {
        dossier.obj("profile").obj("basic_info").str("city")
            ?? dossier.str("city")
            ?? dossier.obj("profile").str("city")
    }

    private var personalAdvice: String {
        let profile = dossier.obj("profile")
        let constitution = profile.str("constitution") ?? ""
        let history = profile.str("past_history") ?? ""
        let text = constitution + " " + history + " " + (dossier.str("past_history") ?? "")
        if text.contains("高血压") { return "血压偏高：天热注意补水，避免正午长时间外出。" }
        if constitution.contains("阴虚") { return "阴虚体质：少熬夜，多喝温水，少吃辛辣。" }
        if constitution.contains("阳虚") { return "阳虚体质：注意保暖，早晨晒十分钟太阳。" }
        return ""
    }

    // MARK: - 数据

    @MainActor
    private func reload(force: Bool) async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        let api = session.api
        failure = nil
        do {
            let slot = AiSlot.current()
            let cachedMorning = force ? nil : AiSlotCache.shared.get(
                kind: .morning, memberId: memberId, language: session.language, slot: slot)
            async let summaryData = api.wearableSummary(memberId: memberId, days: 1)
            async let dossierData = api.dossier(memberId: memberId)
            async let reportData = api.dailyReportToday(memberId: memberId)
            if let cachedMorning {
                morning = cachedMorning
            } else {
                let fetched = try await api.morning()
                morning = fetched
                AiSlotCache.shared.save(fetched, kind: .morning, memberId: memberId,
                                        language: session.language, slot: slot)
            }
            let summary = try await summaryData
            metrics = Self.parseMetrics(summary)
            supportedMetricIDs = Self.parseSupportedMetricIDs(summary)
            // 2026-12-13：保留完整 types 字典，供「更多指标」网格使用
            // （Android renderExtraMetrics 直接读 types[type]）。
            extraMetricTypes = summary.obj("types")
            dossier = try await dossierData
            report = (try? await reportData) ?? [:]
            memberName = dossier.str("name") ?? dossier.obj("member").str("name") ?? ""
            // 用所有指标里最新的 latest_at 作为"数据更新时间"，而不是当前时刻。
            let newestAt = metrics.values.compactMap { $0.latestAt }.max()
            updatedAt = Self.timestamp(session.language, latestAt: newestAt)
            if let pct = UserDefaults.standard.object(forKey: "wearable_battery_pct") as? Int {
                let at = UserDefaults.standard.double(forKey: "wearable_battery_at")
                let age = at > 0 ? Date().timeIntervalSince1970 - at : Double.infinity
                batteryText = age <= 1800 ? "\(pct)%" : "旧值 \(pct)%"
            } else {
                batteryText = "--"
            }
            weather = await HomeWeatherService.shared.load(city: city, personal: personalAdvice, language: session.language)
        } catch {
            failure = error.localizedDescription
        }
    }

    private static let knownMetricIDs: Set<String> =
        Set(MetricKey.allCases.map(\.rawValue) + ExtraMetricCatalog.allTypes)

    /// 后端 `supported_metrics` 已按首页顺序排好；缺失/为空（旧后端）回退现有 10 项。
    private static func parseSupportedMetricIDs(_ summary: [String: Any]) -> [String] {
        let raw = (summary["supported_metrics"] as? [String]) ?? []
        var seen = Set<String>()
        let supported = raw.filter { knownMetricIDs.contains($0) && seen.insert($0).inserted }
        return supported.isEmpty ? MetricKey.allCases.map(\.rawValue) : supported
    }

    private static func homeMetric(_ id: String, language: String) -> HomeMetric? {
        if let key = MetricKey(rawValue: id) {
            return HomeMetric(id: id, title: key.title, unit: key.unit, icon: key.icon,
                              tint: key.tint, metricKey: key)
        }
        guard ExtraMetricCatalog.allTypes.contains(id) else { return nil }
        return HomeMetric(id: id,
                          title: ExtraMetricCatalog.label(id, language),
                          unit: ExtraMetricCatalog.unit(id, language),
                          icon: ExtraMetricCatalog.icon(id),
                          tint: Tokens.purple,
                          metricKey: nil)
    }

    private static func parseMetrics(_ summary: [String: Any]) -> [String: MetricValue] {
        let types = summary.obj("types")
        var result: [String: MetricValue] = [:]
        for (id, raw) in types {
            let entry = APIClient.dict(raw)
            if entry.isEmpty { continue }
            var text = entry.wearableLatestText
            var kind = entry.str("sleep_kind")
            // 睡眠：有“昨晚整夜”就用整夜小时数，不能被最新一条午睡顶替。
            if id == "sleep", let night = entry.num("sleep_night_hours"), night > 0 {
                text = format(night)
                kind = "night"
            }
            let at = entry.wearableLatestAt
            if let text, text != "--" {
                result[id] = MetricValue(text: text, latestAt: at, kind: kind)
            }
        }
        return result
    }

    private static func format(_ value: Double?) -> String? {
        guard let value else { return nil }
        if value == value.rounded() { return String(Int(value)) }
        return String(format: "%.1f", value)
    }

    private static func timestamp(_ language: String, latestAt: String?) -> String {
        // 2026-12-12 用户强制规则：任何端口都不得把过期数据当当前数据展示。
        // 旧实现直接用 Date()（当前时刻），等于永远显示「刚刚更新」，
        // 把「设备从 16:43 起就失联」的事实掩盖掉了。
        guard let latestAt, let updated = Self.parseTimestamp(latestAt) else {
            return "\(L10n.t("home.updated", language)) --"
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let clock = formatter.string(from: updated)
        let ageMinutes = Int(Date().timeIntervalSince(updated) / 60)
        if ageMinutes > 5 {
            // 超过 5 分钟硬规则：显式标过期 + 时长，超过 60 分钟按小时显示。
            let age = ageMinutes >= 60 ? "\(ageMinutes / 60)h" : "\(max(1, ageMinutes))m"
            let stale = L10n.t("home.stale", language)
            return "\(L10n.t("home.updated", language)) \(clock) · \(stale)\(age)"
        }
        return "\(L10n.t("home.updated", language)) \(clock)"
    }

    private static func parseTimestamp(_ text: String) -> Date? {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: text) { return date }
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: text) { return date }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return formatter.date(from: text)
    }
}
