import SwiftUI

/// 外出记录：对照 Android `ElderLocationRecordsActivity`（定位记录 + 当前位置查询）。
struct ElderLocationRecordsView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var records: [[String: Any]] = []
    @State private var loading = false
    @State private var querying = false
    @State private var message: String?
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "LOCATION", title: "外出记录",
                               subtitle: "最近 7 天的位置记录，按天整理；可向家人手机发起一次当前位置查询。")
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionTitle(title: "当前位置查询")
                            Text("向老人手机发起一次定位请求，家人打开 App 后会上报位置。")
                                .font(.system(size: 12))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                            GhostButton(title: querying ? "已发送…" : "查询当前位置", icon: "location.fill") {
                                Task { await requestLive() }
                            }
                        }
                    }
                    if loading && records.isEmpty { HeroCard { LoadingBar() } }
                    ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                SectionTitle(title: group.day)
                                ForEach(Array(group.items.enumerated()), id: \.offset) { _, item in
                                    HStack(alignment: .top, spacing: 8) {
                                        Text(timeText(item))
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(Tokens.purpleDeep)
                                            .frame(width: 48, alignment: .leading)
                                        Text(addressText(item))
                                            .font(.system(size: 12))
                                            .foregroundStyle(Tokens.ink)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Spacer()
                                    }
                                }
                            }
                        }
                    }
                    if !loading && records.isEmpty {
                        HeroCard {
                            EmptyState(icon: "location.slash", title: "还没有外出记录",
                                       message: "开启老人外出定位后，位置会按设置间隔记录在这里。")
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle("外出记录")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var groups: [(day: String, items: [[String: Any]])] {
        var buckets: [String: [[String: Any]]] = [:]
        for item in records {
            buckets[dayText(item), default: []].append(item)
        }
        return buckets.keys.sorted(by: >).map { key in
            let items = (buckets[key] ?? []).sorted { timeText($0) > timeText($1) }
            return (key, items)
        }
    }

    private func parseDate(_ item: [String: Any]) -> Date? {
        let raw = item.str("recorded_at") ?? item.str("created_at") ?? ""
        guard !raw.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return iso.date(from: raw) ?? ISO8601DateFormatter().date(from: raw)
    }

    private func dayText(_ item: [String: Any]) -> String {
        guard let date = parseDate(item) else { return "未知日期" }
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    private func timeText(_ item: [String: Any]) -> String {
        guard let date = parseDate(item) else { return "--:--" }
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    private func addressText(_ item: [String: Any]) -> String {
        let address = item.str("address") ?? ""
        if !address.isEmpty { return address }
        let lat = item["lat"].map { "\($0)" } ?? ""
        let lng = item["lng"].map { "\($0)" } ?? ""
        return lat.isEmpty ? "位置记录" : "\(lat), \(lng)"
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/locations/members/\(memberId)/records?hours=168&limit=500",
                token: session.token, language: session.language))
            records = (data["items"] as? [[String: Any]]) ?? (data["records"] as? [[String: Any]]) ?? []
            errorText = nil
        } catch {
            errorText = "外出记录读取失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func requestLive() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        querying = true
        defer { querying = false }
        do {
            _ = try await APIClient.payload(
                "/api/v1/locations/members/\(memberId)/live-request", method: "POST",
                body: ["member_id": memberId],
                token: session.token, language: session.language)
            message = "已发送定位请求，等家人手机上报后这里会显示"
            errorText = nil
        } catch {
            errorText = "定位请求失败：\(error.localizedDescription)"
        }
    }
}
