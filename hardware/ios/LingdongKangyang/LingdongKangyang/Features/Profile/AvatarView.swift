import PhotosUI
import SwiftUI

struct AvatarView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var pickerItem: PhotosPickerItem?
    @State private var uploading = false
    @State private var errorText: String?
    @State private var message: String?
    @State private var preview: UIImage?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HeroCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("头像")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Tokens.ink)
                        HStack {
                            if let preview {
                                Image(uiImage: preview)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 84, height: 84)
                                    .clipShape(Circle())
                            } else {
                                IconCircle(systemName: "person.fill", tint: Tokens.purple, size: 84)
                            }
                            Spacer()
                        }
                        PhotosPicker(selection: $pickerItem, matching: .images) {
                            Text(uploading ? "上传中…" : "选择新头像")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(uploading ? Tokens.sub : Tokens.purple)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .disabled(uploading)
                        if let message { Banner(text: message, tone: Tokens.green) }
                        if let errorText { Banner(text: errorText) }
                    }
                }
                Text("头像会同步到家庭共享视图；仅本人可更换。")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                Spacer()
            }
            .padding(16)
        }
        .navigationTitle("头像")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: pickerItem) { item in
            guard let item else { return }
            Task { await upload(item) }
        }
    }

    @MainActor
    private func upload(_ item: PhotosPickerItem) async {
        guard let token = session.token, let memberId = session.memberId, !memberId.isEmpty else {
            errorText = "登录状态失效"
            return
        }
        uploading = true
        defer { uploading = false }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                errorText = "读取图片失败"
                return
            }
            preview = UIImage(data: data)
            let boundary = "Boundary-\(UUID().uuidString)"
            var body = Data()
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"file\"; filename=\"avatar.jpg\"\r\n".data(using: .utf8)!)
            body.append("Content-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
            body.append(data)
            body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)

            var request = URLRequest(url: URL(string: "/api/v1/records/members/\(memberId)/avatar", relativeTo: APIClient.baseURL)!.absoluteURL)
            request.httpMethod = "POST"
            request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue(session.language, forHTTPHeaderField: "Accept-Language")
            request.httpBody = body

            let (responseData, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                let code = (response as? HTTPURLResponse)?.statusCode ?? -1
                throw APIClient.Failure.http(code, String(data: responseData, encoding: .utf8) ?? "")
            }
            message = "头像已更新"
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
