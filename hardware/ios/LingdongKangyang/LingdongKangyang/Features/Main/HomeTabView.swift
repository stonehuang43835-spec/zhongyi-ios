import SwiftUI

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
        case .spo2: return "%"
        case .hrv: return "ms"
        case .temperature: return "℃"
        case .sleep: return "h"
        case .steps: return "步"
        case .activeEnergy: return "kcal"
        case .distance: return "km"
        default: return ""
        }
    }
}

struct MetricValue {
    let text: String
    let latestAt: String?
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
                HomeTabView().tabItem { Label(L10n.t("tab.today", session.language), systemImage: "house.fill") }.tag(0)
                ChatTabView().tabItem { Label(L10n.t("tab.chat", session.language), systemImage: "bubble.left.fill") }.tag(1)
                ArchiveTabView().tabItem { Label(L10n.t("tab.archive", session.language), systemImage: "doc.text.fill") }.tag(2)
                ProfileTabView().tabItem { Label(L10n.t("tab.profile", session.language), systemImage: "person.fill") }.tag(3)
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
        .sheet(isPresented: $showVoice) { VoiceSheet() }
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
        case "tongue": TongueView()
        case "membership": MembershipView()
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
        case "referral": ReferralView()
        case "share": ShareCardView()
        case "history": ConversationHistoryView()
        case "clinical": ClinicalToolsView()
        case "women": WomenHealthView()
        case "alerts": AlertsView()
        case "privacy": PrivacyView()
        case "monitor": MonitorSettingsView()
        case "voicecommand": VoiceCommandView()
        case "escalations": EscalationsView()
        case "about": AboutView()
        case "hub": ServiceHubView()
        case "avatar": AvatarView()
        case "legal": LegalView(document: LegalLibrary.privacy)
        case "install": InstallGuideView()
        case "archive": HealthArchiveView()
        case "voice": VoiceSheet()
        case "consent": ConsentView()
        default: EmptyState(icon: "questionmark.circle", title: "未知演示页面")
        }
    }
}

struct HomeTabView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var morning: [String: Any] = [:]
    @State private var guidance: [String: Any] = [:]
    @State private var metrics: [MetricKey: MetricValue] = [:]
    @State private var loading = false
    @State private var failure: String?
    @State private var updatedAt = ""

    private let columns = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        NavigationStack {
            ZStack {
                Tokens.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        greetingCard
                        metricsCard
                        aiCard
                        quickActions
                        if let failure {
                            Banner(text: failure, tone: Tokens.hermes)
                        }
                        Text("健康数据来自可穿戴设备与上传记录，血压/血氧/HRV 为光电估算，仅作趋势参考，临床测量优先。")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                    .padding(16)
                    .padding(.bottom, 96)
                }
                .refreshable { await reload(force: true) }
            }
            .navigationTitle("今日")
            .navigationBarTitleDisplayMode(.inline)
            .task { await reload(force: false) }
        }
    }

    private var greetingCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(greeting)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                Text(subtitle)
                    .font(.system(size: 14))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var metricsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(title: L10n.t("home.metrics", session.language), action: updatedAt.isEmpty ? nil : updatedAt)
                if loading && metrics.isEmpty {
                    LoadingBar()
                } else {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(MetricKey.allCases, id: \.self) { key in
                            NavigationLink {
                                MetricDetailView(metric: key)
                            } label: {
                                MetricTile(
                                    label: key.title,
                                    value: metrics[key]?.text ?? "--",
                                    unit: metrics[key]?.text == "--" ? "" : key.unit,
                                    tone: key == .bloodPressure ? Tokens.ink : Tokens.ink
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private var aiCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: L10n.t("home.actions", session.language))
                Text(guidance.str("headline") ?? "结合昨夜数据与今日安排，正在生成……")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(Array(adviceLines.enumerated()), id: \.offset) { _, line in
                    HStack(alignment: .top, spacing: 8) {
                        Circle().fill(Tokens.purple).frame(width: 6, height: 6).padding(.top, 6)
                        Text(line)
                            .font(.system(size: 14))
                            .foregroundStyle(Tokens.sub)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                NavigationLink {
                    DailyGuidanceView()
                } label: {
                    HStack {
                        Text("查看今日方案")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Tokens.purple)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.purple.opacity(0.7))
                    }
                }
            }
        }
    }

    private var quickActions: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(title: L10n.t("home.quick", session.language))
                HStack(spacing: 10) {
                    NavigationLink { DailyReportView() } label: { quickItem("今日日报", "doc.plaintext") }.buttonStyle(.plain)
                    NavigationLink { GoalsTasksView() } label: { quickItem("目标", "target") }.buttonStyle(.plain)
                    NavigationLink { DevicesView() } label: { quickItem("设备", "externaldrive") }.buttonStyle(.plain)
                }
            }
        }
    }

    private func quickItem(_ title: String, _ icon: String) -> some View {
        VStack(spacing: 6) {
            IconCircle(systemName: icon)
            Text(title).font(.system(size: 12)).foregroundStyle(Tokens.ink)
        }
        .frame(maxWidth: .infinity)
    }

    private var greeting: String {
        if let text = morning.str("greeting"), !text.isEmpty { return text }
        return "你好"
    }

    private var subtitle: String {
        let parts = [morning.str("sleep_label"), morning.str("advice")].compactMap { $0 }.filter { !$0.isEmpty }
        if parts.isEmpty { return "AI 康养师 · 结合昨夜数据安排今天" }
        return parts.joined(separator: " · ")
    }

    private var adviceLines: [String] {
        var lines: [String] = []
        for key in ["advice_lines", "actions", "suggestions"] {
            if let list = guidance[key] as? [Any] {
                lines.append(contentsOf: list.compactMap { APIClient.string($0) })
            }
        }
        if lines.isEmpty, let text = guidance.str("advice") {
            lines = text.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
        }
        return Array(lines.prefix(3))
    }

    @MainActor
    private func reload(force: Bool) async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        let api = session.api
        failure = nil
        do {
            async let morningData = api.morning()
            async let guidanceData = api.dailyGuidance(memberId: memberId, refresh: force)
            async let summaryData = api.wearableSummary(memberId: memberId, days: 1)
            morning = try await morningData
            guidance = try await guidanceData
            metrics = Self.parseMetrics(try await summaryData)
            updatedAt = Self.timestamp(session.language)
        } catch {
            failure = error.localizedDescription
        }
    }

    private static func parseMetrics(_ summary: [String: Any]) -> [MetricKey: MetricValue] {
        let types = summary.obj("types")
        var result: [MetricKey: MetricValue] = [:]
        for key in MetricKey.allCases {
            let entry = types.obj(key.rawValue)
            if entry.isEmpty { continue }
            let text = entry.str("value_text") ?? format(entry.num("value"))
            let at = entry.str("latest_at")
            if let text, text != "--" {
                result[key] = MetricValue(text: text, latestAt: at)
            }
        }
        return result
    }

    private static func format(_ value: Double?) -> String? {
        guard let value else { return nil }
        if value == value.rounded() { return String(Int(value)) }
        return String(format: "%.1f", value)
    }

    private static func timestamp(_ language: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return "\(L10n.t("home.updated", language)) \(formatter.string(from: Date()))"
    }
}

