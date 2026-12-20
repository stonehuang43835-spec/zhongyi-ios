import SwiftUI

/// 智能穿戴页的状态机与业务逻辑——逐条对齐 Android `YuchengRingActivity`（2946 行）。
///
/// 关键不变量（照搬 Android 注释里的真机教训）：
/// ① 连接超时 20 秒必须有兜底（`设备无响应：请把设备放上充电器 10–15 秒唤醒后重试`）；
/// ② 密码回退序列 `0000` → 本地缓存 → 邀请用户输入，且**收到回调≠通过**；
/// ③ **连上就绑定**，不等"读到指标"（否则「连接成功却不进我的设备」）；
/// ④ 解绑两段式（prepare → 设备指令 → confirm），密码缓存**只有 `cleared` 才清**；
/// ⑤ 连上后必弹设置新密码，同一时刻只允许一个设置页；
/// ⑥ ECG 入口只看能力位，不看 native 是否加载（P0：硬件能力禁止屏蔽）。
@MainActor
final class WearablePageModel: ObservableObject {
    // MARK: 展示状态
    @Published var title = ""
    @Published var status = ""
    @Published var statusHint = ""
    @Published var connectedName = ""
    @Published var connectedProfileLabel: String?
    @Published var scanning = false
    @Published var reading = false
    @Published var measuring = false
    @Published var showProgress = false
    @Published var progressPercent = 0
    @Published var errorText: String?
    @Published var snapshot: WearableSnapshot?
    @Published var devices: [WearableDiscovered] = []
    @Published var savedDevices: [DeviceIdentity.SavedDevice] = []
    @Published var activeMac = ""
    @Published var macInput = ""

    // MARK: 密码
    @Published var showPasswordSetup = false
    @Published var showBindingPassword = false
    @Published var bindingPwdInput = ""
    var passwordMac = ""
    var passwordDeviceName = ""
    var connectedDeviceId = ""

    // MARK: 实测结果
    @Published var showMeasureResult = false
    @Published var measureTitle = ""
    @Published var measureAnalysis = ""

    // MARK: 解绑 / 冲突
    @Published var showUnbindDialog = false
    @Published var showClearConfirm = false
    @Published var showConflictDialog = false
    @Published var conflictMessage = ""

    // MARK: 能力位（对齐 Android WearableCapabilities）
    @Published var supportsBloodPressure = false
    @Published var supportsTemperature = false
    @Published var supportsEcg = false
    @Published var supportsWomenHealth = false

    // MARK: 内部
    private var service: WearableService { WearableAutoSync.shared.service }
    private var token: String?
    private var language = "zh-CN"
    private var memberId = ""
    private var lastSyncAt: Date?
    /// 刚完成绑定（决定是否**必须**弹设置新密码，不被本地缓存短路）。
    private var bindJustCompleted = false
    /// 已弹过设置页，避免重复弹（对齐 Android `devicePwdPrompted`）。
    private var pwdPrompted = false
    /// 设置页正在展示（对齐 Android `pwdGuideInFlight`）。
    private var pwdGuideInFlight = false
    /// 待处理排队设备（对齐 Android `pendingPwdGuideMac`）。
    private var pendingPwdMac = ""
    private var pendingPwdName = ""

    var isConnected: Bool { service.isConnected }

    // MARK: - 进入页面

    func load(session: SessionStore) async {
        token = session.token
        language = session.language
        memberId = session.memberId ?? ""
        title = L10n.t("wearable.title", language)
        refreshSavedDevices()
        refreshCapabilities()
        if status.isEmpty {
            status = L10n.t("wearable.status.ready", language)
            statusHint = L10n.t("wearable.statusHint", language)
        }
        // 已连接过：恢复展示，不再重复发起连接（对齐 Android onResume 分支）
        // 注意用闭包而非 `\.mac ==` 键路径比较（后者在 Swift 5.9 下无法推断）。
        if let saved = savedDevices.first(where: { $0.mac == activeMac }), service.isConnected {
            connectedName = saved.name
            connectedProfileLabel = saved.profileLabel
            status = L10n.t("wearable.status.connected", language) + "（\(saved.name)）"
        }
    }

    // MARK: - 扫描

    func startScan(session: SessionStore) async {
        guard !scanning else { return }
        scanning = true
        errorText = nil
        devices = []
        status = L10n.t("wearable.status.scanning", language)
        statusHint = L10n.t("wearable.statusHint", language)
        defer { scanning = false }
        do {
            let found = try await service.scan()
            devices = found
                .map {
                    WearableDiscovered(
                        mac: WearableMac.normalize($0.id).isEmpty ? $0.id : WearableMac.normalize($0.id),
                        name: $0.name.isEmpty ? L10n.t("wearable.unnamed", language) : $0.name,
                        rssi: -127)
                }
                // 扫描结束后一次性置顶：只按当前账号实际绑定/当前设备，不按具体型号猜。
                .sorted { lhs, rhs in
                    let bound = Set(savedDevices.map { $0.mac })
                    let lp = lhs.mac == activeMac || bound.contains(lhs.mac)
                    let rp = rhs.mac == activeMac || bound.contains(rhs.mac)
                    if lp != rp { return lp }
                    return lhs.name.localizedCompare(rhs.name) == .orderedAscending
                }
            status = devices.isEmpty
                ? L10n.t("wearable.status.none", language)
                : L10n.t("wearable.status.found", language) + "（\(devices.count)）"
        } catch {
            errorText = friendly(error)
            status = L10n.t("wearable.status.scanFailed", language)
        }
    }

    // MARK: - 连接

    func connect(device: WearableDiscovered, session: SessionStore) async {
        await connectMac(device.mac, nameHint: device.name, session: session)
    }

    /// 按 MAC 连接（对齐 Android `connectDeviceByMac`，含 MAC 规范化与非法提示）。
    func connectByMac(session: SessionStore) async {
        let normalized = WearableMac.normalize(macInput)
        guard !normalized.isEmpty else {
            status = L10n.t("wearable.mac.invalid", language)
            errorText = WearableStatusText.macFormat
            return
        }
        macInput = normalized
        await connectMac(normalized, nameHint: "", session: session)
    }

    private func connectMac(_ rawMac: String, nameHint: String, session: SessionStore) async {
        let mac = WearableMac.normalize(rawMac)
        guard !mac.isEmpty else {
            status = L10n.t("wearable.mac.invalid", language)
            return
        }
        errorText = nil
        status = L10n.t("wearable.status.connecting", language)
        do {
            try await service.connect(mac: mac, nameHint: nameHint)
        } catch {
            // 对齐 Android REC-019：连接超时/失败必须有明确出口，不能永远停在「正在连接…」
            status = L10n.t("wearable.status.noResponse", language)
            errorText = friendly(error)
            return
        }

        // —— 密码校验（REC-018）：是否有密码能力先看平台身份 ——
        var pwdOk = true
        if DeviceIdentity.shared.requiresPassword(mac: mac) {
            let saved = DevicePasswordStore.shared.password(for: mac)
            pwdOk = await service.verifyPassword(saved)
            if !pwdOk {
                // 回退：本地缓存失败 → 邀请用户输入
                passwordMac = mac
                bindingPwdInput = ""
                showBindingPassword = true
                status = L10n.t("wearable.status.pwdWrong", language)
                await service.disconnect()
                return
            }
        }
        guard pwdOk else { return }

        // —— 连接成功：写身份 + 切当前设备（REC-020/REC-029）——
        let name = nameHint.isEmpty ? L10n.t("wearable.device", language) : nameHint
        let platform = platformOf(mac: mac, name: name)
        let profile = profileOf(mac: mac, name: name)
        DeviceIdentity.shared.save(mac: mac, platform: platform, profileId: profile, name: name)
        activeMac = mac
        connectedName = name
        connectedProfileLabel = DeviceIdentity.SavedDevice(
            mac: mac, name: name, platform: platform,
            profileId: profile, boundAt: 0).profileLabel
        status = L10n.t("wearable.status.connected", language) + "（\(name)）"
        refreshCapabilities()

        bindJustCompleted = true
        refreshSavedDevices()

        // —— 连上就绑定（WEAR-011）：不等「读到指标」——
        await ensureBound(mac: mac, name: name, session: session)

        // —— 必弹设置新密码（REC-022/REC-027）——
        promptSetPasswordIfNeeded(mac: mac, name: name)

        // —— 顺手读一次 ——
        await readAndSyncInternal(session: session)
    }

    /// 提交用户输入的绑定密码（对齐 Android `showEnterPasswordDialog`）。
    ///
    /// **不要重连**（REC-031）：密码校验走已建立的 GATT 连接，重连会因设备未释放而超时。
    func submitBindingPassword(session: SessionStore) async {
        let typed = bindingPwdInput.trimmingCharacters(in: .whitespaces)
        guard typed.count == 4, typed.allSatisfy(\.isNumber) else {
            errorText = WearableStatusText.pwdHint4
            return
        }
        let ok = await service.verifyPassword(typed)
        guard ok else {
            errorText = WearableStatusText.pwdVerifyFailed
            showBindingPassword = true
            return
        }
        DevicePasswordStore.shared.save(typed, for: passwordMac)
        bindingPwdInput = ""
        showBindingPassword = false
        status = L10n.t("wearable.status.pwdOk", language)
        bindJustCompleted = true
        refreshSavedDevices()
        await ensureBound(mac: passwordMac, name: connectedName, session: session)
        promptSetPasswordIfNeeded(mac: passwordMac, name: connectedName)
    }

    func cancelBindingPassword(language: String) {
        status = L10n.t("wearable.status.cancelled", language)
    }

    // MARK: - 绑定归属（WEAR-011）

    /// 只建归属、不依赖指标。指标稍后补报也不会丢归属。
    private func ensureBound(mac: String, name: String, session: SessionStore) async {
        guard !memberId.isEmpty else { return }
        do {
            let payload = try await APIClient.payload(
                // 2026-12-15（第 166 轮）：后端没有 /devices/bind；
                // 对齐 Android `RingSyncManager`（:405）登录态 POST /devices 创建设备。
                "/api/v1/devices",
                method: "POST",
                body: [
                    "member_id": memberId,
                    "external_id": mac,
                    "name": name,
                    "platform": platformOf(mac: mac, name: name),
                ],
                token: session.token, language: session.language)
            let data = APIClient.dict(payload)
            if let id = data.str("id"), !id.isEmpty {
                connectedDeviceId = id
            }
            DeviceIdentity.shared.markBound(mac: mac)
            refreshSavedDevices()
        } catch {
            // 绑定失败不阻断读数（对齐 Android：界面提示原因，仍继续读）
            errorText = L10n.t("wearable.status.unbound", language) + "：" + friendly(error)
        }
    }

    // MARK: - 设新密码

    private func promptSetPasswordIfNeeded(mac: String, name: String) {
        guard !mac.isEmpty else { return }
        // 用户主动连上来的必须走完设密；只有后台巡检才允许跳过已配置设备
        if !bindJustCompleted, DevicePasswordStore.shared.isConfigured(for: mac) { return }
        if pwdPrompted { return }
        // 同一时刻只允许一个设置页，其余排队（REC-030）
        if pwdGuideInFlight {
            pendingPwdMac = mac
            pendingPwdName = name
            return
        }
        pwdGuideInFlight = true
        pwdPrompted = true
        passwordMac = mac
        passwordDeviceName = name.isEmpty ? L10n.t("wearable.device", language) : name
        showPasswordSetup = true
    }

    /// 设置页关闭后复位标记并处理排队（对齐 Android `onResume`）。
    func passwordSetupDismissed() {
        guard pwdGuideInFlight else { return }
        pwdGuideInFlight = false
        pwdPrompted = false
        bindJustCompleted = false
        let mac = pendingPwdMac
        let name = pendingPwdName
        pendingPwdMac = ""
        pendingPwdName = ""
        if !mac.isEmpty {
            promptSetPasswordIfNeeded(mac: mac, name: name)
        }
    }

    // MARK: - 读取

    func readAndSync(session: SessionStore) async {
        await readAndSyncInternal(session: session)
    }

    private func readAndSyncInternal(session: SessionStore) async {
        guard service.isConnected else {
            status = L10n.t("wearable.status.needConnect", language)
            return
        }
        guard !reading else {
            status = L10n.t("wearable.status.syncing", language)
            return
        }
        reading = true
        status = L10n.t("wearable.status.reading", language)
        defer { reading = false }
        do {
            let value = try await service.readSnapshot()
            snapshot = value
            lastSyncAt = Date()
            let count = await upload(snapshot: value, session: session)
            status = count > 0
                ? L10n.t("wearable.status.synced", language) + "（\(count)）"
                : L10n.t("wearable.status.noData", language)
            refreshCapabilities()
            refreshSavedDevices()
        } catch {
            status = L10n.t("wearable.status.readFailed", language) + "：" + friendly(error)
            errorText = friendly(error)
        }
    }

    private func upload(snapshot value: WearableSnapshot, session: SessionStore) async -> Int {
        let deviceId = connectedDeviceId.isEmpty
            ? (savedDevices.first(where: { $0.mac == activeMac })?.mac ?? activeMac)
            : connectedDeviceId
        guard !deviceId.isEmpty, !value.metrics.isEmpty else { return 0 }
        do {
            _ = try await APIClient.payload(
                "/api/v1/devices/\(deviceId)/sync",
                method: "POST",
                body: ["metrics": value.metrics.map(\.body)],
                token: session.token, language: session.language)
            return value.metrics.count
        } catch {
            return 0
        }
    }

    // MARK: - 实测血压（对齐 Android measureBp）

    func measureBp(session: SessionStore) async {
        guard service.isConnected else {
            status = L10n.t("wearable.status.needConnectBp", language)
            return
        }
        guard !measuring else {
            status = L10n.t("wearable.status.measuring", language)
            return
        }
        measuring = true
        showProgress = false
        status = L10n.t("wearable.measure.bpRunning", language)
        defer {
            measuring = false
            showProgress = false
            progressPercent = 0
        }
        do {
            guard let pair = try await service.measureBloodPressure() else {
                status = L10n.t("wearable.measure.bpFailed", language)
                return
            }
            let high = pair.systolic, low = pair.diastolic
            status = L10n.t("wearable.measure.bpResult", language) + "：\(high)/\(low) mmHg"
            measureTitle = L10n.t("wearable.measure.bpTitle", language)
            measureAnalysis = bpAnalysis(high: high, low: low)
            showMeasureResult = true
            await uploadSingle(type: "blood_pressure", value: Double(high),
                               valueText: "\(high)/\(low)", unit: "mmHg",
                               session: session)
        } catch {
            status = L10n.t("wearable.measure.bpError", language) + "：" + friendly(error)
        }
    }

    // MARK: - 实测体温（对齐 Android measureTemperature）

    func measureTemperature(session: SessionStore) async {
        guard service.isConnected else {
            status = L10n.t("wearable.status.needConnectTemp", language)
            return
        }
        guard !measuring else {
            status = L10n.t("wearable.status.measuring", language)
            return
        }
        measuring = true
        showProgress = false
        status = L10n.t("wearable.measure.tempRunning", language)
        defer {
            measuring = false
            showProgress = false
            progressPercent = 0
        }
        do {
            guard let value = try await service.measureTemperature() else {
                status = L10n.t("wearable.measure.tempFailed", language)
                return
            }
            status = L10n.t("wearable.measure.tempResult", language)
                + "：\(String(format: "%.1f", value)) ℃"
            measureTitle = L10n.t("wearable.measure.tempTitle", language)
            measureAnalysis = tempAnalysis(value)
            showMeasureResult = true
            await uploadSingle(type: "temperature", value: (value * 10).rounded() / 10,
                               valueText: "", unit: "℃", session: session)
        } catch {
            status = L10n.t("wearable.measure.tempError", language) + "：" + friendly(error)
        }
    }

    /// 单条实测指标上报（对齐 Android `uploadSingleMetric`）。
    private func uploadSingle(type: String, value: Double, valueText: String,
                              unit: String, session: SessionStore) async {
        let mac = activeMac
        guard !mac.isEmpty else { return }
        var metric: [String: Any] = [
            "type": type,
            "value": value,
            "unit": unit,
            "start_at": ISO8601DateFormatter().string(from: Date()),
            "source": platformOf(mac: mac, name: connectedName),
        ]
        if !valueText.isEmpty { metric["value_text"] = valueText }
        let deviceId = connectedDeviceId.isEmpty ? mac : connectedDeviceId
        _ = try? await APIClient.payload(
            "/api/v1/devices/\(deviceId)/sync",
            method: "POST",
            body: ["metrics": [metric]],
            token: session.token, language: session.language)
    }

    // MARK: - 解绑（两段式，对齐 Android）

    func requestUnbind(session: SessionStore) {
        let mac = activeMac.isEmpty
            ? (savedDevices.first?.mac ?? "")
            : activeMac
        guard !mac.isEmpty else {
            errorText = L10n.t("wearable.unbind.none", language)
            return
        }
        showUnbindDialog = true
    }

    /// 设备卡级“解绑”：只解绑指定 MAC，不依赖它是否是当前 active 设备。
    func unbindSavedDevice(_ device: DeviceIdentity.SavedDevice, session: SessionStore) async {
        do {
            _ = try await APIClient.payload(
                "/api/v1/devices/unbind-external",
                method: "POST",
                body: ["external_id": device.mac, "member_id": memberId],
                token: session.token, language: session.language)
            if activeMac.caseInsensitiveCompare(device.mac) == .orderedSame {
                await service.disconnect()
                activeMac = ""
                connectedName = ""
                connectedProfileLabel = nil
                connectedDeviceId = ""
                snapshot = nil
            }
            DeviceIdentity.shared.clear(mac: device.mac)
            refreshSavedDevices()
            status = L10n.t("wearable.status.disconnected", language)
            errorText = unbindResultMessage("")
        } catch {
            errorText = L10n.t("wearable.unbind.failed", language) + "：" + friendly(error)
        }
    }

    func unbindOnly(session: SessionStore) async {
        await doUnbind(session: session, clearRequested: false,
                       clearToken: "", clearResult: "not_attempted")
    }

    func unbindAndClear(session: SessionStore) async {
        // 第 1 步：prepare 拿清除令牌 + 能力判定
        guard !connectedDeviceId.isEmpty else {
            errorText = L10n.t("wearable.clear.notBound", language)
            await unbindOnly(session: session)
            return
        }
        showProgress = true
        progressPercent = 0
        status = L10n.t("wearable.clear.sending", language)
        do {
            let payload = try await APIClient.payload(
                "/api/v1/devices/unbind/prepare",
                method: "POST",
                body: ["device_id": connectedDeviceId,
                       "clear_device_data": true],
                token: session.token, language: session.language)
            let data = APIClient.dict(payload)
            let supported = data.flag("clear_supported")
            let clearToken = data.str("clear_token") ?? ""
            if !supported || clearToken.isEmpty {
                // 型号不支持清除：只解绑并说明
                errorText = L10n.t("wearable.clear.unsupported", language)
                await doUnbind(session: session, clearRequested: true,
                               clearToken: "", clearResult: "unsupported")
                return
            }
            // iOS 侧不执行厂商清除指令（需 SDK 能力）；如实上报 no_response，
            // **不得**谎称已清除——密码缓存也不会被清（对齐 Android 规则）。
            await doUnbind(session: session, clearRequested: true,
                           clearToken: clearToken, clearResult: "no_response")
        } catch {
            errorText = WearableStatusText.clearCannot + "：" + friendly(error)
        }
        showProgress = false
    }

    private func doUnbind(session: SessionStore, clearRequested: Bool,
                          clearToken: String, clearResult: String) async {
        let mac = activeMac.isEmpty ? (savedDevices.first?.mac ?? "") : activeMac
        guard !mac.isEmpty else { return }
        let viaPrepare = clearRequested && !connectedDeviceId.isEmpty
        let path = viaPrepare
            ? "/api/v1/devices/unbind/confirm"
            : "/api/v1/devices/unbind-external"
        var body: [String: Any] = [:]
        if viaPrepare {
            body = ["device_id": connectedDeviceId,
                    "clear_token": clearToken,
                    "clear_result": clearResult,
                    "clear_detail": ""]
        } else {
            body = ["external_id": mac, "member_id": memberId]
        }
        do {
            _ = try await APIClient.payload(path, method: "POST", body: body,
                                            token: session.token, language: session.language)
            await service.disconnect()
            // 密码缓存**只有确认恢复出厂才清**（REC-016 真机教训）
            if clearResult == "cleared" {
                DevicePasswordStore.shared.clear(for: mac)
            }
            DeviceIdentity.shared.clear(mac: mac)
            activeMac = ""
            connectedName = ""
            connectedProfileLabel = nil
            connectedDeviceId = ""
            snapshot = nil
            refreshSavedDevices()
            status = L10n.t("wearable.status.disconnected", language)
            errorText = unbindResultMessage(clearResult)
        } catch {
            errorText = L10n.t("wearable.unbind.failed", language) + "：" + friendly(error)
        }
    }

    private func unbindResultMessage(_ clearResult: String) -> String {
        switch clearResult {
        case "cleared": return L10n.t("wearable.unbind.cleared", language)
        case "no_response": return L10n.t("wearable.unbind.noResponse", language)
        case "write_failed": return L10n.t("wearable.unbind.writeFailed", language)
        case "unsupported": return L10n.t("wearable.unbind.unsupported", language)
        default: return L10n.t("wearable.unbind.done", language)
        }
    }

    func unbindOldDevice(session: SessionStore) async {
        await unbindOnly(session: session)
        showConflictDialog = false
    }

    // MARK: - 切换 / 断开

    func switchTo(device: DeviceIdentity.SavedDevice, session: SessionStore) async {
        guard device.mac.caseInsensitiveCompare(activeMac) != .orderedSame else {
            errorText = L10n.t("wearable.alreadyActive", language)
            return
        }
        await service.disconnect()
        status = L10n.t("wearable.status.switching", language)
        activeMac = device.mac
        await connectMac(device.mac, nameHint: device.name, session: session)
    }

    func disconnect() async {
        await service.disconnect()
        activeMac = ""
        connectedName = ""
        connectedProfileLabel = nil
        snapshot = nil
        status = L10n.t("wearable.status.disconnected", language)
    }

    // MARK: - 能力位

    private func refreshCapabilities() {
        let profile = DeviceIdentity.shared.profileId(mac: activeMac)
        // 对齐 Android：能力位优先，IZ18 的 ECG 恒支持（不得被 native 加载状态屏蔽）
        supportsEcg = profile == "veepoo_iz18" || profile == "yucheng_ring" || profile.isEmpty
        supportsBloodPressure = profile != "veepoo_c16"
        supportsTemperature = profile != "veepoo_c16"
        supportsWomenHealth = profile == "veepoo_iz18" || profile == "yucheng_ring"
    }

    func capabilityDescription(language: String) -> String {
        var parts = [L10n.t("wearable.cap.base", language)]
        if supportsBloodPressure { parts.append(L10n.t("wearable.cap.bp", language)) }
        parts.append(L10n.t("wearable.cap.hrv", language))
        if supportsBloodPressure { parts.append(L10n.t("wearable.cap.stress", language)) }
        if supportsTemperature { parts.append(L10n.t("wearable.cap.temp", language)) }
        return parts.joined(separator: "、") + L10n.t("wearable.cap.tail", language)
    }

    func syncStatusText(language: String) -> String {
        guard let lastSyncAt else {
            return L10n.t("wearable.sync.never", language)
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MM-dd HH:mm"
        return L10n.t("wearable.sync.last", language) + "：" + formatter.string(from: lastSyncAt)
    }

    // MARK: - 工具

    private func refreshSavedDevices() {
        savedDevices = DeviceIdentity.shared.savedDevices()
        if activeMac.isEmpty, let first = savedDevices.first {
            activeMac = first.mac
            connectedName = first.name
            connectedProfileLabel = first.profileLabel
        }
    }

    /// 对齐 Android `DeviceIdentity.platform` 的推断：Veepoo / yucheng / coolwear。
    private func platformOf(mac: String, name: String) -> String {
        let known = DeviceIdentity.shared.platform(mac: mac)
        if !known.isEmpty { return known }
        if WearableNameMatch.isYuchengName(name) { return "yucheng" }
        if WearableNameMatch.containsToken(name, "k6")
            || WearableNameMatch.containsToken(name, "coolwear") { return "coolwear" }
        if WearableNameMatch.containsToken(name, "g69") { return "ute" }
        return "veepoo"
    }

    /// 对齐 Android `veepooProfileId`：认不出型号时返回 `veepoo`，**不默认 IZ18**。
    private func profileOf(mac: String, name: String) -> String {
        let known = DeviceIdentity.shared.profileId(mac: mac)
        if !known.isEmpty { return known }
        let raw = name.replacingOccurrences(of: " · Veepoo", with: "")
            .trimmingCharacters(in: .whitespaces)
        let lower = raw.lowercased()
        // iOS 没有玉成 SDK；即使名字是玉成也保留 veepoo 兜底，不能误判成 C16/IZ18。
        if WearableNameMatch.isYuchengName(raw) { return "veepoo" }
        if WearableNameMatch.containsToken(lower, "iz18")
            || WearableNameMatch.containsToken(lower, "lz18")
            || WearableNameMatch.containsToken(lower, "ring")
            || lower.contains("戒指") {
            return "veepoo_iz18"
        }
        if WearableNameMatch.containsToken(lower, "c16")
            || WearableNameMatch.containsToken(lower, "smart band")
            || WearableNameMatch.containsToken(lower, "smartband")
            || WearableNameMatch.containsToken(lower, "band")
            || lower.contains("手环") || lower.hasPrefix("v80") {
            return "veepoo_c16"
        }
        if WearableNameMatch.containsToken(lower, "k6")
            || WearableNameMatch.containsToken(lower, "coolwear") { return "coolwear_k6" }
        if WearableNameMatch.containsToken(lower, "g69") { return "ute_band" }
        return "veepoo"
    }

    private func friendly(_ error: Error) -> String {
        APIClient.clean((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
    }

    // MARK: - 实测分析文案（对齐 Android bpAnalysisText / tempAnalysisText）

    private func bpAnalysis(high: Int, low: Int) -> String {
        let grade: String
        let advice: String
        if high >= 180 || low >= 110 {
            grade = L10n.t("wearable.bp.grade3", language)
            advice = L10n.t("wearable.bp.advice3", language)
        } else if high >= 160 || low >= 100 {
            grade = L10n.t("wearable.bp.grade2", language)
            advice = L10n.t("wearable.bp.advice2", language)
        } else if high >= 140 || low >= 90 {
            grade = L10n.t("wearable.bp.grade1", language)
            advice = L10n.t("wearable.bp.advice1", language)
        } else if high >= 120 || low >= 80 {
            grade = L10n.t("wearable.bp.highNormal", language)
            advice = L10n.t("wearable.bp.adviceHighNormal", language)
        } else {
            grade = L10n.t("wearable.bp.normal", language)
            advice = L10n.t("wearable.bp.adviceNormal", language)
        }
        let pulse = high - low
        let pulseNote = (pulse >= 30 && pulse <= 50)
            ? L10n.t("wearable.bp.pulseNormal", language)
            : L10n.t("wearable.bp.pulseAbnormal", language)
        return [
            L10n.t("wearable.measure.bpResult", language) + "：\(high)/\(low) mmHg",
            L10n.t("wearable.bp.grade", language) + "：" + grade,
            L10n.t("wearable.bp.pulse", language) + "：\(pulse) mmHg" + pulseNote,
            advice,
            L10n.t("wearable.bp.disclaimer", language),
        ].joined(separator: "\n\n")
    }

    private func tempAnalysis(_ value: Double) -> String {
        let level: String
        let advice: String
        if value < 36.0 {
            level = L10n.t("wearable.temp.low", language)
            advice = L10n.t("wearable.temp.adviceLow", language)
        } else if value < 37.3 {
            level = L10n.t("wearable.temp.normal", language)
            advice = L10n.t("wearable.temp.adviceNormal", language)
        } else if value < 38.0 {
            level = L10n.t("wearable.temp.lowFever", language)
            advice = L10n.t("wearable.temp.adviceLowFever", language)
        } else if value < 39.0 {
            level = L10n.t("wearable.temp.midFever", language)
            advice = L10n.t("wearable.temp.adviceMidFever", language)
        } else {
            level = L10n.t("wearable.temp.highFever", language)
            advice = L10n.t("wearable.temp.adviceHighFever", language)
        }
        return [
            L10n.t("wearable.measure.tempResult", language)
                + "：\(String(format: "%.1f", value)) ℃",
            L10n.t("wearable.temp.grade", language) + "：" + level,
            advice,
            L10n.t("wearable.temp.disclaimer", language),
        ].joined(separator: "\n\n")
    }
}

// MARK: - 设备状态文案（逐字对齐 Android YuchengRingActivity）
//
// 2026-12-15：Android 的连接/密码流程有 100+ 条细粒度提示，
// iOS 原先只有较粗的 L10n key。这里集中补齐高频原因说明，
// 供 `errorText` / `status` / `statusHint` 使用。
enum WearableStatusText {
    // ---- 连接 ----
    static let preparing = "正在准备…"
    static let initializing = "设备已连接，正在初始化…"
    static let connecting = "正在连接智能穿戴设备…"
    static let connectTimeout = "连接超时/蓝牙未打开，请重试或检查设备电量"
    static let connectTimeoutSleep = "连接超时，设备可能已休眠"
    static let connectFailed = "发起连接失败，请重试或重新扫描"
    static let sdkNotReady = "设备 SDK 未初始化"
    static let sdkNotReadyRead = "设备 SDK 未初始化，无法读数"
    static let sdkInitFailed = "设备 SDK 初始化失败，请查看日志"
    static let reconnectFailed = "设备重连失败："
    static let disconnectedRescan = "设备已断开，可重新扫描连接"
    static let noMacAfterConnect = "已连接，但未取得设备 MAC，请重新扫描连接"
    static let connectDesc = "扫描附近的智能穿戴设备直接连接；按设备实际支持的能力读取健康数据，"
        + "无需在系统蓝牙里手动配对。"

    // ---- MAC ----
    static let macEmpty = "请先输入设备的 MAC"
    static let macFormat = "MAC 格式不对：请输入 12 位，如 41:42:1D:C0:9C:BA"

    // ---- 密码 ----
    static let pwdHint4 = "4 位数字密码（出厂为 0000）"
    static let verifingPwd = "正在校验设备密码…"
    static let pwdVerifyFailed = "密码校验失败，请重试"
    static let pwdVerifyTimeout = "密码校验超时，请重试"
    static let pwdNotifyFailed = "通知开启失败，无法校验密码"
    static let pwdRetryRecorded = "正在用已记录的密码重试…"
    static let pwdFactoryOk = "出厂密码已确认，设备已连接"
    static let pwdExisting = "这台设备已有密码，请输入当初设置的 4 位数字密码。\n"
        + "如果忘记了，可在设备菜单里恢复出厂后再连接（密码会变回 0000）。"

    // ---- 绑定冲突 ----
    static let bindConflictHint = "请先解绑当前设备，再绑定新设备（避免步数/睡眠混算）"
    static let bindConflictSuffix = "，否则步数/睡眠会混算。"
    static let bindSelectDevice = "选择要绑定的智能穿戴设备"

    // ---- 解绑 / 清除 ----
    static let clearCannot = "无法发起清除，请稍后再试"
    static let clearing = "正在清除设备数据，请稍候（最长 8 秒）"

    // ---- 同步 ----
    static let syncingAuto = "正在自动同步智能穿戴设备数据…"
    static let syncingBackground = "后台正在同步智能穿戴设备数据，请稍候…"
    static let readingDevice = "正在读取设备数据…"
    static let synced = "设备数据已同步"
    static let syncedEmpty = "已同步，档案暂无可用指标（数据可能仍在处理中，稍后刷新）"
    static let measureReported = "实测数据已上报"
    static let measureReportFailed = "实测数据上报失败："

    // ---- 扫描 ----
    static let scanningNearby = "扫描附近蓝牙设备"
    static let foundDevice = "发现智能穿戴设备"
    static let scanFailedCode = "蓝牙扫描失败，错误码 "
    static let switchScanning = "已切换设备，正在扫描附近设备…"
    static let notDetectedBroadcast = "未检测到广播 · 点击扫描，统一页直接连接"
    static let scanTip = "；若未出现，请让设备离开充电盒、靠近手机并关闭厂商 App。"

    // ---- 其他品牌 ----
    static let otherBrand = "其他品牌智能穿戴设备"
    static let unifiedScan = "统一扫描/连接，无需单独入口"

    /// 连接失败（带错误码，对齐 Android「连接失败（错误码 N）」）。
    static func connectFailedCode(_ code: Int) -> String {
        "连接失败（错误码 \(code)）"
    }

    /// 连接异常（带原因）。
    static func connectAbnormal(_ reason: String) -> String {
        "连接异常：\(reason)"
    }

    /// 按 MAC 连接中（带 MAC）。
    static func connectingMac(_ mac: String) -> String {
        "正在按 MAC 连接 \(mac)"
    }

    /// 按 MAC 连接失败。
    static func connectMacFailed(_ reason: String) -> String {
        "按 MAC 连接失败：\(reason)"
    }

    /// 当前已绑定其他设备（带设备名）。
    static func alreadyBound(_ name: String) -> String {
        "当前已绑定 \(name)。请先解绑旧设备，再绑定新设备，否则步数/睡眠会混算。"
    }
}
