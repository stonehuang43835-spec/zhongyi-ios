import SwiftUI

/// iOS 家人位置共享设置：家庭创建者可为自己或任意家人设置（默认不限年龄，家人互看）。
/// Windows 无 Xcode，未编译验证。
struct ElderLocationSettingsView: View {
    @EnvironmentObject private var session: SessionStore
    @ObservedObject private var tracker = ElderLocationService.shared

    @State private var members: [[String: Any]] = []
    @State private var selectedId = ""
    @State private var selectedName = ""
    @State private var setting: [String: Any] = [:]
    @State private var enabled = false
    @State private var address = ""
    // 2026-12-14（IOS-001）地址搜索结果与忙碌状态
    @State private var searchResults: [ElderLocPlace] = []
    @State private var searching = false
    @State private var radius = "300"
    @State private var minAgeText = "0"
    @State private var intervalText = "30"
    @State private var homeLat = 0.0
    @State private var homeLng = 0.0
    @State private var loading = false
    @State private var saving = false
    @State private var locating = false
    @State private var message: String?
    @State private var errorText: String?

    private var eligible: Bool {
        guard let member = members.first(where: { $0.str("id") == selectedId }) else { return false }
        // 2026-12-14（LOC-011）：min_age<=0 表示不限年龄，家人之间可互看；
        // 年龄未填（-1）也不再阻断。
        let minAge = setting.integer("min_age") ?? Int(minAgeText) ?? 0
        let memberAge = age(of: member)
        return minAge <= 0 || memberAge < 0 || memberAge >= minAge
    }

    private var canEdit: Bool {
        setting.flag("can_edit") || setting["can_edit"] == nil
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "ELDER LOCATION", title: "老人外出定位",
                               subtitle: "仅达到设置年龄门槛的成员可用；离开家庭位置并移动时，按设置间隔记录并通知全家。")
                    if loading {
                        HeroCard { LoadingBar() }
                    }
                    if members.isEmpty && !loading {
                        HeroCard {
                            Text("还没有可设置的家庭成员")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                        }
                    } else {
                        memberCard
                        NavigationLink { LiveLocationView() } label: {
                            Text("实时查询当前位置")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Tokens.purple)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(Tokens.purpleSoft.opacity(0.5))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        settingCard
                        Button {
                            Task { await save() }
                        } label: {
                            Text(saving ? "保存中…" : "保存设置")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(Tokens.purple)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(saving || selectedId.isEmpty)
                    }
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                    Text("关闭后停止本机记录，不再提醒家人；历史记录仍保留。位置仅用于家庭看护。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("老人外出定位")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var memberCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "选择老人")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(members.enumerated()), id: \.offset) { _, member in
                            memberChip(member)
                        }
                    }
                }
                if !selectedId.isEmpty && !eligible {
                    Text("未达到设置的年龄门槛，请先在档案填写出生日期，或把门槛改为 0（不限）。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.hermes)
                }
            }
        }
    }

    private func memberChip(_ member: [String: Any]) -> some View {
        let id = member.str("id") ?? ""
        let memberAge = age(of: member)
        return Button {
            Task { await select(id: id, name: member.str("name") ?? "老人") }
        } label: {
            Text("\(member.str("name") ?? "成员")\(memberAge > 0 ? " · \(memberAge)岁" : " · 年龄未填")")
                .font(.system(size: 11))
                .foregroundStyle(selectedId == id ? .white : Tokens.purple)
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(selectedId == id ? Tokens.purple : Tokens.purpleSoft)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var settingCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("记录并提醒家人")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    Toggle("", isOn: $enabled)
                        .labelsHidden()
                        .tint(Tokens.purple)
                        .disabled(!eligible || !canEdit)
                }
                Text("家庭位置（开启前必须设置）")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                TextField("家庭地址/小区名称", text: $address)
                    .font(.system(size: 13))
                    .padding(10)
                    .background(Tokens.card)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Button {
                    locating = true
                    OneShotLocation.shared.request { location in
                        DispatchQueue.main.async {
                            locating = false
                            if let location {
                                homeLat = location.coordinate.latitude
                                homeLng = location.coordinate.longitude
                                // 2026-12-14（IOS-001）**必须反查地址并写入输入框**。
                                // 只更新坐标时用户看不出"家庭位置到底是什么"，
                                // 与 Android/鸿蒙同一类问题。
                                let coordText = String(
                                    format: "当前位置 %.5f, %.5f",
                                    homeLat, homeLng)
                                let latNow = homeLat
                                let lngNow = homeLng
                                Task {
                                    let label = await ElderLocGeo.reverse(
                                        lat: latNow, lng: lngNow,
                                        token: session.token,
                                        language: session.language)
                                    address = label.isEmpty ? coordText : label
                                    message = "已取当前位置，别忘了点保存"
                                }
                            } else {
                                errorText = "获取当前位置失败，请检查定位权限"
                            }
                        }
                    }
                } label: {
                    Text(locating ? "定位中…" : "使用当前位置作为家庭位置")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(Tokens.purpleSoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                // 2026-12-14（IOS-001）人工搜索地址：老人常在子女家/医院，
                // 不可能靠当前定位得到"家的位置"。
                Button {
                    searching = true
                    let q = address
                    Task {
                        let items = await ElderLocGeo.search(
                            q, token: session.token, language: session.language)
                        searching = false
                        searchResults = items
                        if items.isEmpty {
                            message = "没搜到匹配地点，可写得更具体些"
                        } else {
                            message = "找到 \(items.count) 个地点，点一行选中"
                        }
                    }
                } label: {
                    Text(searching ? "搜索中…" : "搜索地址")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(Tokens.card)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(searching)

                ForEach(searchResults) { item in
                    Button {
                        let name = item.name.trimmingCharacters(
                            in: .whitespacesAndNewlines)
                        let addr = item.address.trimmingCharacters(
                            in: .whitespacesAndNewlines)
                        address = [name, addr]
                            .filter { !$0.isEmpty }
                            .joined(separator: " ")
                        if item.lat != 0 || item.lng != 0 {
                            homeLat = item.lat
                            homeLng = item.lng
                        }
                        message = "已选择「\(name.isEmpty ? addr : name)」，别忘了点保存"
                        searchResults = []
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.name.isEmpty ? item.address : item.name)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Tokens.ink)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if !item.address.isEmpty, item.address != item.name {
                                Text(item.address)
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.sub)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(10)
                        .background(Tokens.soft)
                        .clipShape(RoundedRectangle(cornerRadius: 10,
                                                    style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                if homeLat != 0 || homeLng != 0 {
                    Text(String(format: "家庭坐标：%.5f, %.5f", homeLat, homeLng))
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                }
                Text("提醒半径（米）")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                TextField("300", text: $radius)
                    .keyboardType(.numberPad)
                    .font(.system(size: 13))
                    .padding(10)
                    .background(Tokens.card)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text("年龄门槛（岁，0 = 不限，家人互看）")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                TextField("0", text: $minAgeText)
                    .keyboardType(.numberPad)
                    .font(.system(size: 13))
                    .padding(10)
                    .background(Tokens.card)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text("记录间隔（分钟，10–120）")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                TextField("30", text: $intervalText)
                    .keyboardType(.numberPad)
                    .font(.system(size: 13))
                    .padding(10)
                    .background(Tokens.card)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text("默认 300 米；按设置间隔最多记录一条。")
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.sub)
                if tracker.running {
                    Text("本机后台跟踪中：\(tracker.status)")
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.green)
                }
            }
        }
    }

    @MainActor
    private func load() async {
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            let data = try await APIClient.payload("/api/v1/records/families",
                                                   token: session.token, language: session.language)
            let families = APIClient.array(data).compactMap { $0 as? [String: Any] }
            guard let family = families.first, let familyId = family.str("id") else {
                members = []
                return
            }
            let detail = APIClient.dict(try await APIClient.payload(
                "/api/v1/records/families/\(familyId)",
                token: session.token,
                language: session.language
            ))
            members = detail.listOfDicts("members")
            if let current = members.first(where: { $0.str("id") == session.memberId }) ?? members.first {
                await select(id: current.str("id") ?? "", name: current.str("name") ?? "老人")
            }
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func select(id: String, name: String) async {
        guard !id.isEmpty else { return }
        selectedId = id
        selectedName = name
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            setting = try await APIClient.locationSetting(memberId: id, token: session.token, language: session.language)
            enabled = setting.flag("enabled")
            address = setting.str("home_address") ?? ""
            radius = "\(setting.integer("radius_m") ?? 300)"
            minAgeText = "\(setting.integer("min_age") ?? 0)"
            intervalText = "\(setting.integer("interval_minutes") ?? 30)"
            homeLat = setting.num("home_lat") ?? 0
            homeLng = setting.num("home_lng") ?? 0
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func save() async {
        guard !selectedId.isEmpty, !saving else { return }
        if enabled && (homeLat == 0 && homeLng == 0) {
            errorText = "请先设置家庭位置"
            return
        }
        saving = true
        message = nil
        errorText = nil
        defer { saving = false }
        let body: [String: Any] = [
            "enabled": enabled,
            "notify_family": true,
            "home_lat": homeLat,
            "home_lng": homeLng,
            "home_address": address,
            "radius_m": max(50, min(5000, Int(radius) ?? 300)),
            "min_age": max(0, min(120, Int(minAgeText) ?? 0)),
            "interval_minutes": max(10, min(120, Int(intervalText) ?? 30))
        ]
        do {
            setting = try await APIClient.saveLocationSetting(
                memberId: selectedId, body: body,
                token: session.token, language: session.language
            )
            if selectedId == session.memberId {
                if enabled {
                    ElderLocationService.shared.configure(
                        memberId: selectedId,
                        memberName: selectedName,
                        setting: setting,
                        token: session.token ?? "",
                        language: session.language
                    )
                    ElderLocationService.shared.start()
                } else {
                    ElderLocationService.shared.stop()
                }
            }
            message = enabled ? "已为 \(selectedName) 开启，按设置间隔检查" : "已关闭"
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func age(of member: [String: Any]) -> Int {
        if let age = member.integer("age"), age > 0 { return age }
        guard let birth = member.str("birth_date"), birth.count >= 10 else { return -1 }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        guard let date = formatter.date(from: String(birth.prefix(10))) else { return -1 }
        return Calendar.current.dateComponents([.year], from: date, to: Date()).year ?? -1
    }
}

// ===== 2026-12-14（IOS-001/002）家庭位置地址搜索 =====
//
// 走既有 APIClient.payload（见 APIClient.saveLocationSetting 的写法），
// 不自造 URLSession —— HealthAPI 是 struct 且没有 baseURL/authorize，
// IOS-001 那版是错的，这里改正。

/// `/api/v1/locations/search` 的单个地点（坐标已由后端转 WGS-84）。
struct ElderLocPlace: Identifiable {
    let name: String
    let address: String
    let lat: Double
    let lng: Double

    var id: String { "\(name)|\(lat)|\(lng)" }
}

enum ElderLocGeo {

    /// 关键词搜索地点。任何失败都返回空数组，由调用方提示可手输。
    static func search(_ query: String, token: String?, language: String,
                       limit: Int = 8) async -> [ElderLocPlace] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty,
              let encoded = q.addingPercentEncoding(
                withAllowedCharacters: .urlQueryAllowed)
        else { return [] }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/locations/search?q=\(encoded)&limit=\(limit)",
                token: token, language: language)
            // APIClient 的 dict/str/num 都是可选语义：str 返回 String?，num 返回 Double?
            let rawItems = APIClient.dict(payload).list("items")
            return rawItems.compactMap { raw -> ElderLocPlace? in
                let d = APIClient.dict(raw)
                let name = d.str("name") ?? ""
                let addr = d.str("address") ?? ""
                if name.isEmpty && addr.isEmpty { return nil }
                return ElderLocPlace(name: name, address: addr,
                                     lat: d.num("lat") ?? 0,
                                     lng: d.num("lng") ?? 0)
            }
        } catch {
            return []
        }
    }

    /// 经纬度反查地址名。失败返回空串。
    static func reverse(lat: Double, lng: Double,
                        token: String?, language: String) async -> String {
        do {
            let payload = try await APIClient.payload(
                "/api/v1/locations/reverse?lat=\(lat)&lng=\(lng)",
                token: token, language: language)
            let d = APIClient.dict(payload)
            let label = d.str("label") ?? ""
            if !label.isEmpty { return label.trimmingCharacters(in: .whitespacesAndNewlines) }
            let name = d.str("name") ?? ""
            let addr = d.str("address") ?? ""
            let chosen = name.isEmpty ? addr : name
            return chosen.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            return ""
        }
    }
}
