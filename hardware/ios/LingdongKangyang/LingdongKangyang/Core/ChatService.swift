import Foundation

enum ChatEvent {
    case sentence(String)
    case done(full: String, conversationId: String?)
}

/// 与 Android `VoiceRobotClient.streamTurn` 同一契约：POST /api/v1/voice/turn/text-stream，逐句 SSE。
enum ChatService {
    static func stream(
        text: String,
        memberId: String,
        conversationId: String?,
        token: String,
        language: String,
        bpCalibration: BpCalibrationData? = nil
    ) -> AsyncThrowingStream<ChatEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    guard let url = URL(string: "/api/v1/voice/turn/text-stream", relativeTo: APIClient.baseURL)?.absoluteURL else {
                        throw APIClient.Failure.transport("非法路径")
                    }
                    var request = URLRequest(url: url)
                    request.httpMethod = "POST"
                    request.timeoutInterval = 180
                    request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
                    request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
                    request.setValue(language, forHTTPHeaderField: "Accept-Language")
                    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

                    var body: [String: Any] = ["text": text, "language": language]
                    if !memberId.isEmpty { body["member_id"] = memberId }
                    if let conversationId, !conversationId.isEmpty { body["conversation_id"] = conversationId }
                    if let bpCalibration {
                        body["bp_calibration"] = [
                            "sysOffset": bpCalibration.sysOffset,
                            "diaOffset": bpCalibration.diaOffset
                        ]
                    }
                    request.httpBody = try JSONSerialization.data(withJSONObject: body)

                    let (bytes, response) = try await URLSession.shared.bytes(for: request)
                    guard let http = response as? HTTPURLResponse else {
                        throw APIClient.Failure.transport("无响应")
                    }
                    guard http.statusCode == 200 else {
                        throw APIClient.Failure.http(http.statusCode, "对话服务暂不可用")
                    }
                    for try await line in bytes.lines {
                        let trimmed = line.trimmingCharacters(in: .whitespaces)
                        guard trimmed.hasPrefix("data:") else { continue }
                        let payload = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                        if payload == "[DONE]" { break }
                        guard let data = payload.data(using: .utf8),
                              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
                        let type = object["type"] as? String ?? ""
                        if type == "sentence", let sentence = object.str("text"), !sentence.isEmpty {
                            continuation.yield(.sentence(sentence))
                        } else if type == "done" {
                            continuation.yield(.done(
                                full: object.str("reply") ?? "",
                                conversationId: object.str("conversation_id")
                            ))
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
