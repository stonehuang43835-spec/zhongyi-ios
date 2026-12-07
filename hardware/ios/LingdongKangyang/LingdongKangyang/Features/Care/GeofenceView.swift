import SwiftUI

/// 电子围栏：对照 Android `GeofenceActivity`（/locations/members/{id}/fences）。
struct GeofenceView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var fences: [[String: Any]] = []
    @State private var name = "家"
    @State private var radius = "300"
    @State private var lat = ""
    @State private var lng = ""
    @State private var loading = false
    @State private var saving = false
    @State private var message: String?
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "GEOFENCE", title: "电子围栏",
                               subtitle: "设置安全区域，老人离开或进入时通知家人。")
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(title: "新增围栏")
                            InputField(placeholder: "名称（如 家 / 小区）", text: $name)
                            HStack(spacing: 10) {
                                InputField(placeholder: "纬度 lat", text: $lat)
                                InputField(placeholder: "经度 lng", text: $lng)
                            }
                            InputField(placeholder: "半径（米，默认 300）", text: $radius)
                            GhostButton(title: saving ? "保存中…" : "添加围栏", icon: "plus.circle.fill") {
                                Task { await create() }
                            }
                        }
                    }
                    if loading && fences.isEmpty { HeroCard { LoadingBar() } }
                    ForEach(Array(fences.enumerated()), id: \.offset) { _, fence in
                        HeroCard {
                            HStack(spacing: 10) {
                                IconCircle(systemName: "circle.dashed", tint: Tokens.purple)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(fence.str("name") ?? "围栏")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(Tokens.ink)
                                    Text("半径 \(fence["radius_m"].map { "\($0)" } ?? "300") 米 · \(fence["enabled"].map { "\($0)" } ?? "true")")
                                        .font(.system(size: 11))
                                        .foregroundStyle(Tokens.sub)
                                }
                                Spacer()
                                Button {
                                    if let id = fence.str("id") { Task { await delete(id) } }
                                } label: {
                                    Text("删除")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(Tokens.hermes)
                                        .padding(.horizontal, 10)
                                        .frame(minHeight: 30)
                                        .background(Tokens.hermes.opacity(0.12))
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle("电子围栏")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/locations/members/\(memberId)/fences",
                token: session.token, language: session.language))
            fences = (data["items"] as? [[String: Any]]) ?? []
            errorText = nil
        } catch {
            errorText = "围栏读取失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func create() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        guard let latValue = Double(lat), let lngValue = Double(lng) else {
            errorText = "请填写有效的经纬度"
            return
        }
        saving = true
        defer { saving = false }
        let body: [String: Any] = [
            "name": name.isEmpty ? "围栏" : name,
            "lat": latValue, "lng": lngValue,
            "radius_m": Int(radius) ?? 300,
            "notify_enter": true, "notify_leave": true, "enabled": true
        ]
        do {
            _ = try await APIClient.payload(
                "/api/v1/locations/members/\(memberId)/fences", method: "POST", body: body,
                token: session.token, language: session.language)
            message = "围栏已添加"
            errorText = nil
            await load()
        } catch {
            errorText = "添加失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func delete(_ id: String) async {
        do {
            _ = try await APIClient.payload(
                "/api/v1/locations/fences/\(id)", method: "DELETE",
                token: session.token, language: session.language)
            await load()
        } catch {
            errorText = "删除失败：\(error.localizedDescription)"
        }
    }
}
