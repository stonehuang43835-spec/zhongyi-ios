import Foundation
import HealthKit

/// HealthKit 接入（对应参考文档要求的 `NSHealthShareUsageDescription` / `NSHealthUpdateUsageDescription`）。
/// 只读取真实数据、只写入用户主动触发的测量结果；读不到就是 nil，不伪造。
@MainActor
final class HealthKitService: ObservableObject {
    static let shared = HealthKitService()

    @Published private(set) var authorized = false
    @Published private(set) var lastError: String?
    @Published private(set) var todaySteps: Int?
    @Published private(set) var latestHeartRate: Int?

    private let store = HKHealthStore()

    private var readTypes: Set<HKObjectType> {
        var types = Set<HKObjectType>()
        if let steps = HKObjectType.quantityType(forIdentifier: .stepCount) { types.insert(steps) }
        if let heart = HKObjectType.quantityType(forIdentifier: .heartRate) { types.insert(heart) }
        if let energy = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) { types.insert(energy) }
        if let distance = HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning) { types.insert(distance) }
        if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) { types.insert(sleep) }
        if let hrv = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN) { types.insert(hrv) }
        if let oxygen = HKObjectType.quantityType(forIdentifier: .oxygenSaturation) { types.insert(oxygen) }
        if let temp = HKObjectType.quantityType(forIdentifier: .bodyTemperature) { types.insert(temp) }
        if let resp = HKObjectType.quantityType(forIdentifier: .respiratoryRate) { types.insert(resp) }
        if let sys = HKObjectType.quantityType(forIdentifier: .bloodPressureSystolic) { types.insert(sys) }
        if let dia = HKObjectType.quantityType(forIdentifier: .bloodPressureDiastolic) { types.insert(dia) }
        return types
    }

    private var writeTypes: Set<HKSampleType> {
        var types = Set<HKSampleType>()
        if let heart = HKObjectType.quantityType(forIdentifier: .heartRate) { types.insert(heart) }
        if let energy = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) { types.insert(energy) }
        return types
    }

    var available: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestAuthorization() async {
        guard available else {
            lastError = "本机不支持健康数据（HealthKit 不可用）"
            return
        }
        do {
            try await store.requestAuthorization(toShare: writeTypes, read: readTypes)
            authorized = true
            lastError = nil
            await refresh()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func refresh() async {
        guard available else { return }
        todaySteps = await sum(.stepCount, since: Calendar.current.startOfDay(for: Date()))
        latestHeartRate = await latest(.heartRate)
    }

    /// 写入一条用户主动测量得到的心率（例如 App 内测得的静息心率），来源标记为本 App。
    func saveHeartRate(_ bpm: Int, at date: Date = Date()) async {
        guard available, bpm > 0 else { return }
        guard let type = HKQuantityType.quantityType(forIdentifier: .heartRate) else { return }
        let quantity = HKQuantity(unit: HKUnit.count().unitDivided(by: .minute()), doubleValue: Double(bpm))
        let sample = HKQuantitySample(type: type, quantity: quantity, start: date, end: date,
                                      metadata: [HKMetadataKeyWasUserEntered: true])
        do {
            try await store.save(sample)
            latestHeartRate = bpm
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func sum(_ identifier: HKQuantityTypeIdentifier, since: Date) async -> Int? {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: since, end: Date(), options: .strictStartDate)
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate,
                                          options: .cumulativeSum) { _, result, _ in
                let value = result?.sumQuantity()?.doubleValue(for: .count())
                continuation.resume(returning: value.map { Int($0.rounded()) })
            }
            store.execute(query)
        }
    }

    private func latest(_ identifier: HKQuantityTypeIdentifier) async -> Int? {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: Date().addingTimeInterval(-24 * 3600), end: Date())
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                let quantity = (samples?.first as? HKQuantitySample)?.quantity
                let unit = HKUnit.count().unitDivided(by: .minute())
                let value = quantity?.doubleValue(for: unit)
                continuation.resume(returning: value.map { Int($0.rounded()) })
            }
            store.execute(query)
        }
    }

    // MARK: - 导出给健康档案（Apple Watch / 健康 App）

    /// 读取步数、心率、活动能量、距离与昨晚睡眠，转换成可上报的指标。
    func exportMetrics() async -> [WearableMetric] {
        var metrics: [WearableMetric] = []
        let now = Date()
        if let steps = await sum(.stepCount, since: Calendar.current.startOfDay(for: now)), steps > 0 {
            metrics.append(WearableMetric(type: "steps", value: Double(steps), valueText: nil, unit: "steps", startAt: now))
        }
        if let hr = await latest(.heartRate), hr > 0 {
            metrics.append(WearableMetric(type: "heart_rate", value: Double(hr), valueText: nil, unit: "bpm", startAt: now))
        }
        if let energy = await sumQuantity(.activeEnergyBurned, unit: .kilocalorie(), since: Calendar.current.startOfDay(for: now)), energy > 0 {
            metrics.append(WearableMetric(type: "active_energy", value: energy, valueText: nil, unit: "kcal", startAt: now))
        }
        if let distance = await sumQuantity(.distanceWalkingRunning, unit: .meterUnit(with: .kilo), since: Calendar.current.startOfDay(for: now)), distance > 0 {
            metrics.append(WearableMetric(type: "distance", value: distance, valueText: nil, unit: "km", startAt: now))
        }
        if let sleep = await sleepHours(), sleep > 0 {
            metrics.append(WearableMetric(type: "sleep", value: sleep, valueText: nil, unit: "h", startAt: now))
        }
        if let hrv = await latestQuantityValue(.heartRateVariabilitySDNN, unit: .secondUnit(with: .milli)), hrv > 0 {
            metrics.append(WearableMetric(type: "hrv", value: hrv, valueText: nil, unit: "ms", startAt: now))
        }
        if let spo2 = await latestQuantityValue(.oxygenSaturation, unit: .percent()), spo2 > 0 {
            metrics.append(WearableMetric(type: "spo2", value: spo2 * 100, valueText: nil, unit: "%", startAt: now))
        }
        if let temp = await latestQuantityValue(.bodyTemperature, unit: .degreeCelsius()), temp > 30 {
            metrics.append(WearableMetric(type: "temperature", value: temp, valueText: nil, unit: "C", startAt: now))
        }
        if let respiration = await latestQuantityValue(.respiratoryRate, unit: HKUnit.count().unitDivided(by: .minute())), respiration > 0 {
            metrics.append(WearableMetric(type: "breathing_rate", value: respiration, valueText: nil, unit: "/min", startAt: now))
        }
        if let bp = await latestBloodPressure() {
            metrics.append(WearableMetric(type: "blood_pressure", value: nil, valueText: bp, unit: "mmHg", startAt: now))
        }
        return metrics
    }

    private func sumQuantity(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit, since: Date) async -> Double? {
        guard let type = HKObjectType.quantityType(forIdentifier: identifier) else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: since, end: Date(), options: .strictStartDate)
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate,
                                          options: .cumulativeSum) { _, result, _ in
                continuation.resume(returning: result?.sumQuantity()?.doubleValue(for: unit))
            }
            store.execute(query)
        }
    }

    /// 昨晚（前一天 18:00 到当天 12:00）的整夜睡眠小时数；不含午睡。
    private func sleepHours() async -> Double? {
        guard let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return nil }
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: Date())
        let evening = calendar.date(byAdding: .hour, value: -6, to: startOfToday) ?? startOfToday
        let noon = calendar.date(byAdding: .hour, value: 12, to: startOfToday) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: evening, end: noon, options: .strictStartDate)
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
                let asleep: Set<Int> = [
                    HKCategoryValueSleepAnalysis.asleep.rawValue,
                    HKCategoryValueSleepAnalysis.asleepCore.rawValue,
                    HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
                    HKCategoryValueSleepAnalysis.asleepREM.rawValue,
                    HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
                ]
                let seconds = (samples as? [HKCategorySample] ?? [])
                    .filter { asleep.contains($0.value) }
                    .reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
                continuation.resume(returning: seconds > 0 ? seconds / 3600.0 : nil)
            }
            store.execute(query)
        }
    }

    private func latestQuantityValue(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit) async -> Double? {
        guard let type = HKObjectType.quantityType(forIdentifier: identifier) else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: Date().addingTimeInterval(-24 * 3600), end: Date())
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                continuation.resume(returning: (samples?.first as? HKQuantitySample)?.quantity.doubleValue(for: unit))
            }
            store.execute(query)
        }
    }

    /// 最近一次血压（收缩/舒张），来自 HealthKit 关联记录或最近 24h 的两条独立记录。
    private func latestBloodPressure() async -> String? {
        let systolicId: HKQuantityTypeIdentifier = .bloodPressureSystolic
        let diastolicId: HKQuantityTypeIdentifier = .bloodPressureDiastolic
        let sys = await latestQuantityRaw(systolicId, unit: .millimeterOfMercury())
        let dia = await latestQuantityRaw(diastolicId, unit: .millimeterOfMercury())
        guard let sys, let dia, sys > 40, dia > 20, sys > dia else { return nil }
        return "\(Int(sys))/\(Int(dia))"
    }

    private func latestQuantityRaw(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit) async -> Double? {
        guard let type = HKObjectType.quantityType(forIdentifier: identifier) else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: Date().addingTimeInterval(-7 * 24 * 3600), end: Date())
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                continuation.resume(returning: (samples?.first as? HKQuantitySample)?.quantity.doubleValue(for: unit))
            }
            store.execute(query)
        }
    }}
