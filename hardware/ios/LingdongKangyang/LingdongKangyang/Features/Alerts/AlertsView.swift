import SwiftUI

struct AlertsView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var alerts: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    PageHeader(eyebrow: "ALERTS", title: "预警与消息",
                               subtitle: "家庭健康预警、复查提醒与系统通知。")
                    if loading && alerts.isEmpty {
                        LoadingBar()
                    } else if alerts.isEmpty {
                        HeroCard { EmptyState(icon: "bell", title: "暂无预警") }
                    } else {
                        ForEach(Array(alerts.enumerated()), id: \.offset) { _, alert in
                            alertCard(alert)
                        }
                    }
                    if let errorText { Banner(text: errorText) }
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle("预警")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func alertCard(_ alert: [String: Any]) -> some View {
        NavigationLink {
            destination(for: alert)
        } label: {
            cardBody(alert)
        }
        .buttonStyle(.plain)
    }

    private func cardBody(_ alert: [String: Any]) -> some View {
        let level = (alert.str("level") ?? alert.str("severity") ?? "").lowercased()
        let tone: Color = level.contains("high") ? Tokens.hermes : level.contains("medium") ? Tokens.purple : Tokens.sub
        return HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Chip(text: levelLabel(level), tint: tone)
                    Spacer()
                    Text(alert.str("created_at")?.prefix(16).description ?? "")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                Text(alert.str("title") ?? "健康提醒")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                if let body = alert.str("message") ?? alert.str("content"), !body.isEmpty {
                    Text(body)
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// 预警点击路由：与 Android NotificationRouter 对齐，禁止只打开列表/首页。
    @ViewBuilder
    private func destination(for alert: [String: Any]) -> some View {
        let type = (alert.str("alert_type") ?? "").lowercased()
        let source = (alert.str("source_id") ?? "").lowercased()
        if type == "first_check" {
            FirstCheckView()
        } else if type == "location" || type == "geofence" {
            ElderLocationRecordsView()
        } else if type == "sos" {
            SosView()
        } else if type == "report" {
            RecordsCenterView()
        } else if let metric = metricKey(source) {
            MetricDetailView(metric: metric)
        } else if type.contains("wearable") || type.contains("health") || type.contains("anomaly") {
            HealthStatusLoaderView()
        } else if type == "inactivity" || type == "device_off" || type == "check_in" || type == "good_news" {
            FamilyView()
        } else {
            FamilyView()
        }
    }

    private func metricKey(_ source: String) -> MetricKey? {
        let value = source.split(separator: ":").first.map(String.init) ?? source
        return MetricKey(rawValue: value.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private func levelLabel(_ level: String) -> String {
        if level.contains("high") { return "高风险" }
        if level.contains("medium") { return "中风险" }
        if level.contains("low") { return "低风险" }
        return "提醒"
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/notifications/family-alerts?limit=30",
                token: session.token,
                language: session.language
            )
            alerts = APIClient.dict(payload).listOfDicts("items")
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
