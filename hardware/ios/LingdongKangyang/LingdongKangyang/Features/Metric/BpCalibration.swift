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

    /// 把本地校准上传服务端（2026-12-13，BP-002）。
    ///
    /// 校准是全局规则，唯一事实来源是服务端 `member_bp_calibrations`：
    /// 原先 iOS 只写 UserDefaults，导致 iOS 校准后 ESP/小智、Web、综合评估
    /// 仍拿原始穿戴值，同一句“我的血压是多少”在端与端之间答案不一致（BP-001 形态）。
    /// `data == nil` 时上传 0/0，让服务端也不再套用旧偏移。
    static func syncToServer(memberId: String?, token: String?,
                             language: String, data: BpCalibrationData?) async {
        guard let memberId, !memberId.isEmpty else { return }
        var body: [String: Any] = ["sys_offset": 0, "dia_offset": 0, "samples": 0]
        if let data {
            body["sys_offset"] = data.sysOffset
            body["dia_offset"] = data.diaOffset
            body["ref_sys"] = data.refSys
            body["ref_dia"] = data.refDia
            body["samples"] = data.samples
        }
        // 同步失败不影响本地展示；下次保存/打开指标页会再试。
        _ = try? await APIClient.payload(
            "/api/v1/records/members/\(memberId)/bp-calibration",
            method: "PUT", body: body, token: token, language: language)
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
