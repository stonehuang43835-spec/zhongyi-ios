import Foundation
import HealthKit

/// 晨间起床检测（2026-12-15 用户需求，与 Android `MorningWakeDetector` / 鸿蒙同口径）。
///
/// **用户口径**：「早上起床，程序数据发现用户在走动了（不是起夜的走动，是 5 点后），
/// 就自动语音问候早晨，然后提醒用户进行今日首检。」
///
/// **判定规则**：
/// - 只认 **5:00–12:00** 的步数——0–5 点走的是起夜，不算起床；
/// - 用 HealthKit 查「今天 5:00 起」的步数累计，相比已记录水位新增 ≥25 步才算真的走动；
/// - 同一自然日只触发一次（状态存 UserDefaults，杀进程/重启不重复）。
///
/// **为什么不常驻后台**：iOS 后台执行窗口极短，常驻计步既费电又过不了审核。
/// 这里采用「回前台时检查」的策略——用户起床后打开 App 即触发，
/// 与 Android「后台服务随时判定」略有差异，但不影响核心体验。
///
/// ⚠️ 环境说明：Windows 无 Xcode，本文件仅为**静态实现**，
/// 编译与真机验证须由 CI（macos-latest）完成。
enum MorningWakeDetector {

    static let wakeEarliestHour = 5
    static let morningEndHour = 12
    static let stepDeltaThreshold = 25

    private static let dayKey = "morning_wake.greeted_on"
    private static let stepsDayKey = "morning_wake.steps_on"
    private static let stepsMaxKey = "morning_wake.steps_max"

    /// 是否处在可判定的早晨时段（5:00–12:00）。
    static func inMorningWindow(_ now: Date = Date()) -> Bool {
        let hour = Calendar.current.component(.hour, from: now)
        return hour >= wakeEarliestHour && hour < morningEndHour
    }

    /// 今天是否已经做过起床播报。
    static func alreadyGreetedToday(_ now: Date = Date()) -> Bool {
        let saved = UserDefaults.standard.string(forKey: dayKey) ?? ""
        return saved == dayKeyString(now)
    }

    static func markGreetedToday(_ now: Date = Date()) {
        UserDefaults.standard.set(dayKeyString(now), forKey: dayKey)
    }

    /// 调试/重置用。
    static func resetToday() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: dayKey)
        defaults.removeObject(forKey: stepsDayKey)
        defaults.removeObject(forKey: stepsMaxKey)
    }

    /// 起床判定：返回 true 表示应触发晨间播报。
    ///
    /// - Parameter todaySteps: 今天 5:00 起累计步数（由 HealthKit 查询得到）
    static func checkAndDetect(todaySteps: Int, now: Date = Date()) -> Bool {
        if !inMorningWindow(now) { return false }
        if alreadyGreetedToday(now) { return false }

        let defaults = UserDefaults.standard
        let savedDay = defaults.string(forKey: stepsDayKey) ?? ""
        var baseline = (savedDay == dayKeyString(now)) ? defaults.integer(forKey: stepsMaxKey) : 0

        if todaySteps < stepDeltaThreshold { return false }
        let delta = todaySteps - baseline
        if delta < stepDeltaThreshold {
            // 水位在推进（确实在走），但增量不够，先记水位不触发
            defaults.set(dayKeyString(now), forKey: stepsDayKey)
            defaults.set(todaySteps, forKey: stepsMaxKey)
            baseline = todaySteps
            return false
        }
        defaults.set(dayKeyString(now), forKey: stepsDayKey)
        defaults.set(todaySteps, forKey: stepsMaxKey)
        return true
    }

    /// 从 HealthKit 读「今天 5:00 起」的步数；不可用时返回 -1。
    static func todayStepsFromHealthKit(now: Date = Date()) async -> Int {
        let store = HKHealthStore()
        guard HKHealthStore.isHealthDataAvailable(),
              let stepType = HKObjectType.quantityType(forIdentifier: .stepCount) else {
            return -1
        }
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: now)
        guard let windowStart = calendar.date(byAdding: .hour,
                                              value: wakeEarliestHour, to: startOfDay) else {
            return -1
        }
        // 5 点还没到（凌晨）时，用今天 0 点起算，避免区间为负
        let begin = min(windowStart, now)
        let predicate = HKQuery.predicateForSamples(withStart: begin, end: now, options: .strictStartDate)

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: stepType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, _ in
                guard let sum = result?.sumQuantity() else {
                    continuation.resume(returning: -1)
                    return
                }
                continuation.resume(returning: Int(sum.doubleValue(for: HKUnit.count())))
            }
            store.execute(query)
        }
    }

    private static func dayKeyString(_ now: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.string(from: now)
    }
}
