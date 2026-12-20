import Foundation

#if canImport(VeepooBleSDK) && !targetEnvironment(simulator)
import VeepooBleSDK

/// 单次续体保护：SDK 回调可能多次触发，避免重复 resume 崩溃。
final class OnceFlag: @unchecked Sendable {
    private var fired = false
    private let lock = NSLock()
    func fire(_ action: () -> Void) {
        lock.lock()
        if fired { lock.unlock(); return }
        fired = true
        lock.unlock()
        action()
    }
}

/// Veepoo/HBand 官方 iOS SDK（`VeepooBleSDK` 2.2.X）的真机实现。
///
/// 对齐 Android `RingReader` 的口径：
/// - 直接 SDK 扫描（不做系统蓝牙配对），连接后 SDK 下发默认密码 0000；
/// - 连接成功先校时，再读取电量 / 步数 / 睡眠 / 心率 / 血压 / 血氧 / HRV / 压力 / 体温；
/// - 手环（C16 / Smart band）按 Android 口径跳过血压、HRV、压力；
/// - 只上报真实读到的值，读不到就是 nil，不伪造。
final class VeepooWearableService: WearableService {
    private var scanned: [String: VPPeripheralModel] = [:]
    private var connected = false
    private var connectedAddress = ""
    /// 设备**当前**密码（建立改密会话用）；由上层在绑定/连接时写入。
    var currentPassword: String = ""
    private var connectedName = ""
    private var connectedProfile = ""
    private var lastStateRaw = 0
    private let stateLock = NSLock()

    private let isoDay: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    var isConnected: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return connected
    }

    private var isBand: Bool {
        // 2026-12-20（WEAR-034 二次审计）：与上层 profileId 一致，型号词必须独立词匹配；
        // 否则 "YC165" 里的 C16 子串会被当成 C16 手环，后续新设备能力被错误屏蔽。
        return connectedProfile == "veepoo_c16"
            || WearableNameMatch.containsToken(connectedName, "c16")
            || WearableNameMatch.containsToken(connectedName, "smart band")
    }

    // MARK: - 扫描

    func scan() async throws -> [WearableDevice] {
        guard let manager = VPBleCentralManage.sharedBleManager() as? VPBleCentralManage else {
            throw WearableError.sdkUnavailable
        }
        scanned.removeAll()
        manager.veepooSDKStartScanDeviceAndReceiveScanningDevice { [weak self] model in
            guard let self, let device = model else { return }
            let name = device.deviceName as String
            guard !name.isEmpty else { return }
            // 2026-12-20（WEAR-034）：iOS 未集成玉成 SDK，不能把玉成设备当 Veepoo 连接；
            // 玉成数据走账号云端展示，本地扫描只认自己真正支持的协议。
            guard !WearableNameMatch.isYuchengName(name) else { return }
            let address = device.deviceAddress as String
            self.scanned[address.isEmpty ? name : address] = device
        }
        try? await Task.sleep(nanoseconds: 6_000_000_000)
        manager.veepooSDKStopScanDevice()
        return scanned.map { key, device in
            let name = device.deviceName as String
            return WearableDevice(id: key, name: name, profileId: Self.profileId(for: name))
        }
    }

    private static func profileId(for name: String) -> String {
        // 2026-12-20（WEAR-034）：独立词匹配，YC165 里的 C16 不再命中 C16；
        // 认不出型号时返回 "veepoo"，不默认 IZ18。
        if WearableNameMatch.containsToken(name, "iz18")
            || WearableNameMatch.containsToken(name, "lz18") {
            return "veepoo_iz18"
        }
        if WearableNameMatch.containsToken(name, "c16")
            || WearableNameMatch.containsToken(name, "smart band")
            || WearableNameMatch.containsToken(name, "smartband") {
            return "veepoo_c16"
        }
        return "veepoo"
    }

    // MARK: - 连接

    /// 按 MAC 连接（对齐 Android `connectDeviceByMac`）。
    ///
    /// <p>优先复用已扫描到的 SDK 模型；未扫描过时退回「先扫一轮再匹配」，
    /// 因为 Veepoo SDK 的连接接口必须拿到 `VPPeripheralModel`。</p>
    func connect(mac: String, nameHint: String) async throws {
        let normalized = WearableMac.normalize(mac)
        guard !normalized.isEmpty else { throw WearableError.notConnected }

        if let key = scanned.keys.first(where: {
            WearableMac.normalize($0) == normalized
        }), let model = scanned[key] {
            try await connectModel(model, fallbackName: nameHint, fallbackId: key)
            return
        }
        // 未在缓存里：再扫一轮（8 秒）找这台 MAC。
        _ = try? await scan()
        if let key = scanned.keys.first(where: {
            WearableMac.normalize($0) == normalized
        }), let model = scanned[key] {
            try await connectModel(model, fallbackName: nameHint, fallbackId: key)
            return
        }
        throw WearableError.notConnected
    }

    private func connectModel(_ model: VPPeripheralModel, fallbackName: String, fallbackId: String) async throws {
        guard let manager = VPBleCentralManage.sharedBleManager() as? VPBleCentralManage else {
            throw WearableError.sdkUnavailable
        }
        let device = WearableDevice(
            id: fallbackId,
            name: (model.deviceName as String).isEmpty ? fallbackName : model.deviceName as String,
            profileId: Self.profileId(for: model.deviceName as String))
        let flag = OnceFlag()
        let ok: Bool = await withCheckedContinuation { continuation in
            manager.veepooSDKConnectDevice(model) { [weak self] state in
                guard let self else { return }
                self.stateLock.lock()
                self.lastStateRaw = state.rawValue
                self.stateLock.unlock()
                switch state.rawValue {
                case 4:
                    flag.fire { continuation.resume(returning: true) }
                case 0, 3, 5, 6:
                    flag.fire { continuation.resume(returning: false) }
                default:
                    break
                }
            }
        }
        guard ok else { throw WearableError.notConnected }
        connected = true
        connectedAddress = (model.deviceAddress as String).isEmpty
            ? device.id : model.deviceAddress as String
        connectedName = device.name
        connectedProfile = device.profileId
        let password = await DevicePasswordStore.shared.password(for: connectedAddress)
        _ = await verifyPassword(password)
        await syncDeviceTime()
    }

    func connect(_ device: WearableDevice) async throws {
        guard let model = scanned[device.id] else { throw WearableError.notConnected }
        guard let manager = VPBleCentralManage.sharedBleManager() as? VPBleCentralManage else {
            throw WearableError.sdkUnavailable
        }
        let flag = OnceFlag()
        let ok: Bool = await withCheckedContinuation { continuation in
            manager.veepooSDKConnectDevice(model) { [weak self] state in
                guard let self else { return }
                self.stateLock.lock()
                self.lastStateRaw = state.rawValue
                self.stateLock.unlock()
                switch state.rawValue {
                case 4:
                    flag.fire { continuation.resume(returning: true) }
                case 0, 3, 5, 6:
                    flag.fire { continuation.resume(returning: false) }
                default:
                    break
                }
            }
        }
        guard ok else { throw WearableError.notConnected }
        connected = true
        connectedAddress = model.deviceAddress as String
        if connectedAddress.isEmpty { connectedAddress = device.id }
        connectedName = device.name
        connectedProfile = device.profileId

        // 2026-12-11 P0 安全：用该设备已设置的新密码校验；
        // 出厂密码 0000 是公开值，任何 App 都能连上，必须要求用户改掉。
        let password = await DevicePasswordStore.shared.password(for: connectedAddress)
        _ = await verifyPassword(password)
        await syncDeviceTime()
    }

    /// 用指定密码校验连接（设备端会校验）。返回是否成功。
    @discardableResult
    func verifyPassword(_ password: String) async -> Bool {
        guard let manager = VPBleCentralManage.sharedBleManager() as? VPBleCentralManage else {
            return false
        }
        return await withCheckedContinuation { continuation in
            let flag = OnceFlag()
            manager.veepooSDKSynchronousPassword(with: SynchronousPasswordType(rawValue: 0)!,
                                                 password: password) { result in
                let ok = result.rawValue == 1 || result.rawValue == 6
                flag.fire { continuation.resume(returning: ok) }
            }
        }
    }

    /// 把新的 4 位密码写入设备固件（2026-12-11 P0 安全）。
    @discardableResult
    func setPassword(_ password: String) async -> Bool {
        // 2026-12-13（REC-016 回合 4，安卓真机实测同一根因）：
        // SDK 的"同步密码"分两步——先用**当前密码**校验建立会话（type 0），
        // 会话建立后再用 type 1 写入新密码。直接 type 1 会被设备回 CHECK_FAIL → SETTING_FAIL。
        let current = currentPassword.isEmpty ? DevicePasswordStore.factoryPassword : currentPassword
        let sessionOk = await verifyPassword(current)
        if !sessionOk {
            // 当前密码与设备不一致：可能设备已改密码或恢复出厂，明确失败而不是盲写
            return false
        }
        guard let manager = VPBleCentralManage.sharedBleManager() as? VPBleCentralManage else {
            return false
        }
        return await withCheckedContinuation { continuation in
            let flag = OnceFlag()
            manager.veepooSDKSynchronousPassword(with: SynchronousPasswordType(rawValue: 1)!,
                                                 password: password) { result in
                flag.fire { continuation.resume(returning: result.rawValue == 3) }
            }
        }
    }

    /// 连接后把手机时间写入设备，避免设备日期落后一天把数据记到昨天。
    private func syncDeviceTime() async {
        guard let peripheral = VPPeripheralBaseManage.shareVPPeripheralManager() as? VPPeripheralBaseManage else { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let flag = OnceFlag()
            peripheral.veepooSDKSettingTime { success in
                _ = success
                flag.fire { continuation.resume() }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 3) {
                flag.fire { continuation.resume() }
            }
        }
    }

    // MARK: - 读取

    func readSnapshot() async throws -> WearableSnapshot {
        guard connected else { throw WearableError.notConnected }
        guard let peripheral = VPPeripheralBaseManage.shareVPPeripheralManager() as? VPPeripheralBaseManage else {
            throw WearableError.sdkUnavailable
        }
        let now = Date()
        let today = isoDay.string(from: now)
        let yesterday = isoDay.string(from: now.addingTimeInterval(-86_400))
        let beforeYesterday = isoDay.string(from: now.addingTimeInterval(-172_800))

        var metrics: [WearableMetric] = []

        let battery = await readBattery(peripheral)
        if let battery {
            UserDefaults.standard.set(battery, forKey: "wearable_battery_pct")
            // 2026-12-14（WEAR-010）：必须同时写读数时间戳。
            // HomeTabView 用 `wearable_battery_at` 算新鲜度（>1800s 显示"旧值 X%"），
            // 此前只有 pct 没有 at → age 恒为 infinity → 首页永远显示"旧值"，
            // 用户以为电量一直没更新。与 Android WearableBattery 的 atMillis 同口径：秒级时间戳。
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "wearable_battery_at")
        }

        let original = Self.originalData(today, address: connectedAddress)
        let sums = Self.sumOriginal(original)

        var steps: Int? = sums.steps > 0 ? Int(sums.steps) : nil
        if steps == nil {
            steps = await readStepDict(peripheral, today: today)
        }
        var heartRate: Int? = Self.latestValue(original, keys: ["heartValue", "HeartValue", "HeartRate"]).map { Int($0) }
        if heartRate == nil || heartRate == 0 {
            heartRate = await testHeart(peripheral)
        }

        var bloodPressure: String?
        if !isBand {
            if let sys = Self.latestValue(original, keys: ["systolic", "Systolic"]),
               let dia = Self.latestValue(original, keys: ["diastolic", "Diastolic"]),
               sys > 60, dia > 30, sys > dia {
                bloodPressure = "\(Int(sys))/\(Int(dia))"
            } else {
                bloodPressure = await testBloodPressure(peripheral)
            }
        }

        var spo2: Int?
        let oxygen = Self.arrayDicts(VPDataBaseOperation.veepooSDKGetDeviceOxygenData(withDate: today, andTableID: connectedAddress))
        spo2 = Self.latestValue(in: oxygen, keys: ["OxygenValue", "oxygenValue"]).map { Int($0) }
        if spo2 == nil {
            spo2 = await testSpO2(peripheral)
        }

        var hrv: Double?
        var stress: Int?
        if !isBand {
            let hrvRows = Self.arrayDicts(VPDataBaseOperation.veepooSDKGetDeviceHrvData(withDate: today, andTableID: connectedAddress))
            hrv = Self.latestValue(in: hrvRows, keys: ["hrvValue", "HRVValue"])
            stress = Self.latestValue(original, keys: ["stress", "Stress"]).map { Int($0) }
            if stress == nil || stress == 0 {
                stress = await testStress(peripheral)
            }
        }

        var temperature: Double?
        let tempRows = Self.arrayDicts(VPDataBaseOperation.veepooSDKGetDeviceTemperatureData(withDate: today, andTableID: connectedAddress))
        temperature = Self.latestValue(in: tempRows, keys: ["value", "Value", "tempValue"])
        if let t = temperature, t > 50 { temperature = t / 10.0 }
        if temperature == nil, !isBand {
            temperature = await testTemperature(peripheral)
        }

        var sleepHours: Double?
        for day in [yesterday, beforeYesterday, today] {
            if let hours = Self.sleepHours(date: day, address: connectedAddress), hours > 0 {
                sleepHours = hours
                break
            }
        }

        let activeEnergy: Double? = sums.calories > 0 ? sums.calories : nil
        let distance: Double? = sums.distance > 0 ? sums.distance : nil

        if let steps, steps > 0 { metrics.append(WearableMetric(type: "steps", value: Double(steps), valueText: nil, unit: "steps", startAt: now)) }
        if let heartRate, heartRate > 0 { metrics.append(WearableMetric(type: "heart_rate", value: Double(heartRate), valueText: nil, unit: "bpm", startAt: now)) }
        if let bloodPressure, let sys = bloodPressure.split(separator: "/").first, let dia = bloodPressure.split(separator: "/").last {
            metrics.append(WearableMetric(type: "blood_pressure", value: Double(sys), valueText: bloodPressure, unit: "mmHg", startAt: now))
            _ = dia
        }
        if let spo2, spo2 > 0 { metrics.append(WearableMetric(type: "spo2", value: Double(spo2), valueText: nil, unit: "%", startAt: now)) }
        if let hrv, hrv > 0 { metrics.append(WearableMetric(type: "hrv", value: hrv, valueText: nil, unit: "ms", startAt: now)) }
        if let stress, stress > 0 { metrics.append(WearableMetric(type: "stress", value: Double(stress), valueText: nil, unit: "", startAt: now)) }
        if let temperature, temperature > 30 { metrics.append(WearableMetric(type: "temperature", value: temperature, valueText: nil, unit: "C", startAt: now)) }
        if let sleepHours, sleepHours > 0 { metrics.append(WearableMetric(type: "sleep", value: sleepHours, valueText: nil, unit: "h", startAt: now)) }
        if let activeEnergy { metrics.append(WearableMetric(type: "active_energy", value: activeEnergy, valueText: nil, unit: "kcal", startAt: now)) }
        if let distance { metrics.append(WearableMetric(type: "distance", value: distance, valueText: nil, unit: "km", startAt: now)) }

        return WearableSnapshot(
            battery: battery,
            steps: steps,
            heartRate: heartRate,
            bloodPressure: bloodPressure,
            spo2: spo2,
            sleepHours: sleepHours,
            hrv: hrv,
            stress: stress,
            temperature: temperature,
            activeEnergy: activeEnergy,
            distance: distance,
            metrics: metrics,
            measuredAt: now
        )
    }

    func disconnect() async {
        (VPBleCentralManage.sharedBleManager() as? VPBleCentralManage)?.veepooSDKDisconnectDevice()
        connected = false
    }

    // MARK: - 单项读取

    private func readBattery(_ peripheral: VPPeripheralBaseManage) async -> Int? {
        let flag = OnceFlag()
        return await withCheckedContinuation { continuation in
            peripheral.veepooSDKReadDeviceBatteryInfo { isPercent, _, value in
                flag.fire {
                    // WEAR-006：isPercent=false 是 0–4 格电量，不能乘 25 当百分比。
                    continuation.resume(returning: isPercent ? Int(value) : nil)
                }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 5) {
                flag.fire { continuation.resume(returning: nil) }
            }
        }
    }

    private func readStepDict(_ peripheral: VPPeripheralBaseManage, today: String) async -> Int? {
        guard !connectedAddress.isEmpty else { return nil }
        let flag = OnceFlag()
        return await withCheckedContinuation { continuation in
            VPDataBaseOperation.veepooSDKGetStepData(
                withDate: today,
                andTableID: connectedAddress,
                changeUserStature: 175
            ) { dict in
                let info = dict ?? [:]
                let step = (info["StepValue"] as? NSNumber)?.intValue
                    ?? (info["stepValue"] as? NSNumber)?.intValue
                    ?? (info["Step"] as? NSNumber)?.intValue
                flag.fire { continuation.resume(returning: step) }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 6) {
                flag.fire { continuation.resume(returning: nil) }
            }
        }
    }

    private func testHeart(_ peripheral: VPPeripheralBaseManage) async -> Int? {
        let flag = OnceFlag()
        let result: Int? = await withCheckedContinuation { continuation in
            peripheral.veepooSDKTestHeartStart(true) { state, value in
                if state.rawValue == 1 || state.rawValue == 4 {
                    if value > 0 {
                        flag.fire { continuation.resume(returning: Int(value)) }
                    }
                } else if state.rawValue == 2 || state.rawValue == 3 {
                    flag.fire { continuation.resume(returning: nil) }
                }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 12) {
                peripheral.veepooSDKTestHeartStart(false) { _, _ in }
                flag.fire { continuation.resume(returning: nil) }
            }
        }
        return result
    }

    private func testSpO2(_ peripheral: VPPeripheralBaseManage) async -> Int? {
        let flag = OnceFlag()
        let result: Int? = await withCheckedContinuation { continuation in
            peripheral.veepooSDKTestOxygenStart(true) { state, value in
                switch state.rawValue {
                case 1, 4:
                    if value > 0 { flag.fire { continuation.resume(returning: Int(value)) } }
                case 2, 3, 5, 8:
                    flag.fire { continuation.resume(returning: nil) }
                default:
                    break
                }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 45) {
                peripheral.veepooSDKTestOxygenStart(false) { _, _ in }
                flag.fire { continuation.resume(returning: nil) }
            }
        }
        return result
    }

    private func testBloodPressure(_ peripheral: VPPeripheralBaseManage) async -> String? {
        let flag = OnceFlag()
        let result: String? = await withCheckedContinuation { continuation in
            peripheral.veepooSDKTestBloodStart(true, testMode: 0) { state, _, high, low in
                if state.rawValue == 4, high > 0, low > 0 {
                    flag.fire { continuation.resume(returning: "\(high)/\(low)") }
                } else if state.rawValue == 1 || state.rawValue == 2 || state.rawValue == 3 || state.rawValue == 5 {
                    flag.fire { continuation.resume(returning: nil) }
                }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 70) {
                peripheral.veepooSDKTestBloodStart(false, testMode: 0) { _, _, _, _ in }
                flag.fire { continuation.resume(returning: nil) }
            }
        }
        return result
    }

    private func testStress(_ peripheral: VPPeripheralBaseManage) async -> Int? {
        let flag = OnceFlag()
        let result: Int? = await withCheckedContinuation { continuation in
            peripheral.veepooSDK_stressTestStart(true) { state, _, stress in
                if state.rawValue == 5, stress > 0 {
                    flag.fire { continuation.resume(returning: stress) }
                } else if state.rawValue == 0 || state.rawValue == 1 || state.rawValue == 2 || state.rawValue == 4 {
                    flag.fire { continuation.resume(returning: nil) }
                }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 60) {
                peripheral.veepooSDK_stressTestStart(false) { _, _, _ in }
                flag.fire { continuation.resume(returning: nil) }
            }
        }
        return result
    }

    private func testTemperature(_ peripheral: VPPeripheralBaseManage) async -> Double? {
        let flag = OnceFlag()
        let result: Double? = await withCheckedContinuation { continuation in
            peripheral.veepooSDK_temperatureTestStart(true) { state, _, _, value, _ in
                switch state.rawValue {
                case 0, 9:
                    flag.fire { continuation.resume(returning: nil) }
                case 1, 2:
                    if value > 0 {
                        let celsius = Double(value) / 10.0
                        if celsius > 30 && celsius < 45 {
                            flag.fire { continuation.resume(returning: celsius) }
                        }
                    }
                    if state.rawValue == 2 {
                        flag.fire { continuation.resume(returning: nil) }
                    }
                default:
                    break
                }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 40) {
                peripheral.veepooSDK_temperatureTestStart(false) { _, _, _, _, _ in }
                flag.fire { continuation.resume(returning: nil) }
            }
        }
        return result
    }

    // MARK: - 主动实测（对齐 Android measureBp / measureTemperature）

    /// 静息实测血压。设备历史血压是周期估算值，用户想要「此刻」的值走这里。
    ///
    /// <p>返回 nil 的情形与 Android 一致：未连接、设备不支持、超时、未佩戴、电量不足。
    /// 调用方应据 `throws` 与 nil 分别给出提示。</p>
    func measureBloodPressure() async throws -> (systolic: Int, diastolic: Int)? {
        guard connected else { throw WearableError.notConnected }
        guard let peripheral = currentPeripheral() else { throw WearableError.sdkUnavailable }
        guard let raw = await testBloodPressure(peripheral) else { return nil }
        let parts = raw.split(separator: "/")
        guard parts.count == 2,
              let high = Int(parts[0]), let low = Int(parts[1]),
              high > 0, low > 0, high > low else { return nil }
        return (systolic: high, diastolic: low)
    }

    /// 实测体温（约 30–60 秒），单位 ℃。返回 nil 表示不支持/超时/传感器异常。
    func measureTemperature() async throws -> Double? {
        guard connected else { throw WearableError.notConnected }
        guard let peripheral = currentPeripheral() else { throw WearableError.sdkUnavailable }
        return await testTemperature(peripheral)
    }

    /// 取当前已连接的周边对象。与 `readSnapshot()` 用同一入口，
    /// 不臆造 SDK 属性名（`shareVPPeripheralManager()` 是本文件既有用法）。
    private func currentPeripheral() -> VPPeripheralBaseManage? {
        VPPeripheralBaseManage.shareVPPeripheralManager() as? VPPeripheralBaseManage
    }

    // MARK: - 数据解析

    private static func originalData(_ date: String, address: String) -> [String: Any] {
        guard !address.isEmpty else { return [:] }
        return VPDataBaseOperation.veepooSDKGetOriginalData(withDate: date, andTableID: address) as? [String: Any] ?? [:]
    }

    private static func sumOriginal(_ original: [String: Any]) -> (steps: Double, calories: Double, distance: Double) {
        var steps = 0.0, calories = 0.0, distance = 0.0
        for (_, value) in original {
            guard let row = value as? [String: Any] else { continue }
            steps += number(row, keys: ["stepValue", "StepValue"]) ?? 0
            calories += number(row, keys: ["calValue", "CalValue"]) ?? 0
            distance += number(row, keys: ["disValue", "DisValue"]) ?? 0
        }
        return (steps, calories, distance)
    }

    private static func latestValue(_ original: [String: Any], keys: [String]) -> Double? {
        let rows = original.keys.sorted().compactMap { original[$0] as? [String: Any] }
        return latestValue(in: rows, keys: keys)
    }

    private static func latestValue(in rows: [[String: Any]], keys: [String]) -> Double? {
        for row in rows.reversed() {
            if let value = number(row, keys: keys), value > 0 { return value }
        }
        return nil
    }

    private static func arrayDicts(_ array: Any?) -> [[String: Any]] {
        (array as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
    }

    private static func number(_ dict: [String: Any], keys: [String]) -> Double? {
        for key in keys {
            if let value = finite(dict[key]) { return value }
        }
        return nil
    }

    private static func finite(_ value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        if let text = value as? String, let number = Double(text) { return number }
        return nil
    }

    private static func sleepHours(date: String, address: String) -> Double? {
        guard !address.isEmpty else { return nil }
        let models = VPDataBaseOperation.veepooSDKGetAccurateSleepData(withDate: date, andTableID: address) ?? []
        let minutes: Double = models.reduce(0) { partial, model in
            let value = Double(model.sleepDuration) ?? 0
            return partial + value
        }
        guard minutes > 0 else { return nil }
        return minutes / 60.0
    }

    var stateDescription: String {
        stateLock.lock()
        let raw = lastStateRaw
        stateLock.unlock()
        switch raw {
        case 4: return "已连接（密码校验通过）"
        case 2: return "已连接，正在校验密码…"
        case 1: return "连接中…"
        case 6: return "连接超时"
        case 5: return "密码校验失败"
        case 0: return "蓝牙未开启"
        default: return "未连接"
        }
    }
}

extension VeepooWearableService {
    /// 从设备读取生理期数据（对齐 Android `WomenHealthActivity.readWomen()`）。
    ///
    /// SDK：`veepooSDKSettingDeviceFemaleWithFemaleModel:settingMode:...`
    ///      settingMode = 2 表示读取。
    /// 8 秒超时，避免设备无响应时界面永久转圈。
    func readDeviceFemale() async -> DeviceFemaleReadResult {
        #if canImport(VeepooBleSDK) && !targetEnvironment(simulator)
        guard isConnected else { return .notConnected }
        // 与同文件其它 SDK 调用一致：入口是 shareVPPeripheralManager()
        guard let manager = VPPeripheralBaseManage.shareVPPeripheralManager()
                as? VPPeripheralBaseManage else {
            return .sdkUnavailable
        }

        // 用引用类型持有「只完成一次」的状态，避免嵌套 func 捕获可变局部变量
        final class Once {
            var done = false
            let lock = NSLock()
            func tryFinish(_ cont: CheckedContinuation<DeviceFemaleReadResult, Never>,
                           _ r: DeviceFemaleReadResult) {
                lock.lock()
                defer { lock.unlock() }
                if done { return }
                done = true
                cont.resume(returning: r)
            }
        }
        let once = Once()

        return await withCheckedContinuation { (cont: CheckedContinuation<DeviceFemaleReadResult, Never>) in
            DispatchQueue.global().asyncAfter(deadline: .now() + 8) {
                once.tryFinish(cont, .failed("读取超时，请确认设备已连接并重试"))
            }

            let model = VPDeviceFemaleModel()
            // 2026-12-15（第 137 轮）：按 SDK 头文件修正标签与闭包签名。
            // ObjC `...WithFemaleModel:` 被 Swift 导入为 `with:`（类型名冗余被去掉），
            // 成功回调必须带一个 VPDeviceFemaleModel 参数。
            manager.veepooSDKSettingDeviceFemale(
                with: model,
                settingMode: 2,
                // 2026-12-15（第 138 轮）：Swift 把该回调导入成
                // `(VPDeviceFemaleModel?) -> Void`，参数必须是 optional。
                successResult: { (deviceFemaleModel: VPDeviceFemaleModel?) in
                    guard let deviceFemaleModel else {
                        once.tryFinish(cont, .failed("设备未返回女性健康数据"))
                        return
                    }
                    var info = DeviceFemaleInfo()
                    info.lastMenstrualDate = deviceFemaleModel.lastMenstrualDate ?? ""
                    info.menstrualCircle = deviceFemaleModel.menstrualCircle
                    info.menstrualDays = deviceFemaleModel.menstrualDays
                    info.currentMenstrualDays = deviceFemaleModel.currentMenstrualDays
                    info.femaleState = Int(deviceFemaleModel.femaleState.rawValue)
                    once.tryFinish(cont, info.isEmpty ? .empty : .success(info))
                },
                failureResult: {
                    once.tryFinish(cont, .unsupported)
                })
        }
        #else
        return .sdkUnavailable
        #endif
    }
}

#endif

// MARK: - 生理期数据（对齐 Android `WomenHealthActivity` + `WomenData`）

/// 设备返回的生理期信息（字段对齐 Android `com.veepoo.protocol.model.datas.WomenData`）。
struct DeviceFemaleInfo: Equatable {
    /// 上次经期起始日（yyyy-MM-dd）
    var lastMenstrualDate: String = ""
    /// 周期间隔（天）
    var menstrualCircle: Int = 0
    /// 经期长度（天）
    var menstrualDays: Int = 0
    /// 当前经期天数（与 menstrualDays 不同，彩屏项目有效）
    var currentMenstrualDays: Int = 0
    /// 生理期状态（0 未设置 / 1 月经期 / 2 备孕期 / 3 怀孕期 / 4 辣妈期）
    var femaleState: Int = 0

    /// 状态中文名（对齐 Android 的 `生理期状态：` 值）。
    var stateLabel: String {
        switch femaleState {
        case 1: return "月经期"
        case 2: return "备孕期"
        case 3: return "怀孕期"
        case 4: return "辣妈期"
        default: return "未设置"
        }
    }

    /// 是否读到了有效数据。
    var isEmpty: Bool {
        lastMenstrualDate.isEmpty && menstrualCircle == 0 && menstrualDays == 0
    }
}

/// 读取结果：要么拿到数据，要么拿到明确的失败原因。
enum DeviceFemaleReadResult {
    case success(DeviceFemaleInfo)
    case notConnected
    case sdkUnavailable
    case unsupported
    case empty
    case failed(String)
}


