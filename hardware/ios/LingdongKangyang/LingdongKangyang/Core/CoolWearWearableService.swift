import Foundation
import CoreBluetooth

#if canImport(BluetoothLibrary) && !targetEnvironment(simulator)
import BluetoothLibrary

/// CoolWear K6 手环接入（对接 Android `coolwear_bluesdk` 的同类能力）：
/// 扫描 → 连接 → 读取电量/计步/心率/血氧/血压。
/// 数据通过 `CEProductK6ReceiveDataNoticeKey` 通知返回，字段名用容错解析。
final class CoolWearWearableService: WearableService {
    private var scanned: [String: SearchPeripheral] = [:]
    private var connected = false
    private var peripheral: CBPeripheral?
    private var observers: [NSObjectProtocol] = []

    private var product: CEProductK6 { CEProductK6.shareInstance() }

    var isConnected: Bool { connected }

    private func startObserving() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: Notification.Name(rawValue: ScanPeripheralsNoticeKey), object: nil, queue: .main) { [weak self] note in
            guard let self else { return }
            let list = (note.userInfo?["value"] as? [SearchPeripheral]) ?? (note.object as? [SearchPeripheral]) ?? []
            for item in list {
                guard let name = item.name(), !name.isEmpty else { continue }
                self.scanned[item.deviceID() ?? name] = item
            }
        })
        observers.append(center.addObserver(forName: Notification.Name(rawValue: ProductStatusChangeNoticeKey), object: nil, queue: .main) { [weak self] note in
            guard let self else { return }
            let raw = (note.userInfo?["value"] as? NSNumber)?.intValue ?? (note.object as? NSNumber)?.intValue ?? -1
            if let status = ProductStatus(rawValue: raw) {
                self.connected = (status == .completed)
            }
        })
    }

    func scan() async throws -> [WearableDevice] {
        startObserving()
        scanned.removeAll()
        product.startScan()
        try? await Task.sleep(nanoseconds: 8_000_000_000)
        product.stopScan()
        return scanned.map { key, item in
            let name = item.name() ?? "CoolWear 手环"
            return WearableDevice(id: key, name: name, profileId: "coolwear_k6")
        }
    }

    func connect(_ device: WearableDevice) async throws {
        guard let item = scanned[device.id], let cb = item.peripheral else { throw WearableError.notConnected }
        startObserving()
        let flag = OnceFlag()
        let ok: Bool = await withCheckedContinuation { continuation in
            let center = NotificationCenter.default
            var observer: NSObjectProtocol?
            observer = center.addObserver(forName: Notification.Name(rawValue: ProductStatusChangeNoticeKey), object: nil, queue: .main) { note in
                let raw = (note.userInfo?["value"] as? NSNumber)?.intValue ?? (note.object as? NSNumber)?.intValue ?? -1
                if let status = ProductStatus(rawValue: raw) {
                    if status == .completed {
                        if let observer { center.removeObserver(observer) }
                        flag.fire { continuation.resume(returning: true) }
                    } else if status == .disconnected || status == .powerOff {
                        if let observer { center.removeObserver(observer) }
                        flag.fire { continuation.resume(returning: false) }
                    }
                }
            }
            product.connect(cb)
            DispatchQueue.main.asyncAfter(deadline: .now() + 25) {
                if let observer { center.removeObserver(observer) }
                flag.fire { continuation.resume(returning: false) }
            }
        }
        guard ok else { throw WearableError.notConnected }
        connected = true
        peripheral = cb
    }

    func readSnapshot() async throws -> WearableSnapshot {
        guard connected else { throw WearableError.notConnected }
        var battery: Int?
        var steps: Int?
        var heartRate: Int?
        var spo2: Int?
        var bloodPressure: String?
        var calories: Double?
        var distance: Double?
        var sleepHours: Double?

        if let item = scanned.values.first(where: { $0.peripheral == peripheral }) {
            let value = item.deviceElectricity()
            if value > 0 { battery = value }
        }

        let flag = OnceFlag()
        let center = NotificationCenter.default
        var observer: NSObjectProtocol?
        observer = center.addObserver(forName: Notification.Name(rawValue: CEProductK6ReceiveDataNoticeKey), object: nil, queue: .main) { note in
            guard let userInfo = note.userInfo else { return }
            let dataType = (userInfo["DataType"] as? NSNumber)?.intValue ?? 0
            guard let data = userInfo["Data"] as? [String: Any] else { return }
            switch dataType {
            case Int(K6_DataFuncType.DATA_TYPE_BATTERY_INFO.rawValue):
                battery = battery ?? Self.number(in: data, hints: ["battery", "electric", "power"]).map { Int($0) }
            case Int(K6_DataFuncType.DATA_TYPE_COUNTER.rawValue), Int(K6_DataFuncType.DATA_TYPE_REAL_SPORT.rawValue):
                steps = steps ?? Self.number(in: data, hints: ["step"]).map { Int($0) }
                calories = calories ?? Self.number(in: data, hints: ["calorie", "kcal"])
                distance = distance ?? Self.number(in: data, hints: ["distance", "dis"])
            case Int(K6_DataFuncType.DATA_TYPE_REAL_HEART.rawValue), Int(K6_DataFuncType.DATA_TYPE_REAL_HR.rawValue):
                heartRate = heartRate ?? Self.number(in: data, hints: ["heart", "hr"]).map { Int($0) }
            case Int(K6_DataFuncType.DATA_TYPE_REAL_O2.rawValue):
                spo2 = spo2 ?? Self.number(in: data, hints: ["o2", "oxygen", "spo2"]).map { Int($0) }
            case Int(K6_DataFuncType.DATA_TYPE_REAL_BP.rawValue):
                let sys = Self.number(in: data, hints: ["systolic", "sys", "high"])
                let dia = Self.number(in: data, hints: ["diastolic", "dia", "low"])
                if let sys, let dia, sys > 40, dia > 20 { bloodPressure = "\(Int(sys))/\(Int(dia))" }
            case Int(K6_DataFuncType.DATA_TYPE_SLEEP.rawValue):
                if let value = Self.number(in: data, hints: ["sleep", "duration"]) {
                    sleepHours = value > 30 ? value / 60.0 : value
                }
            default:
                break
            }
        }

        let batteryCmd = CE_RequestBatteryCmd()
        let counterCmd = CE_RequestCounterInfoCmd()
        let measureCmd = CE_SyncHeartO2Cmd()
        measureCmd.status = 1
        product.sendCmd(toDevice: batteryCmd) { _ in }
        product.sendCmd(toDevice: counterCmd) { _ in }
        product.sendCmd(toDevice: measureCmd) { _ in }

        try? await Task.sleep(nanoseconds: 18_000_000_000)
        measureCmd.status = 0
        product.sendCmd(toDevice: measureCmd) { _ in }
        if let observer { center.removeObserver(observer) }

        var metrics: [WearableMetric] = []
        let now = Date()
        if let battery { metrics.append(WearableMetric(type: "battery", value: Double(battery), valueText: nil, unit: "%", startAt: now)) }
        if let steps, steps > 0 { metrics.append(WearableMetric(type: "steps", value: Double(steps), valueText: nil, unit: "steps", startAt: now)) }
        if let heartRate, heartRate > 0 { metrics.append(WearableMetric(type: "heart_rate", value: Double(heartRate), valueText: nil, unit: "bpm", startAt: now)) }
        if let spo2, spo2 > 0 { metrics.append(WearableMetric(type: "spo2", value: Double(spo2), valueText: nil, unit: "%", startAt: now)) }
        if let bloodPressure { metrics.append(WearableMetric(type: "blood_pressure", value: nil, valueText: bloodPressure, unit: "mmHg", startAt: now)) }
        if let sleepHours, sleepHours > 0 { metrics.append(WearableMetric(type: "sleep", value: sleepHours, valueText: nil, unit: "h", startAt: now)) }
        if let calories, calories > 0 { metrics.append(WearableMetric(type: "active_energy", value: calories, valueText: nil, unit: "kcal", startAt: now)) }
        if let distance, distance > 0 { metrics.append(WearableMetric(type: "distance", value: distance, valueText: nil, unit: "km", startAt: now)) }

        return WearableSnapshot(
            battery: battery, steps: steps, heartRate: heartRate, bloodPressure: bloodPressure,
            spo2: spo2, sleepHours: sleepHours, hrv: nil, stress: nil, temperature: nil,
            activeEnergy: calories, distance: distance, metrics: metrics, measuredAt: now
        )
    }

    func setPassword(_ password: String) async -> Bool { false }
    /// 2026-12-13（REC-018）：K6 暂无密码校验能力，按不支持处理（false）。
    func verifyPassword(_ password: String) async -> Bool { false }

    /// 按 MAC 连接（对齐 Android `connectDeviceByMac`）。
    /// K6 的 SDK 以 `deviceID` 索引已扫描设备；未扫描过则无法按 MAC 直连，显式报错。
    func connect(mac: String, nameHint: String) async throws {
        let key = scanned.keys.first { $0.caseInsensitiveCompare(mac) == .orderedSame }
        guard let key, let item = scanned[key] else {
            throw WearableError.notConnected
        }
        try await connect(WearableDevice(id: key,
                                         name: item.name() ?? nameHint,
                                         profileId: "coolwear_k6"))
    }

    /// K6 产品能力不含主动实测血压/体温（对齐 Android：K6 只读历史值）。
    func measureBloodPressure() async throws -> (systolic: Int, diastolic: Int)? { nil }
    func measureTemperature() async throws -> Double? { nil }

    func disconnect() async {
        product.connect.cancel()
        connected = false
    }

    // MARK: - 容错取数

    private static func number(in dict: [String: Any], hints: [String]) -> Double? {
        for (key, value) in dict {
            let lower = key.lowercased()
            guard hints.contains(where: { lower.contains($0) }) else { continue }
            if let n = value as? NSNumber { return n.doubleValue }
            if let s = value as? String, let n = Double(s) { return n }
        }
        for value in dict.values {
            if let nested = value as? [String: Any], let n = number(in: nested, hints: hints) { return n }
        }
        return nil
    }
}
#else
final class CoolWearWearableService: WearableService {
    var isConnected: Bool { false }
    func scan() async throws -> [WearableDevice] { throw WearableError.sdkUnavailable }
    func connect(_ device: WearableDevice) async throws { throw WearableError.sdkUnavailable }
    func connect(mac: String, nameHint: String) async throws { throw WearableError.sdkUnavailable }
    func readSnapshot() async throws -> WearableSnapshot { throw WearableError.sdkUnavailable }
    func setPassword(_ password: String) async -> Bool { false }
    func verifyPassword(_ password: String) async -> Bool { false }
    /// K6 无血压/体温测量能力（对齐 Android：K6 只读电量/计步/心率/血氧/血压历史值）。
    func measureBloodPressure() async throws -> (systolic: Int, diastolic: Int)? { nil }
    func measureTemperature() async throws -> Double? { nil }

    func disconnect() async {}
}
#endif
