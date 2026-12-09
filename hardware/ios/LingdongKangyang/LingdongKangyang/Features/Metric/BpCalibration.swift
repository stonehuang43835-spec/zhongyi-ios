import Foundation

/// 血压个人校准（对齐 Android BpCalibrationStore 的最小闭环）。
/// 只影响 App 展示/AI 提示，不改写后端原始 metric。
struct BpCalibrationData: Codable {
    var sysOffset: Int
    var diaOffset: Int
    var refSys: Int
    var refDia: Int
    var samples: Int
    var at: TimeInterval
}

enum BpCalibrationStore {
    private static let key = "bp_calibration"

    static func load() -> BpCalibrationData? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(BpCalibrationData.self, from: data)
    }

    static func save(_ data: BpCalibrationData) {
        guard let raw = try? JSONEncoder().encode(data) else { return }
        UserDefaults.standard.set(raw, forKey: key)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }

    static func apply(sys: Int, dia: Int, calibration: BpCalibrationData?) -> (sys: Int, dia: Int) {
        guard let calibration else { return (sys, dia) }
        var nextSys = sys + calibration.sysOffset
        var nextDia = dia + calibration.diaOffset
        nextSys = min(250, max(70, nextSys))
        nextDia = min(150, max(40, nextDia))
        if nextSys <= nextDia { nextSys = nextDia + 10 }
        return (nextSys, nextDia)
    }

    static func confidence(_ calibration: BpCalibrationData?) -> String {
        guard let calibration else { return "未校准" }
        let days = (Date().timeIntervalSince1970 - calibration.at) / 86400
        if calibration.samples >= 3 && days <= 30 { return "较高" }
        if calibration.samples >= 1 { return "中" }
        return "低"
    }
}
