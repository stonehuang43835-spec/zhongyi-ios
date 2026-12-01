import Foundation

/// 后端统一响应信封：`Code/Message/Data`（兼容小写），见 docs/voice-realtime-protocol.md。
struct APIEnvelope<T: Decodable>: Decodable {
    let code: Int?
    let message: String?
    let data: T?

    private enum CodingKeys: String, CodingKey {
        case upperCode = "Code", upperMessage = "Message", upperData = "Data"
        case lowerCode = "code", lowerMessage = "message", lowerData = "data"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        code = try container.decodeIfPresent(Int.self, forKey: .upperCode)
            ?? container.decodeIfPresent(Int.self, forKey: .lowerCode)
        message = try container.decodeIfPresent(String.self, forKey: .upperMessage)
            ?? container.decodeIfPresent(String.self, forKey: .lowerMessage)
        data = try container.decodeIfPresent(T.self, forKey: .upperData)
            ?? container.decodeIfPresent(T.self, forKey: .lowerData)
    }
}

enum APIError: LocalizedError {
    case transport(String)
    case http(Int, String)
    case envelope(String)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .transport(let text): return "网络不可用：\(text)"
        case .http(let code, let text): return "服务返回 \(code)：\(text.prefix(120))"
        case .envelope(let text): return text
        case .decoding(let text): return "数据格式异常：\(text.prefix(80))"
        }
    }
}

/// 与 Android/Harmony/Web 共用的后端入口，不新增 iOS 专属接口。
struct APIClient {
    static let baseURL = URL(string: "https://tend.ldityun.com")!

    static func request(
        _ path: String,
        method: String = "GET",
        body: [String: Any]? = nil,
        token: String? = nil,
        language: String = "zh-CN"
    ) async throws -> Data {
        guard let url = URL(string: path, relativeTo: baseURL)?.absoluteURL else {
            throw APIError.transport("非法路径 \(path)")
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
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.transport("无响应") }
        guard (200..<300).contains(http.statusCode) else {
            throw APIError.http(http.statusCode, String(data: data, encoding: .utf8) ?? "")
        }
        return data
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            let envelope = try JSONDecoder().decode(APIEnvelope<T>.self, from: data)
            guard let value = envelope.data else {
                throw APIError.envelope(envelope.message ?? "服务未返回数据")
            }
            return value
        } catch let error as APIError {
            throw error
        } catch {
            throw APIError.decoding(error.localizedDescription)
        }
    }
}

// MARK: - 本骨架用到的契约（字段与 Harmony Api.ets 一致）

struct LoginResponse: Decodable {
    let access_token: String
    let refresh_token: String?
    let user_id: String?
}

struct OnboardingStatus: Decodable {
    let member_id: String?
    let family_id: String?
    let family_name: String?
    let completed: Bool?
}
