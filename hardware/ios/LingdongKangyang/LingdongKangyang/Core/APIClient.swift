import Foundation

/// 后端统一信封 `Code/Message/Data`（兼容小写）。
/// 复杂页面按 Android 的口径处理：取 payload 后按字段取值，避免为 102 个接口写死 102 套 Codable。
struct APIClient {
    static let baseURL = URL(string: "https://deeptend.ldityun.com")!

    enum Failure: LocalizedError {
        case transport(String)
        case http(Int, String)
        case payload(String)

        var errorDescription: String? {
            switch self {
            case .transport(let text): return "网络不可用：\(text)"
            case .http(let code, let text):
                // 2026-12-15（第 118 轮）：对齐 Android `prettyError`，
                // 避免把「HTTP 401」这类技术文本直接显示给用户。
                if code == 401 || code == 403 {
                    return "登录状态已失效，请重新登录"
                }
                if (500...599).contains(code) {
                    return "服务暂时不可用（\(code)），请稍后重试"
                }
                let cleaned = APIClient.clean(text)
                if cleaned.count > 120 {
                    return "连接服务失败，请检查网络和服务地址"
                }
                if cleaned.isEmpty {
                    return "服务返回 \(code)，请稍后重试"
                }
                return "服务返回 \(code)：\(cleaned.prefix(120))"
            case .payload(let text): return text
            }
        }
    }

    /// 去掉 HTML 错误页标签，避免把 nginx 502 页面直接显示给用户。
    static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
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
        // 2026-12-14：demo 模式下未命中假数据的分支会真的发网络请求（CI 里必然失败），
        // 表现为「页面能渲染但全是空态/0」。打日志方便在 ci-shots/app.log 里定位。
        if DemoMode.isEnabled {
            print("[DemoMode] 未覆盖的请求，将回退真实网络: \(path)")
        }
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

    /// 老人外出定位设置/记录。
    static func locationSetting(memberId: String, token: String?, language: String) async throws -> [String: Any] {
        dict(try await payload("/api/v1/locations/members/\(memberId)/setting",
                               token: token, language: language))
    }

    static func saveLocationSetting(memberId: String, body: [String: Any],
                                    token: String?, language: String) async throws -> [String: Any] {
        dict(try await payload("/api/v1/locations/members/\(memberId)/setting",
                               method: "PUT", body: body, token: token, language: language))
    }

    static func postLocationRecord(memberId: String, body: [String: Any],
                                   token: String?, language: String) async throws {
        _ = try await payload("/api/v1/locations/members/\(memberId)/records",
                              method: "POST", body: body, token: token, language: language)
    }

    /// 上传声音样本（仅保存样本，后端不做未授权的声纹复刻）。
    static func uploadVoiceSample(
        sampleBase64: String,
        fileName: String,
        token: String?,
        language: String = "zh-CN"
    ) async throws -> [String: Any] {
        let payload = try await payload(
            "/api/v1/voice/robot/sample",
            method: "POST",
            body: ["sample_base64": sampleBase64, "filename": fileName],
            token: token,
            language: language
        )
        return dict(payload)
    }

    /// 上传体检/检查/健康文档（multipart，字段与 Android/Harmony 一致：file/doc_type/title）。
    static func uploadDocument(
        memberId: String,
        fileData: Data,
        fileName: String,
        docType: String,
        token: String?,
        language: String = "zh-CN"
    ) async throws -> Any {
        guard let url = URL(string: "/api/v1/records/members/\(memberId)/documents", relativeTo: baseURL)?.absoluteURL else {
            throw Failure.transport("非法上传路径")
        }
        let boundary = "Boundary-\(UUID().uuidString)"
        var body = Data()
        func append(_ text: String) {
            body.append(Data(text.utf8))
        }
        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"doc_type\"\r\n\r\n\(docType)\r\n")
        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"title\"\r\n\r\n\(fileName)\r\n")
        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"file\"; filename=\"\(fileName)\"\r\n")
        append("Content-Type: application/octet-stream\r\n\r\n")
        body.append(fileData)
        append("\r\n--\(boundary)--\r\n")

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue(language, forHTTPHeaderField: "Accept-Language")
        if let token, !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = body
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw Failure.transport("无响应") }
        guard (200..<300).contains(http.statusCode) else {
            throw Failure.http(http.statusCode, String(data: data, encoding: .utf8) ?? "")
        }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw Failure.payload("响应不是 JSON 对象")
        }
        if let payload = object["Data"] ?? object["data"], !(payload is NSNull) {
            return payload
        }
        throw Failure.payload((object["Message"] ?? object["message"]) as? String ?? "上传未返回数据")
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
