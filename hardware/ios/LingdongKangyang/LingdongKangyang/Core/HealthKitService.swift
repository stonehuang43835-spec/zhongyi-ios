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
}
