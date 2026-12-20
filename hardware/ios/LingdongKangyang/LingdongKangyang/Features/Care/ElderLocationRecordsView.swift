import SwiftUI
import MapKit
import CoreLocation

/// 外出记录：对照 Android `ElderLocationRecordsActivity`（定位记录 + 当前位置查询）。
///
/// 2026-12-15（LOC-011）**家人互看**：原先只读 `session.memberId`（只看自己），
/// 无法查看家人的历史轨迹。现在先拉 `/locations/family/members` 列出全部家庭成员，
/// 由用户切换查看对象；未共享定位的成员标注「未共享」。
struct ElderLocationRecordsView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var records: [[String: Any]] = []
    @State private var members: [[String: Any]] = []
    @State private var selectedId: String = ""
    /// 2026-12-15（第 159 轮）：地图显示哪一天的轨迹（对齐 Android「点日期切换轨迹」）
    @State private var selectedDay = ""
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "OUTDOOR RECORDS", title: "外出记录")
                    Text(statusText)
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                    if !members.isEmpty { memberChips }
                    if !groups.isEmpty { dateChips }
                    // 2026-12-19：对齐 Android ElderLocationRecordsActivity——
                    // 成员/日期 chips 之后先显示当天轨迹地图，再显示“当天地点”列表；实时查询放右上角。
                    if !groups.isEmpty {
                        HeroCard {
                            TrackMapView(points: trackPoints, height: 220)
                                .frame(height: 220)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    if !groups.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                SectionTitle(title: "当天地点")
                                ForEach(Array(selectedItems.enumerated()), id: \.offset) { _, item in
                                    HStack(alignment: .top, spacing: 8) {
                                        Text(timeText(item))
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(Tokens.purpleDeep)
                                            .frame(width: 48, alignment: .leading)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(addressText(item))
                                                .font(.system(size: 12))
                                                .foregroundStyle(Tokens.ink)
                                                .fixedSize(horizontal: false, vertical: true)
                                            if !metaText(item).isEmpty {
                                                Text(metaText(item))
                                                    .font(.system(size: 10))
                                                    .foregroundStyle(Tokens.sub)
                                            }
                                        }
                                        Spacer()
                                    }
                                }
                            }
                        }
                    }
                    Text("按设置的间隔采集轨迹，离开家 100 米才开始记录；地图来自高德，无网络时只显示轨迹。")
                        .font(.system(size: 9))
                        .foregroundStyle(Tokens.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await loadMembersThenRecords() }
        }
        .navigationTitle("外出记录")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                NavigationLink {
                    LiveLocationView()
                } label: {
                    Text("实时查询")
                }
                .disabled(selectedId.isEmpty)
            }
        }
        .task { await loadMembersThenRecords() }
    }

    /// 当天地点列表：与 Android 一样按时间倒序显示选中日期的点。
    private var activeDay: String {
        selectedDay.isEmpty ? (groups.first?.day ?? "") : selectedDay
    }

    private var selectedItems: [[String: Any]] {
        groups.first { $0.day == activeDay }?.items ?? []
    }

    private var statusText: String {
        if let errorText { return errorText }
        if loading && records.isEmpty { return "正在读取外出记录…" }
        if records.isEmpty { return "最近 7 天没有外出记录。离开家 100 米后会开始记录。" }
        return "最近 7 天共 \(records.count) 条记录；点日期切换轨迹。"
    }

    private var dateChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                    Button {
                        selectedDay = group.day
                    } label: {
                        Text(dayLabel(group.day))
                            .font(.system(size: 12))
                            .foregroundStyle(group.day == activeDay ? .white : Tokens.purpleDeep)
                            .padding(.horizontal, 12)
                            .frame(height: 36)
                            .background(group.day == activeDay ? Tokens.purple : Tokens.lavender)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func dayLabel(_ day: String) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        guard let date = f.date(from: day) else { return day }
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "今天" }
        if calendar.isDateInYesterday(date) { return "昨天" }
        let out = DateFormatter()
        out.dateFormat = "M月d日"
        return out.string(from: date)
    }

    /// 家庭成员横向切换条；未共享定位的成员也列出并标注。
    private var memberChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(members.enumerated()), id: \.offset) { _, member in
                    let id = member.str("member_id") ?? ""
                    let selfTag = (member["self"] as? Bool) == true ? "（我）" : ""
                    let enabled = (member["enabled"] as? Bool) == true
                    let label = "\(member.str("name") ?? "家人")\(selfTag)\(enabled ? "" : " · 未共享")"
                    Button {
                        guard !id.isEmpty, id != selectedId else { return }
                        selectedId = id
                        selectedDay = ""
                        records = []
                        Task { await loadRecords() }
                    } label: {
                        Text(label)
                            .font(.system(size: 12))
                            .foregroundStyle(selectedId == id ? .white : Tokens.purple)
                            .padding(.horizontal, 10)
                            .frame(height: 36)
                            .background(selectedId == id ? Tokens.purple : Tokens.purpleSoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// 当前选中日期的轨迹点（按时间升序，过滤非法经纬度）。
    private var trackPoints: [CLLocationCoordinate2D] {
        let day = activeDay
        let items = groups.first { $0.day == day }?.items ?? []
        return items
            .compactMap { item -> (Date, CLLocationCoordinate2D)? in
                guard let lat = item.num("lat"), let lng = item.num("lng"),
                      (-90.0...90.0).contains(lat), (-180.0...180.0).contains(lng),
                      !(lat == 0 && lng == 0) else { return nil }
                let when = parseDate(item) ?? Date(timeIntervalSince1970: 0)
                return (when, CLLocationCoordinate2D(latitude: lat, longitude: lng))
            }
            .sorted { $0.0 < $1.0 }
            .map { $0.1 }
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

    private func metaText(_ item: [String: Any]) -> String {
        guard let distance = item.num("distance_from_home_m"), distance >= 0 else { return "" }
        return "离家约 \(Int(distance.rounded())) 米"
    }

    /// 2026-12-15（LOC-011）先拉家庭成员，再按选中成员加载历史记录。
    @MainActor
    private func loadMembersThenRecords() async {
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/locations/family/members",
                token: session.token, language: session.language))
            members = (data["items"] as? [[String: Any]]) ?? []
        } catch {
            // 成员列表失败不阻塞本页：仍尝试加载自己的记录。
            members = []
        }
        if selectedId.isEmpty {
            let selfMember = members.first { ($0["self"] as? Bool) == true }
            selectedId = selfMember?.str("member_id")
                ?? members.first?.str("member_id")
                ?? session.memberId
                ?? ""
        }
        await loadRecords()
    }

    @MainActor
    private func loadRecords() async {
        guard !selectedId.isEmpty else {
            errorText = "请先登录并选择家庭成员。"
            return
        }
        loading = true
        defer { loading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/locations/members/\(selectedId)/records?hours=168&limit=500",
                token: session.token, language: session.language))
            records = (data["items"] as? [[String: Any]]) ?? (data["records"] as? [[String: Any]]) ?? []
            if selectedDay.isEmpty || !groups.contains(where: { $0.day == selectedDay }) {
                selectedDay = groups.first?.day ?? ""
            }
            errorText = nil
        } catch {
            errorText = "外出记录读取失败：\(error.localizedDescription)"
        }
    }
}
