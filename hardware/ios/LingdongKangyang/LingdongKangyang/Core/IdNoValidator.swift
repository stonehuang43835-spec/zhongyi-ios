import Foundation

/// 2026-12-13（IDENT-003）身份证号校验与格式化。
///
/// 规则与后端 `identity_binding.is_valid_id_no()`、Android `validateIdNo()`、
/// 鸿蒙 `validateIdNo()` **完全一致**（GB 11643-1999）：
///
///     18 位 = 6 位地区 + 8 位生日 + 3 位顺序 + 1 位校验码（10X98765432）
///     权重  = 7 9 10 5 8 4 2 1 6 3 7 9 10 5 8 4 2
///
/// 四端同一算法，保证「本地拦下的」和「服务端拒绝的」永远一致，
/// 不会出现客户端放过、服务端 400 的体验断裂。
enum IdNoValidator {

    /// 校验身份证号。
    /// - Returns: `nil` 表示合法；否则返回给用户看的错误提示。
    static func validate(_ raw: String) -> String? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if s.isEmpty { return nil }
        guard s.count == 18 else {
            return "身份证号应为 18 位，当前 \(s.count) 位"
        }
        let chars = Array(s)
        for i in 0..<17 {
            guard chars[i].isNumber else {
                return "身份证号前 17 位必须是数字"
            }
        }
        let last = chars[17]
        guard last.isNumber || last == "X" else {
            return "身份证号最后一位只能是数字或 X"
        }
        // 生日合法性
        let yearStr = String(chars[6..<10])
        let monthStr = String(chars[10..<12])
        let dayStr = String(chars[12..<14])
        guard let year = Int(yearStr), let month = Int(monthStr), let day = Int(dayStr),
              year >= 1900, year <= 2100,
              month >= 1, month <= 12,
              day >= 1, day <= 31 else {
            return "身份证号里的出生日期不合法"
        }
        // 校验码
        let weights = [7, 9, 10, 5, 8, 4, 2, 1, 6, 3, 7, 9, 10, 5, 8, 4, 2]
        let codes = Array("10X98765432")
        var sum = 0
        for i in 0..<17 {
            guard let digit = chars[i].wholeNumberValue else {
                return "身份证号前 17 位必须是数字"
            }
            sum += digit * weights[i]
        }
        guard codes[sum % 11] == last else {
            return "身份证号校验码不正确，请核对后重新输入"
        }
        return nil
    }

    /// 从身份证解析出生日期（`yyyy-MM-dd`），失败返回 nil。
    static func birthDate(from raw: String) -> String? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard s.count == 18 else { return nil }
        let chars = Array(s)
        let year = String(chars[6..<10])
        let month = String(chars[10..<12])
        let day = String(chars[12..<14])
        guard Int(month) != nil, Int(day) != nil else { return nil }
        return "\(year)-\(month)-\(day)"
    }

    /// 从身份证解析性别（`male` / `female`），失败返回 nil。
    /// 第 17 位（索引 16）奇数为男、偶数为女。
    static func gender(from raw: String) -> String? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard s.count == 18 else { return nil }
        let chars = Array(s)
        guard let digit = chars[16].wholeNumberValue else { return nil }
        return digit % 2 == 1 ? "male" : "female"
    }

    /// 国籍选项（与 Android / Harmony 保持一致）。
    static let nationalityOptions: [(code: String, label: String)] = [
        ("CN", "中国"),
        ("CN-HMT", "港澳台"),
        ("OTHER", "其他")
    ]
}
