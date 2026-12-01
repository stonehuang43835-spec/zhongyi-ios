import Foundation

/// 后端统一信封 `Code/Message/Data`（兼容小写）。
/// 复杂页面按 Android 的口径处理：取 payload 后按字段取值，避免为 102 个接口写死 102 套 Codable。
struct APIClient {
    static let baseURL = URL(string: "https://tend.ldityun.com")!

    enum Failure: LocalizedError {
        case transport(String)
        case http(Int, String)
        case payload(String)

        var errorDescription: String? {
            switch self {
            case .transport(let text): return "网络不可用：\(text)"
            case .http(let code, let text): return "服务返回 \(code)：\(text.prefix(120))"
            case .payload(let text): return text
            }
        }
    }

    /// 原始请求，返回信封里的 payload（Data/data）。
    static func payload(
        _ path: String,
        method: String = "GET",
        body: [String: Any]? = nil,
        token: String? = nil,
        language: String = "zh-CN"
    ) async throws -> Any {
        if let demo = DemoMode.payload(for: path) { return demo }
        let data = try await raw(path, method: method, body: body, token: token, language: language)
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw Failure.payload("响应不是 JSON 对象")
        }
        let message = (object["Message"] ?? object["message"]) as? String
        if let payload = object["Data"] ?? object["data"], !(payload is NSNull) {
            return payload
        }
        throw Failure.payload(message?.isEmpty == false ? message! : "服务未返回数据")
    }

    static func raw(
        _ path: String,
        method: String = "GET",
        body: [String: Any]? = nil,
        token: String? = nil,
        language: String = "zh-CN"
    ) async throws -> Data {
        guard let url = URL(string: path, relativeTo: baseURL)?.absoluteURL else {
            throw Failure.transport("非法路径 \(path)")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(language, forHTTPHeaderField: "Accept-Language")
        if let token, !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw Failure.transport("无响应") }
        guard (200..<300).contains(http.statusCode) else {
            throw Failure.http(http.statusCode, String(data: data, encoding: .utf8) ?? "")
        }
        return data
    }

    // MARK: - 快捷取值（与 Android JSONObject 用法一致）

    static func dict(_ value: Any?) -> [String: Any] { value as? [String: Any] ?? [:] }
    static func array(_ value: Any?) -> [Any] { value as? [Any] ?? [] }
    static func string(_ value: Any?) -> String? {
        if let text = value as? String, !text.isEmpty { return text }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }
    static func double(_ value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        if let text = value as? String { return Double(text) }
        return nil
    }
    static func int(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        if let text = value as? String { return Int(text) }
        return nil
    }
    static func bool(_ value: Any?) -> Bool? {
        if let value = value as? Bool { return value }
        if let number = value as? NSNumber { return number.boolValue }
        return nil
    }
}

extension [String: Any] {
    func str(_ key: String) -> String? { APIClient.string(self[key]) }
    func num(_ key: String) -> Double? { APIClient.double(self[key]) }
    func integer(_ key: String) -> Int? { APIClient.int(self[key]) }
    func flag(_ key: String) -> Bool { APIClient.bool(self[key]) ?? false }
    func obj(_ key: String) -> [String: Any] { APIClient.dict(self[key]) }
    func list(_ key: String) -> [Any] { APIClient.array(self[key]) }
    func listOfDicts(_ key: String) -> [[String: Any]] {
        APIClient.array(self[key]).compactMap { $0 as? [String: Any] }
    }
}
