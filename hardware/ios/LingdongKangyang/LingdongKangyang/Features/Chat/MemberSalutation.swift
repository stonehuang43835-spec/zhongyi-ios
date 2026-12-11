import Foundation

/// 问询问候称呼：按性别/年龄变化；未知时退回全名，不猜测。
enum MemberSalutation {
    static func of(name: String, gender: String?, birthDate: String?) -> String {
        let who = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !who.isEmpty else { return "您" }
        if who.hasSuffix("爷爷") || who.hasSuffix("奶奶") || who.hasSuffix("叔叔") || who.hasSuffix("阿姨") {
            return who
        }
        guard let age = age(birthDate), age > 0 else { return who }
        let value = (gender ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let male = value == "male" || value == "m" || value == "男"
        let female = value == "female" || value == "f" || value == "女"
        guard male || female else { return who }
        let base = String(who.prefix(1))
        if age >= 65 { return base + (female ? "奶奶" : "爷爷") }
        if age >= 50 { return base + (female ? "阿姨" : "叔叔") }
        if age >= 30 { return base + (female ? "姐" : "哥") }
        return who
    }

    private static func age(_ birthDate: String?) -> Int? {
        guard let raw = birthDate, raw.count >= 10 else { return nil }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        guard let date = formatter.date(from: String(raw.prefix(10))) else { return nil }
        return Calendar.current.dateComponents([.year], from: date, to: Date()).year
    }
}
