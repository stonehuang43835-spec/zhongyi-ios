import SwiftUI

/// iOS 老人外出定位设置：家庭创建者可为 65 岁以上老人设置；老人本人也可设置。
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
    @State private var radius = "300"
    @State private var minAgeText = "65"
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
        return age(of: member) >= (setting.integer("min_age") ?? Int(minAgeText) ?? 65)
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
                    Text("未满 65 岁或年龄未填，请先在档案填写出生日期。")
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
                                message = "已取当前位置作为家庭位置"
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
                Text("年龄门槛（岁）")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                TextField("65", text: $minAgeText)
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
            minAgeText = "\(setting.integer("min_age") ?? 65)"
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
            "min_age": max(0, min(120, Int(minAgeText) ?? 65)),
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
