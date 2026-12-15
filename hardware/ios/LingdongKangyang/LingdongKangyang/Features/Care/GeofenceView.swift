import CoreLocation
import SwiftUI

/// 电子围栏：对照 Android `GeofenceActivity`（271 行）。
///
/// <p>**2026-12-15 对齐改造**：原 iOS 版要求用户**手填经纬度**，
/// 普通老人不可能知道家里坐标；Android 是用 `currentPosition()`
/// 直接取「站在家里」的当前点。本版改为同样逻辑。</p>
///
/// <p>同时补齐 Android 有的三处：<br>
/// ① 每个围栏显示「半径 N 米 · 进入提醒/不提醒 · 离开提醒/不提醒 · 目前在范围内/外/尚未判断」<br>
/// ② 删除前 `confirmationDialog` 确认（Android 是长按 + `confirmDelete`）<br>
/// ③ 空态引导「建议先加『家』：站在家里点下面的按钮…」</p>
struct GeofenceView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var fences: [[String: Any]] = []
    @State private var name = "家"
    @State private var radius = "300"
    @State private var notifyEnter = true
    @State private var notifyLeave = true
    @State private var loading = false
    @State private var saving = false
    @State private var locating = false
    @State private var message: String?
    @State private var errorText: String?
    @State private var deleteTarget: (id: String, name: String)?

    @StateObject private var locator = GeofenceLocator()

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(
                        eyebrow: "GEOFENCE",
                        title: L10n.t("geofence.title", session.language),
                        subtitle: L10n.t("geofence.intro", session.language))
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }

                    addCard
                    statusLine

                    if loading && fences.isEmpty { HeroCard { LoadingBar() } }

                    if fences.isEmpty && !loading {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(L10n.t("geofence.empty", session.language))
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Tokens.ink)
                                Text(L10n.t("geofence.emptyHint", session.language))
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    ForEach(Array(fences.enumerated()), id: \.offset) { _, fence in
                        fenceRow(fence)
                    }

                    Text(L10n.t("geofence.footer", session.language))
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle(L10n.t("geofence.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .confirmationDialog(
            L10n.t("geofence.delete", session.language),
            isPresented: Binding(get: { deleteTarget != nil },
                                 set: { if !$0 { deleteTarget = nil } }),
            presenting: deleteTarget
        ) { target in
            Button(L10n.t("common.delete", session.language), role: .destructive) {
                Task { await delete(target.id) }
                deleteTarget = nil
            }
            Button(L10n.t("common.cancel", session.language), role: .cancel) {
                deleteTarget = nil
            }
        } message: { target in
            Text(L10n.t("geofence.deleteConfirm", session.language).replacingOccurrences(
                of: "{name}", with: target.name))
        }
    }

    // MARK: 新增围栏（用当前位置，不手填坐标）

    private var addCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: L10n.t("geofence.add", session.language))
                InputField(placeholder: L10n.t("geofence.namePlaceholder", session.language),
                           text: $name)
                InputField(placeholder: L10n.t("geofence.radiusPlaceholder", session.language),
                           text: $radius)
                Toggle(isOn: $notifyEnter) {
                    Text(L10n.t("geofence.notifyEnter", session.language))
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.ink)
                }
                .tint(Tokens.purple)
                Toggle(isOn: $notifyLeave) {
                    Text(L10n.t("geofence.notifyLeave", session.language))
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.ink)
                }
                .tint(Tokens.purple)

                GhostButton(
                    title: locating ? L10n.t("geofence.locating", session.language)
                                   : L10n.t("geofence.useCurrent", session.language),
                    icon: "location.fill") {
                    Task { await createAtCurrentPosition() }
                }
            }
        }
    }

    private var statusLine: some View {
        Group {
            if !fences.isEmpty {
                Text(L10n.t("geofence.count", session.language)
                        .replacingOccurrences(of: "{n}", with: "\(fences.count)"))
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
            }
        }
    }

    /// 单个围栏行：半径 · 进入/离开提醒 · 范围状态（对齐 Android `render`）。
    private func fenceRow(_ fence: [String: Any]) -> some View {
        let nameText = fence.str("name") ?? L10n.t("geofence.fence", session.language)
        let enabled = fence["enabled"] == nil || fence.flag("enabled")
        let radiusM = fence.integer("radius_m") ?? 300
        let enter = fence["notify_enter"] == nil || fence.flag("notify_enter")
        let leave = fence["notify_leave"] == nil || fence.flag("notify_leave")
        let insideText = insideLabel(fence)

        return HeroCard {
            HStack(spacing: 10) {
                IconCircle(systemName: "circle.dashed", tint: Tokens.purple)
                VStack(alignment: .leading, spacing: 3) {
                    Text(enabled ? nameText
                                 : nameText + L10n.t("geofence.disabled", session.language))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    // 2026-12-15：原实现把 5 段字符串用 `+` 串在一起，且中间有嵌套三元，
                    // 触发 "the compiler is unable to type-check this expression in
                    // reasonable time"。拆成局部变量后每步类型明确，编译瞬间完成。
                    Text(radiusLine(radiusM: radiusM, enter: enter, leave: leave,
                                    insideText: insideText))
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button {
                    if let id = fence.str("id") {
                        deleteTarget = (id: id, name: nameText)
                    }
                } label: {
                    Text(L10n.t("common.delete", session.language))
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
        .contextMenu {
            Button(role: .destructive) {
                if let id = fence.str("id") { deleteTarget = (id: id, name: nameText) }
            } label: {
                SwiftUI.Label(L10n.t("geofence.delete", session.language), systemImage: "trash")
            }
        }
    }

    /// 把「半径 · 进入提醒 · 离开提醒 · 范围状态」拼成一行。
    /// 拆出来的目的是避免长表达式 + 嵌套三元导致编译器类型推断超时。
    private func radiusLine(radiusM: Int, enter: Bool, leave: Bool,
                            insideText: String) -> String {
        let lang = session.language
        let radiusPart = L10n.t("geofence.radius", lang) + " " + String(radiusM) + " "
            + L10n.t("geofence.meter", lang)
        let enterPart = enter ? L10n.t("geofence.enterOn", lang)
                              : L10n.t("geofence.enterOff", lang)
        let leavePart = leave ? L10n.t("geofence.leaveOn", lang)
                              : L10n.t("geofence.leaveOff", lang)
        return [radiusPart, enterPart, leavePart, insideText].joined(separator: " · ")
    }

    /// 范围状态三态：`尚未判断` / `目前在范围内` / `目前在范围外`。
    ///
    /// 注意：`flag(_:)` 返回 **非可选 `Bool`**（缺字段时给 false），
    /// 无法区分「字段不存在」与「值为 false」。
    /// 要对齐 Android `item.isNull("last_inside") ? "尚未判断" : ...`，
    /// 必须先判断 key 是否存在。
    private func insideLabel(_ fence: [String: Any]) -> String {
        guard let raw = fence["last_inside"], !(raw is NSNull) else {
            return L10n.t("geofence.unknown", session.language)
        }
        return fence.flag("last_inside")
            ? L10n.t("geofence.inside", session.language)
            : L10n.t("geofence.outside", session.language)
    }

    // MARK: 数据

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else {
            errorText = L10n.t("geofence.needMember", session.language)
            return
        }
        loading = true
        defer { loading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/locations/members/\(memberId)/fences",
                token: session.token, language: session.language))
            fences = (data["items"] as? [[String: Any]]) ?? []
            errorText = nil
        } catch {
            errorText = L10n.t("geofence.loadFailed", session.language)
                + " " + error.localizedDescription
        }
    }

    /// 取当前位置建围栏（对齐 Android `addFence()` → `currentPosition()`）。
    @MainActor
    private func createAtCurrentPosition() async {
        guard let memberId = session.memberId, !memberId.isEmpty else {
            errorText = L10n.t("geofence.needMember", session.language)
            return
        }
        let radiusValue = Int(radius) ?? 300
        guard radiusValue >= 50, radiusValue <= 5000 else {
            errorText = L10n.t("geofence.radiusRange", session.language)
            return
        }
        locating = true
        defer { locating = false }

        let coords: CLLocationCoordinate2D?
        do {
            coords = try await locator.current()
        } catch {
            errorText = L10n.t("geofence.noLocation", session.language)
            return
        }
        guard let coord = coords else {
            errorText = L10n.t("geofence.noLocation", session.language)
            return
        }

        saving = true
        defer { saving = false }
        var body: [String: Any] = [:]
        body["name"] = name.isEmpty ? "家" : name
        body["lat"] = coord.latitude
        body["lng"] = coord.longitude
        body["radius_m"] = radiusValue
        body["notify_enter"] = notifyEnter
        body["notify_leave"] = notifyLeave
        body["enabled"] = true
        do {
            _ = try await APIClient.payload(
                "/api/v1/locations/members/\(memberId)/fences", method: "POST", body: body,
                token: session.token, language: session.language)
            message = L10n.t("geofence.added", session.language)
            errorText = nil
            await load()
        } catch {
            errorText = L10n.t("geofence.addFailed", session.language)
                + " " + error.localizedDescription
        }
    }

    @MainActor
    private func delete(_ id: String) async {
        do {
            _ = try await APIClient.payload(
                "/api/v1/locations/fences/\(id)", method: "DELETE",
                token: session.token, language: session.language)
            message = L10n.t("geofence.deleted", session.language)
            errorText = nil
            await load()
        } catch {
            errorText = L10n.t("geofence.deleteFailed", session.language)
                + " " + error.localizedDescription
        }
    }
}

/// 取一次当前位置（对齐 Android 的 `LocationManager.getLastKnownLocation` 语义：
/// 优先用最近已知位置，取不到再请求一次定位）。
@MainActor
final class GeofenceLocator: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocationCoordinate2D?, Error>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func current() async throws -> CLLocationCoordinate2D? {
        // 已有权限时，先试最近已知位置（快且省电，符合「站在家里点一下」场景）
        if let last = manager.location,
           abs(last.timestamp.timeIntervalSinceNow) < 300 {
            return last.coordinate
        }
        let status = manager.authorizationStatus
        if status == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else if status == .denied || status == .restricted {
            throw NSError(domain: "Geofence", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "定位权限被拒绝"])
        }
        manager.startUpdatingLocation()
        return try await withCheckedThrowingContinuation { cont in
            self.continuation = cont
            // 8 秒超时，避免一直等不到定位点
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
                guard let self, let c = self.continuation else { return }
                self.continuation = nil
                self.manager.stopUpdatingLocation()
                c.resume(returning: self.manager.location?.coordinate)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager,
                                     didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            guard let cont = self.continuation else { return }
            self.continuation = nil
            manager.stopUpdatingLocation()
            cont.resume(returning: locations.last?.coordinate)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager,
                                     didFailWithError error: Error) {
        Task { @MainActor in
            guard let cont = self.continuation else { return }
            self.continuation = nil
            manager.stopUpdatingLocation()
            cont.resume(throwing: error)
        }
    }
}
