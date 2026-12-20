import Foundation

/// 穿戴设备名称匹配的唯一入口（2026-12-20，WEAR-034）。
///
/// 规则（与 Android `WearableProfile.nameTokenMatches` / 后端 `device_profiles` 对齐）：
/// 1. 型号/品牌词一律按「独立词」匹配——"YC165 A059" 里的 "C16" 不是 C16 手环；
/// 2. 玉成 YC 新固件（YC121/YC165/后续 YC+数字）用「YC+数字」品牌前缀族兜底；
/// 3. iOS 未集成玉成 SDK：扫描阶段不把玉成设备当作 Veepoo 设备连接，账号云端的玉成数据仍正常展示。
enum WearableNameMatch {
    static func containsToken(_ text: String, _ token: String) -> Bool {
        let n = text.lowercased()
        let p = token.lowercased()
        if p.isEmpty { return false }
        var from = n.startIndex
        while let range = n.range(of: p, range: from..<n.endIndex) {
            let left = range.lowerBound
            let right = range.upperBound
            let leftOK = left == n.startIndex || !isAlnum(n[n.index(before: left)])
            let rightOK = right == n.endIndex || !isAlnum(n[right])
            if leftOK && rightOK { return true }
            from = n.index(after: left)
        }
        return false
    }

    /// YC + 紧跟数字（YC121/YC165/后续新固件），避免 QYC-100 / YC-165 误伤。
    static func isYuchengFamily(_ name: String) -> Bool {
        let lower = name.trimmingCharacters(in: .whitespaces).lowercased()
        guard lower.hasPrefix("yc"), lower.count > 2 else { return false }
        let next = lower[lower.index(lower.startIndex, offsetBy: 2)]
        return next.isNumber
    }

    static func isYuchengName(_ name: String) -> Bool {
        if isYuchengFamily(name) { return true }
        return containsToken(name, "yucheng") || containsToken(name, "玉成")
    }

    private static func isAlnum(_ ch: Character) -> Bool {
        ch.isLetter || ch.isNumber
    }
}
