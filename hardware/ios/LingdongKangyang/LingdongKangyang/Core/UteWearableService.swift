import Foundation
import CoreBluetooth
import CallKit

#if canImport(UTESmartBandApi) && !targetEnvironment(simulator)
import UTESmartBandApi

/// 玉成 Ute（RK 协议）G69 —— 独立 profile `ute_band`，与 Veepoo/CoolWear 完全隔离。
///
/// 只接入当前设备能力位声明的指标方向（步数/距离/热量、心率、睡眠、血氧、体温、HRV、压力）；
/// 体温/HRV/压力先检查 `UTEModelDevices` 能力位再发同步指令，避免对不支持设备触发厂商错误。
/// 累计类只产出「当日增量」：按 MAC 分桶保存当天基线，跨天/回落时归零。
final class UteWearableService: NSObject, WearableService, UTEManagerDelegate, CXCallObserverDelegate {
    static let profileId = "ute_band"

    private let client = UTESmartBandClient.sharedInstance()
    private let defaults = UserDefaults.standard
    private var scanned: [String: UTEModelDevices] = [:]
    private var connectedModel: UTEModelDevices?
    private var connectedFlag = false
    private var connectContinuation: CheckedContinuation<Bool, Never>?
    private var syncContinuation: CheckedContinuation<Bool, Never>?
    private var syncSettleWorkItem: DispatchWorkItem?
    private var syncTimeoutWorkItem: DispatchWorkItem?
    private var pendingRun: [UTEModelRunData] = []
    private var pendingHRM: [UTEModelHRMData] = []
    private var pendingSleep: [UTEModelSleepData] = []
    private var pendingOxygen: [UTEModelBloodOxygenData] = []
    private var pendingTemperature: [UTEModelBodyTemperature] = []
    private var pendingHRV: [UTEModelHRV] = []
    private var pendingLocalHRV: [UTEModelHRV] = []
    private var pendingMPF: [UTEModelMPFInfo] = []
    private let callObserver = CXCallObserver()
    private var ringingCallUUID: UUID?

    override init() {
        super.init()
        client.initUTESmartBandClient()
        client.delegate = self
        client.isScanAllDevice = true
        client.isScanRepeat = true
        callObserver.setDelegate(self, queue: .main)
    }

    var isConnected: Bool {
        if let model = client.connectedDevicesModel, model.isConnected { return true }
        return connectedFlag
    }

    // MARK: - 设备标识（MAC）

    /// SDK 的 `addressStr` 形如 "152a354b5e66"，统一规范化为 AA:BB:...；缺失时回退 SDK identifier。
    /// 出厂 MAC：SDK 从广播厂商数据（kCBAdvDataManufacturerData）解析的 advertisementAddress，
    /// e.g. "112233445566"；校验 12 位十六进制、单播（首字节最低位 0）、非全 0/全 FF。
    private static func factoryMacOf(_ model: UTEModelDevices) -> String {
        let raw = (model.advertisementAddress ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let hex = raw.replacingOccurrences(of: ":", with: "").replacingOccurrences(of: "-", with: "")
        guard hex.count == 12, hex.allSatisfy({ $0.isHexDigit }) else { return "" }
        let upper = hex.uppercased()
        guard upper != "000000000000", upper != "FFFFFFFFFFFF",
              let first = UInt8(upper.prefix(2), radix: 16), (first & 0x01) == 0 else { return "" }
        return WearableMac.normalize(hex)
    }

    private static func macOf(_ model: UTEModelDevices) -> String {
        // 绑定身份优先用出厂 MAC（广播地址可能是随机地址，会轮换）；拿不到才回退广播地址/identifier。
        let factory = factoryMacOf(model)
        if !factory.isEmpty { return factory }
        let normalized = WearableMac.normalize(model.addressStr)
        if !normalized.isEmpty { return normalized }
        return model.identifier ?? ""
    }

    private static func syncTimeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HH-mm"
        return formatter.string(from: date)
    }

    private static func dayKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private static func parseSleepTime(_ text: String?) -> Date? {
        guard let text, !text.isEmpty else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HH-mm"
        return formatter.date(from: text)
    }

    // MARK: - WearableService

    func scan() async throws -> [WearableDevice] {
        if CBManager.authorization == .denied || CBManager.authorization == .restricted {
            throw WearableError.bluetoothDenied
        }
        scanned.removeAll()
        client.startScanDevices()
        try? await Task.sleep(nanoseconds: 8_000_000_000)
        client.stopScanDevices()
        return scanned.values.compactMap { model in
            // 2026-12-20（WEAR-037）：UTESmartBandClient 自身按产品协议扫描（filterName 默认 nil），
            // 不能再按 G69 名称二次过滤；否则 Ute 同系列的新型号（如 SDK 已支持的其它型号）永远不显示。
            let name = (model.name ?? "").trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { return nil }
            return WearableDevice(id: UteWearableService.macOf(model), name: name,
                                  profileId: UteWearableService.profileId)
        }
    }

    func connect(_ device: WearableDevice) async throws {
        guard let model = scanned[device.id] else { throw WearableError.notConnected }
        try await connect(model: model)
    }

    func connect(mac: String, nameHint: String) async throws {
        let normalized = WearableMac.normalize(mac)
        guard !normalized.isEmpty else { throw WearableError.notConnected }
        if let model = scanned.values.first(where: { UteWearableService.macOf($0) == normalized }) {
            try await connect(model: model)
            return
        }
        // 已保存设备重连：本次进程尚未扫描过，补一次短扫描找模型
        client.startScanDevices()
        try? await Task.sleep(nanoseconds: 6_000_000_000)
        client.stopScanDevices()
        guard let model = scanned.values.first(where: { UteWearableService.macOf($0) == normalized }) else {
            throw WearableError.notConnected
        }
        try await connect(model: model)
    }

    private func connect(model: UTEModelDevices) async throws {
        connectedModel = model
        let ok = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            connectContinuation = continuation
            client.connect(model)
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in
                guard let self, let pending = self.connectContinuation else { return }
                self.connectContinuation = nil
                pending.resume(returning: false)
            }
        }
        if !ok { throw WearableError.notConnected }
    }

    func readSnapshot() async throws -> WearableSnapshot {
        guard isConnected, let model = connectedModel ?? client.connectedDevicesModel else {
            throw WearableError.notConnected
        }
        let liveModel = client.connectedDevicesModel ?? model
        let mac = UteWearableService.macOf(model)
        pendingRun = []
        pendingHRM = []
        pendingSleep = []
        pendingOxygen = []
        pendingTemperature = []
        pendingHRV = []
        pendingLocalHRV = []
        pendingMPF = []
        syncSettleWorkItem?.cancel()
        syncSettleWorkItem = nil
        syncTimeoutWorkItem?.cancel()
        syncTimeoutWorkItem = nil
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: Date())
        let from = UteWearableService.syncTimeString(dayStart)
        let dayOnly = UteWearableService.dayKey(dayStart)
        _ = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            syncContinuation = continuation
            // UTEDeviceDataType 原始值：0=Steps 1=Sleep 2=HRM 5=BloodOxygen 15=MPF（见 UTEDefine.h）
            _ = client.syncDataCustomTime(from, type: UTEDeviceDataType(rawValue: 0)!)
            _ = client.syncDataCustomTime(from, type: UTEDeviceDataType(rawValue: 1)!)
            _ = client.syncDataCustomTime(from, type: UTEDeviceDataType(rawValue: 2)!)
            _ = client.syncDataCustomTime(from, type: UTEDeviceDataType(rawValue: 5)!)
            // 体温/HRV/压力只在设备能力位声明支持时发起同步
            if liveModel.isHasBodyTemperature {
                _ = client.syncBodyTemperature(from)
            }
            if liveModel.isHasLocalHRV {
                _ = client.syncLocalHistoryHRV(from: dayOnly)
            }
            if liveModel.isHasHRVTest {
                _ = client.syncHistoryHRV(from: dayOnly)
            }
            if liveModel.isHasMPF {
                _ = client.syncDataCustomTime(from, type: UTEDeviceDataType(rawValue: 15)!)
            }
            let timeout = DispatchWorkItem { [weak self] in
                self?.finishSync(false)
            }
            syncTimeoutWorkItem = timeout
            DispatchQueue.main.asyncAfter(deadline: .now() + 12, execute: timeout)
        }
        return buildSnapshot(mac: mac, model: liveModel)
    }

    /// 多个同步请求会各自回调 `.syncSuccess`：等最后一个回调后再静默 3 秒收尾，超时 12 秒兜底。
    private func scheduleSyncSettle() {
        syncSettleWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.finishSync(true)
        }
        syncSettleWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
    }

    private func finishSync(_ ok: Bool) {
        syncSettleWorkItem?.cancel()
        syncSettleWorkItem = nil
        syncTimeoutWorkItem?.cancel()
        syncTimeoutWorkItem = nil
        guard let pending = syncContinuation else { return }
        syncContinuation = nil
        pending.resume(returning: ok)
    }

    private func buildSnapshot(mac: String, model: UTEModelDevices) -> WearableSnapshot {
        var metrics: [WearableMetric] = []
        let now = Date()
        let today = UteWearableService.dayKey(now)

        // 步数/距离/热量：取车载日累计最大值 → 减去本机当天已上报基线 → 当日增量
        var totalSteps = 0
        var totalDistanceMeters = 0.0
        var totalCalories = 0.0
        for run in pendingRun {
            if Int(run.totalSteps) > totalSteps { totalSteps = Int(run.totalSteps) }
            // UTEModelRunData.distances 单位为米，快照与上报统一为 km
            if Double(run.distances) > totalDistanceMeters { totalDistanceMeters = Double(run.distances) }
            if Double(run.calories) > totalCalories { totalCalories = Double(run.calories) }
        }
        let totalDistance = totalDistanceMeters / 1000.0
        if totalSteps > 0 && totalSteps <= 150_000 {
            let base = baseline(mac: mac, key: "steps", today: today, current: totalSteps)
            let delta = max(0, totalSteps - base)
            if delta > 0 {
                metrics.append(WearableMetric(type: "steps", value: Double(delta), valueText: nil, unit: "count", startAt: now))
            }
        }
        if totalDistance > 0 && totalDistance <= 150 {
            let base = baselineDouble(mac: mac, key: "distance", today: today, current: totalDistance)
            let delta = ((max(0, totalDistance - base)) * 100).rounded() / 100
            if delta > 0 {
                metrics.append(WearableMetric(type: "distance", value: delta, valueText: nil, unit: "km", startAt: now))
            }
        }
        if totalCalories > 0 && totalCalories <= 15_000 {
            let base = baselineDouble(mac: mac, key: "kcal", today: today, current: totalCalories)
            let delta = ((max(0, totalCalories - base)) * 10).rounded() / 10
            if delta > 0 {
                metrics.append(WearableMetric(type: "active_energy", value: delta, valueText: nil, unit: "kcal", startAt: now))
            }
        }

        // 心率：批次里最后一个有效值（30-210）
        var heartRate: Int?
        for hrm in pendingHRM {
            if let text = hrm.heartCount, let bpm = Int(text), bpm >= 30, bpm <= 210 {
                heartRate = bpm
            }
        }
        if let bpm = heartRate {
            metrics.append(WearableMetric(type: "heart_rate", value: Double(bpm), valueText: nil, unit: "bpm", startAt: now))
        }

        // 血氧：批次里最后一个有效值（70-100）
        var oxygen: Int?
        for item in pendingOxygen {
            let value = Int(item.value)
            if value >= 70 && value <= 100 { oxygen = value }
        }
        if let spo2 = oxygen {
            metrics.append(WearableMetric(type: "spo2", value: Double(spo2), valueText: nil, unit: "%", startAt: now))
        }

        // 体温：批次里最后一个有效值（30-45℃）
        var temperature: Double?
        for item in pendingTemperature {
            guard let raw = item.bodyTemperature, let value = Double(raw),
                  value >= 30, value <= 45 else { continue }
            temperature = (value * 10).rounded() / 10
        }
        if let value = temperature {
            metrics.append(WearableMetric(type: "temperature", value: value, valueText: nil, unit: "°C", startAt: now))
        }

        // HRV：标准/本地 HRV 批次里最后一个有效值（1-300 ms）
        var hrv: Double?
        for item in pendingHRV + pendingLocalHRV {
            let value = Double(item.value)
            if value >= 1 && value <= 300 { hrv = value }
        }
        if let value = hrv {
            metrics.append(WearableMetric(type: "hrv", value: value, valueText: nil, unit: "ms", startAt: now))
        }

        // 压力：取 MPF 的 pressure 字段（1-100），情绪/疲劳不单独上报
        var stress: Int?
        for item in pendingMPF {
            let value = item.pressure
            if value >= 1 && value <= 100 { stress = value }
        }
        if let value = stress {
            metrics.append(WearableMetric(type: "stress", value: Double(value), valueText: nil, unit: "", startAt: now))
        }

        // 睡眠：深睡/浅睡/REM 分段合计（分钟），原样带分阶段文本
        var sleepMinutes = 0
        var deepMinutes = 0
        var lightMinutes = 0
        var remMinutes = 0
        for sleep in pendingSleep {
            guard let start = UteWearableService.parseSleepTime(sleep.startTime),
                  let end = UteWearableService.parseSleepTime(sleep.endTime), end > start else { continue }
            let minutes = Int(end.timeIntervalSince(start) / 60)
            guard minutes > 0, minutes <= 24 * 60 else { continue }
            let type = sleep.sleepType.rawValue
            if type == 2 { lightMinutes += minutes }
            else if type == 1 { deepMinutes += minutes }
            else if type == 3 { remMinutes += minutes }
            else { continue }
            sleepMinutes += minutes
        }
        var sleepHours: Double?
        if sleepMinutes > 0 && sleepMinutes <= 24 * 60 {
            let hours = (Double(sleepMinutes) / 60.0 * 10).rounded() / 10
            sleepHours = hours
            var text = "深睡 \(deepMinutes)m / 浅睡 \(lightMinutes)m"
            if remMinutes > 0 { text += " / 快速眼动 \(remMinutes)m" }
            metrics.append(WearableMetric(type: "sleep", value: hours, valueText: text, unit: "h", startAt: now))
        }

        let battery = model.battery > 0 ? model.battery : nil
        return WearableSnapshot(
            battery: battery,
            steps: totalSteps > 0 ? totalSteps : nil,
            heartRate: heartRate,
            bloodPressure: nil,
            spo2: oxygen,
            sleepHours: sleepHours,
            hrv: hrv,
            stress: stress,
            temperature: temperature,
            activeEnergy: totalCalories > 0 ? totalCalories : nil,
            distance: totalDistance > 0 ? totalDistance : nil,
            metrics: metrics,
            measuredAt: now
        )
    }

    private func baseline(mac: String, key: String, today: String, current: Int) -> Int {
        let dayKey = "ute|\(mac)|\(key)|day"
        let baseKey = "ute|\(mac)|\(key)|base"
        let savedDay = defaults.string(forKey: dayKey) ?? ""
        var base = defaults.integer(forKey: baseKey)
        if savedDay != today || current < base {
            base = 0
            defaults.set(today, forKey: dayKey)
        }
        defaults.set(max(base, current), forKey: baseKey)
        return base
    }

    private func baselineDouble(mac: String, key: String, today: String, current: Double) -> Double {
        let dayKey = "ute|\(mac)|\(key)|day"
        let baseKey = "ute|\(mac)|\(key)|base"
        let savedDay = defaults.string(forKey: dayKey) ?? ""
        var base = defaults.double(forKey: baseKey)
        if savedDay != today || current < base {
            base = 0
            defaults.set(today, forKey: dayKey)
        }
        defaults.set(max(base, current), forKey: baseKey)
        return base
    }

    func setPassword(_ password: String) async -> Bool { false }
    func setPassword(_ password: String, currentPassword: String) async -> Bool { false }
    func verifyPassword(_ password: String) async -> Bool { false }
    func measureBloodPressure() async throws -> (systolic: Int, diastolic: Int)? { nil }
    func measureTemperature() async throws -> Double? { nil }

    private func sendCallOption(_ rawValue: Int) {
        guard isConnected else { return }
        _ = client.setUTEOption(UTEOption(rawValue: rawValue)!)
    }

    private func stopCallReminderIfNeeded() {
        guard ringingCallUUID != nil else { return }
        ringingCallUUID = nil
        sendCallOption(11)
    }

    // 来电：UTEOptionIncall=10 让手环震动；接听/挂断：UTEOptionHangup=11 停止。
    func callObserver(_ callObserver: CXCallObserver, callChanged call: CXCall) {
        if call.isOutgoing { return }
        if call.hasConnected || call.hasEnded {
            if ringingCallUUID == call.uuid {
                ringingCallUUID = nil
                sendCallOption(11)
            }
            return
        }
        if ringingCallUUID == nil && isConnected {
            ringingCallUUID = call.uuid
            sendCallOption(10)
        }
    }

    func disconnect() async {
        stopCallReminderIfNeeded()
        if let model = connectedModel ?? client.connectedDevicesModel {
            _ = client.disConnect(model)
        }
        connectedFlag = false
        connectedModel = nil
    }

    // MARK: - UTEManagerDelegate（全部 @optional，只实现用到的）

    func uteManagerDiscover(_ modelDevices: UTEModelDevices!) {
        guard let model = modelDevices,
              let name = model.name,
              !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        scanned[UteWearableService.macOf(model)] = model
    }

    func uteManagerDevicesSate(_ devicesState: UTEDevicesSate, error: Error!,
                               userInfo info: [AnyHashable: Any]! = [:]) {
        switch devicesState {
        case .connected:
            connectedFlag = true
            if let pending = connectContinuation {
                connectContinuation = nil
                pending.resume(returning: true)
            }
        case .disconnected:
            connectedFlag = false
            if let pending = connectContinuation {
                connectContinuation = nil
                pending.resume(returning: false)
            }
        case .syncSuccess:
            let payload = info ?? [:]
            if let arr = payload[kUTEQueryRunData] as? [UTEModelRunData] { pendingRun = arr }
            if let arr = payload[kUTEQueryHRMData] as? [UTEModelHRMData] { pendingHRM = arr }
            if let arr = payload[kUTEQuerySleepData] as? [UTEModelSleepData] { pendingSleep = arr }
            if let arr = payload[kUTEQueryBloodOxygenData] as? [UTEModelBloodOxygenData] { pendingOxygen = arr }
            if let arr = payload[kUTEQueryBodyTemperature] as? [UTEModelBodyTemperature] {
                pendingTemperature = arr
            } else if let one = payload[kUTEQueryBodyTemperature] as? UTEModelBodyTemperature {
                pendingTemperature = [one]
            }
            if let arr = payload[kUTEQueryHRV] as? [UTEModelHRV] {
                pendingHRV = arr
            } else if let one = payload[kUTEQueryHRV] as? UTEModelHRV {
                pendingHRV = [one]
            }
            if let arr = payload[kUTEQueryLocalHRV] as? [UTEModelHRV] {
                pendingLocalHRV = arr
            } else if let one = payload[kUTEQueryLocalHRV] as? UTEModelHRV {
                pendingLocalHRV = [one]
            }
            if let arr = payload[kUTEQueryMPF] as? [UTEModelMPFInfo] {
                pendingMPF = arr
            } else if let one = payload[kUTEQueryMPF] as? UTEModelMPFInfo {
                pendingMPF = [one]
            }
            if syncContinuation != nil {
                scheduleSyncSettle()
            }
        case .syncError:
            finishSync(false)
        default:
            break
        }
    }
}

#endif
