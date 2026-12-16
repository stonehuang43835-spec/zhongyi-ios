import SwiftUI

/// 对照 Android `DevicesActivity`：
/// 设备列表（状态 chip / 最近同步 / 同步 / 解绑）→ 近 7 天可穿戴汇总 → 配对码（生成 + 输入绑定）。
struct DevicesView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var devices: [[String: Any]] = []
    @State private var summary: [String: Any] = [:]
    @State private var loading = false
    @State private var errorText: String?
    @State private var message: String?
    @State private var pairingCode = ""
    @State private var inputCode = ""
    @State private var creatingPairing = false
    @State private var unbinding: String?
    @State private var pendingUnbind: [String: Any]?
    @State private var deviceName = ""
    @State private var platform = "generic"
    /// 2026-12-15（第 149 轮）：成员显示名，用于解绑对话框点名
    /// （对齐 Android `memberName`）。`session.displayName` 只在康养师登录时赋值，
    /// 普通用户为空，所以这里自己取。
    @State private var memberDisplayName = ""
    @State private var creatingDevice = false
    private let platforms: [(String, String)] = [
        ("generic", "通用设备"), ("apple_health", "Apple 健康"), ("health_connect", "Health Connect"),
        ("huawei", "华为"), ("xiaomi", "小米"), ("other", "其他")
    ]
    @StateObject private var health = HealthKitService.shared
    @StateObject private var appleSync = AppleHealthSync.shared

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    healthCard
            capabilitiesCard
                    NavigationLink {
                        WearableNativeView()
                    } label: {
                        HeroCard {
                            HStack(spacing: 10) {
                                IconCircle(systemName: "applewatch", tint: Tokens.purple)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("智能穿戴设备")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(Tokens.ink)
                                    Text("扫描 / 连接 / 读取（与安卓同一入口）")
                                        .font(.system(size: 11))
                                        .foregroundStyle(Tokens.sub)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Tokens.sub)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    if !summaryItems.isEmpty { summaryCard }
                    devicesSection
                    addDeviceCard
                    pairingCard
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                    Text("iOS 端已接入 Veepoo/HBand 官方蓝牙 SDK（扫描/连接/密码校验/电量/心率/步数）；真机实测尚未进行，模拟器上蓝牙不可用。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .refreshable { await load() }
        }
        .navigationTitle("设备与数据")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .alert("解绑设备", isPresented: Binding(
            get: { pendingUnbind != nil },
            set: { if !$0 { pendingUnbind = nil } }
        )) {
            Button("取消", role: .cancel) { pendingUnbind = nil }
            Button("仅解绑", role: .destructive) {
                if let id = pendingUnbind?.str("id") { Task { await unbind(id, clearDeviceData: false) } }
                pendingUnbind = nil
            }
            // 2026-12-12 新功能 2：清的是设备里的数据（恢复出厂），不是 App 记录
            Button("解绑并清除设备数据", role: .destructive) {
                if let id = pendingUnbind?.str("id") { Task { await unbind(id, clearDeviceData: true) } }
                pendingUnbind = nil
            }
        } message: {
            // 2026-12-15（第 149 轮）：对齐 Android —— 点名该设备向谁同步。
            Text((memberDisplayName.isEmpty
                  ? "解绑后这台设备将不再向该成员同步数据；App 里的历史记录会保留，可稍后重新配对。"
                  : "解绑后这台设备将不再向「\(memberDisplayName)」同步数据；App 里的历史记录会保留，可稍后重新配对。")
                 + "\n「仅解绑」会保留 App 里的历史记录，设备端数据不动\n"
                 + "「解绑并清除设备数据」会同时清空设备里保存的健康历史（恢复出厂），"
                 + "设备会自动关机；此操作不可撤销。")
        }
    }

    private var capabilitiesCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                SectionTitle(title: "设备能力 / 更多查看")
                Text("查看当前账号下的设备、接入通道与 IZ18 规格矩阵。")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                NavigationLink { DeviceCapabilitiesView() } label: {
                    Text("查看设备能力")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Tokens.purpleDeep)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 42)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                // 2026-12-13：EcgMeasureView 此前写好但全仓 0 引用（死页），
                // 用户侧表现为「iOS 没有心电图」。这里补入口，与 Android
                // EcgMeasureActivity、Harmony ecgView 对齐（ECG 恒支持，不按型号隐藏）。
                NavigationLink { EcgMeasureView() } label: {
                    Text("心电图测量")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Tokens.purpleDeep)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 42)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
    private var healthCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "Apple 健康")
                Text("授权后读取步数、心率等健康数据，把 App 内主动测量的结果写回健康。")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 14) {
                    Text("步数 \(health.todaySteps.map { String($0) } ?? "--")")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                    Text("最近心率 \(health.latestHeartRate.map { String($0) } ?? "--")")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Tokens.ink)
                }
                if let error = health.lastError {
                    Banner(text: error)
                }
                HStack(spacing: 10) {
                    Button {
                        Task { await health.requestAuthorization() }
                    } label: {
                        Text(health.authorized ? "重新授权" : "授权 Apple 健康")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 46)
                            .background(Tokens.purple)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    Button {
                        Task { await health.refresh() }
                    } label: {
                        Text("刷新")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Tokens.purpleDeep)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 46)
                            .background(Tokens.lavender)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    Button {
                        Task { await appleSync.sync() }
                    } label: {
                        Text(appleSync.busy ? "同步中…" : "同步到档案")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 46)
                            .background(Tokens.green)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(appleSync.busy)
                }
                if !appleSync.statusText.isEmpty {
                    Text(appleSync.statusText)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .task { if health.available { await health.refresh() } }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("DEVICES & DATA")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Tokens.purple)
            Text("设备与数据")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tokens.ink)
            Text("绑定、同步与能力矩阵与安卓/鸿蒙同一份服务端数据。")
                .font(.system(size: 13))
                .foregroundStyle(Tokens.sub)
        }
    }

    private var summaryItems: [(String, String, String)] {
        let meta: [String: (String, String)] = [
            "steps": ("步数", "步"), "sleep": ("睡眠", "h"), "heart_rate": ("心率", "bpm"),
            "blood_pressure": ("血压", "mmHg"), "spo2": ("血氧", "%")
        ]
        let types = summary.obj("types")
        var list: [(String, String, String)] = []
        for (key, title) in meta {
            guard let node = types[key] as? [String: Any] else { continue }
            var value = node.wearableLatestText ?? ""
            guard !value.isEmpty else { continue }
            list.append((title.0, value, title.1))
        }
        return list
    }

    private var summaryCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionTitle(title: "近 7 天汇总")
                    Spacer()
                    Text("来自已绑定/同步设备")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(summaryItems, id: \.0) { item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.0).font(.system(size: 12)).foregroundStyle(Tokens.sub)
                            HStack(alignment: .firstTextBaseline, spacing: 2) {
                                Text(item.1).font(.system(size: 17, weight: .semibold)).foregroundStyle(Tokens.ink)
                                Text(item.2).font(.system(size: 10)).foregroundStyle(Tokens.sub)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(Tokens.background)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
        }
    }

    private var devicesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if loading && devices.isEmpty {
                HeroCard { LoadingBar() }
            } else if devices.isEmpty {
                HeroCard {
                    EmptyState(icon: "externaldrive", title: "还没有绑定设备",
                               message: "生成配对码在设备端输入，或先在安卓/鸿蒙端绑定后这里会自动显示。")
                }
            } else {
                ForEach(Array(devices.enumerated()), id: \.offset) { _, device in
                    deviceCard(device)
                }
            }
        }
    }

    private func deviceCard(_ device: [String: Any]) -> some View {
        let name = device.str("display_name") ?? device.str("name") ?? "穿戴设备"
        let profile = device.str("profile_id") ?? device.str("model") ?? ""
        let status = device.str("status") ?? ""
        let mac = device.str("external_id") ?? device.str("mac") ?? ""
        let deviceId = device.str("id") ?? ""
        let lastSync = device.str("last_sync_at") ?? device.str("updated_at") ?? ""
        let revoked = status == "revoked"
        return HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    IconCircle(systemName: "applewatch", tint: revoked ? Tokens.sub : Tokens.purple)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(revoked ? Tokens.sub : Tokens.ink)
                        Text([profileLabel(profile) == name ? "" : profileLabel(profile), maskMAC(mac)]
                            .filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                        Text(lastSync.isEmpty ? "尚未同步" : "最近同步 \(String(lastSync.prefix(16)).replacingOccurrences(of: "T", with: " "))")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                    Spacer()
                    Chip(text: statusLabel(status), tint: revoked ? Tokens.sub : Tokens.green)
                }
                if !revoked && !deviceId.isEmpty {
                    HStack(spacing: 10) {
                        actionButton(L10n.t("device.sync_once", session.language), Tokens.purple) { Task { await sync(deviceId) } }
                        actionButton(L10n.t("device.unbind", session.language), Tokens.hermes) { pendingUnbind = device }
                        Spacer()
                    }
                }
            }
        }
    }

    private func actionButton(_ title: String, _ tint: Color, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tint)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(tint.opacity(0.12))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var addDeviceCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "添加新设备")
                Text("创建后会生成配对码；配对成功后设备状态变为「已绑定」，并不代表当前蓝牙在线。")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                InputField(placeholder: "设备名称（如 小米手环 8）", text: $deviceName)
                Text("设备平台")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 8) {
                    ForEach(platforms, id: \.0) { item in
                        Button {
                            platform = item.0
                        } label: {
                            Text(item.1)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(platform == item.0 ? .white : Tokens.purpleDeep)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 36)
                                .background(platform == item.0 ? Tokens.purple : Tokens.card)
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Tokens.chipBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
                PrimaryButton(title: creatingDevice ? "正在创建…" : "创建待配对设备", enabled: !creatingDevice && !deviceName.trimmingCharacters(in: .whitespaces).isEmpty) {
                    Task { await createDevice() }
                }
            }
        }
    }

    @MainActor
    private func createDevice() async {
        guard let memberId = session.memberId else { return }
        let name = deviceName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        creatingDevice = true
        defer { creatingDevice = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/devices", method: "POST",
                body: ["member_id": memberId, "name": name, "platform": platform],
                token: session.token, language: session.language))
            if let code = data.str("pairing_code"), !code.isEmpty {
                pairingCode = code
                message = "设备已创建，配对码 \(code)"
            } else {
                message = "设备已创建"
            }
            deviceName = ""
            errorText = nil
            await load()
        } catch {
            errorText = "创建设备失败：\(error.localizedDescription)"
        }
    }

    private var pairingCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "配对码绑定")
                if pairingCode.isEmpty {
                    GhostButton(title: creatingPairing ? "生成中…" : "生成配对码", icon: "qrcode") {
                        Task { await createPairing() }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("配对码")
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                        Text(pairingCode)
                            .font(.system(size: 24, weight: .bold, design: .monospaced))
                            .foregroundStyle(Tokens.purple)
                        Text("在设备端输入该码完成绑定；生成后 10 分钟内有效。")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                }
                HStack(spacing: 10) {
                    InputField(placeholder: "输入配对码", text: $inputCode)
                    actionButton("绑定", Tokens.purple) { Task { await pair() } }
                }
            }
        }
    }

    private func profileLabel(_ profile: String) -> String {
        switch profile {
        case "veepoo_iz18": return "IZ18 智能戒指"
        case "veepoo_c16": return "C16 智能手环"
        case "yucheng_ring": return "玉成戒指"
        case "": return ""
        default: return profile
        }
    }

    private func statusLabel(_ status: String) -> String {
        switch status {
        case "active": return "已绑定"
        case "revoked": return "已解绑"
        case "pending": return "待配对"
        case "": return "未知"
        default: return status
        }
    }

    private func maskMAC(_ mac: String) -> String {
        guard mac.count >= 8 else { return mac }
        return "MAC ••••:\(String(mac.suffix(5)))"
    }

    @MainActor
    private func createPairing() async {
        guard let token = session.token, let memberId = session.memberId else { return }
        creatingPairing = true
        defer { creatingPairing = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/devices",
                method: "POST",
                body: ["member_id": memberId, "platform": "ios"],
                token: token,
                language: session.language
            ))
            pairingCode = data.str("pairing_code") ?? ""
            if pairingCode.isEmpty { errorText = "服务端未返回配对码" }
            await load()
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func pair() async {
        guard let token = session.token, let memberId = session.memberId else { return }
        let code = inputCode.trimmingCharacters(in: .whitespaces)
        guard !code.isEmpty else { return }
        do {
            _ = try await APIClient.payload(
                "/api/v1/devices/pair",
                method: "POST",
                body: ["pairing_code": code, "member_id": memberId],
                token: token,
                language: session.language
            )
            message = "设备已绑定"
            inputCode = ""
            await load()
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func sync(_ deviceId: String) async {
        guard let token = session.token else { return }
        do {
            _ = try await APIClient.payload(
                "/api/v1/devices/\(deviceId)/sync",
                method: "POST",
                body: [:],
                token: token,
                language: session.language
            )
            message = "已请求同步"
            await load()
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    /// 解绑（2026-12-12 新功能 2：两段式 + 可选清除设备端数据）。
    ///
    /// - clearDeviceData=false：只解绑，App 记录保留，设备端不动。
    /// - clearDeviceData=true ：额外下发“清空设备数据/恢复出厂”。
    ///   iOS 侧能力：Veepoo `veepooSDKClearDeviceData()`（SDK 明确无回调）、CoolWear `CE_ClearDataCmd`；
    ///   **玉成 YC 未集成 iOS SDK**，服务端会返回 clear_supported=false，这里如实按 unsupported 上报。
    private func unbind(_ deviceId: String, clearDeviceData: Bool) async {
        guard let token = session.token else { return }
        unbinding = deviceId
        defer { unbinding = nil }
        var clearToken = ""
        var clearResult = "not_attempted"
        do {
            // 第 1 步：校验归属 + 拿能力判定/清除令牌
            let prepareRaw = try await APIClient.payload(
                "/api/v1/devices/unbind/prepare",
                method: "POST",
                body: ["device_id": deviceId,
                       "clear_device_data": clearDeviceData,
                       "ios": true],
                token: token,
                language: session.language
            )
            let prepareRoot = (prepareRaw as? [String: Any]) ?? [:]
            let prepared = (prepareRoot["Data"] as? [String: Any]) ?? prepareRoot
            if clearDeviceData {
                let supported = (prepared["clear_supported"] as? Bool) ?? false
                clearToken = (prepared["clear_token"] as? String) ?? ""
                if !supported || clearToken.isEmpty {
                    clearResult = DeviceFactoryReset.unsupported
                } else {
                    clearResult = DeviceFactoryReset.clear()
                }
            }
            // 第 2 步：落审计并解绑
            if clearDeviceData {
                _ = try await APIClient.payload(
                    "/api/v1/devices/unbind/confirm",
                    method: "POST",
                    body: ["device_id": deviceId,
                           "clear_token": clearToken,
                           "clear_result": clearResult,
                           "clear_detail": ""],
                    token: token,
                    language: session.language
                )
            } else {
                _ = try await APIClient.payload(
                    "/api/v1/devices/unbind-external",
                    method: "POST",
                    body: ["external_id": pendingUnbind?.str("external_id") ?? "",
                           "member_id": session.memberId ?? ""],
                    token: token,
                    language: session.language
                )
            }
            switch clearResult {
            case "cleared": message = "已解绑，设备数据已清除，设备已关机"
            case "unsupported": message = "已解绑；该型号无法从 App 清除设备数据，可在设备菜单恢复出厂"
            case "write_failed": message = "已解绑；设备数据未能清除，请重试或在设备菜单恢复出厂"
            case "no_response": message = "已解绑；清除指令已下发（系统无法确认结果）"
            default: message = "设备已解绑"
            }
            // 2026-12-13（REC-016，真机教训）：密码清理必须**按清除结果分情况**。
            // 设备实际没恢复出厂时（no_response / write_failed），固件里仍是旧密码，
            // 清掉本地缓存会让下次用出厂值 0000 去连 → 全程 CHECK_FAIL（连不上、改密也失败）。
            // 只有 clearResult == "cleared" 才清密码。
            let previousMac = pendingUnbind?.str("external_id") ?? ""
            if clearResult == "cleared" && !previousMac.isEmpty {
                DevicePasswordStore.shared.clear(for: previousMac)
            }
            await load()
        } catch {
            errorText = error.localizedDescription
        }
    }

    /// 读取当前成员显示名（对齐 Android 从 `/records/members/` 解析 `memberName`）。
    @MainActor
    private func loadMemberName(_ memberId: String) async {
        guard memberDisplayName.isEmpty else { return }
        guard let raw = try? await APIClient.payload(
            "/api/v1/records/members/\(memberId)",
            token: session.token, language: session.language) else {
            return
        }
        let dossier = APIClient.dict(raw)
        let name = dossier.obj("member").str("name") ?? ""
        if !name.isEmpty { memberDisplayName = name }
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            async let devicesData = session.api.devices(memberId: memberId)
            async let summaryData = session.api.wearableSummary(memberId: memberId, days: 7)
            devices = try await devicesData
            summary = (try? await summaryData) ?? [:]
            // 2026-12-15（第 149 轮）：对齐 Android —— 解析成员名用于解绑提示。
            await loadMemberName(memberId)
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
