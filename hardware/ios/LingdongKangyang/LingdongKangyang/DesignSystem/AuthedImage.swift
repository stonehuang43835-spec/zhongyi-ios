import SwiftUI
import UIKit

/// 带 Bearer Token 的远程图片视图（舌象/报告缩略图等）。
struct AuthedImage: View {
    let urlString: String
    let token: String?

    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if failed {
                ZStack {
                    Tokens.tileFill
                    Image(systemName: "photo")
                        .font(.system(size: 18))
                        .foregroundStyle(Tokens.sub)
                }
            } else {
                ZStack {
                    Tokens.tileFill
                    ProgressView().tint(Tokens.purple)
                }
            }
        }
        .task(id: urlString) { await load() }
    }

    private func load() async {
        guard let url = URL(string: urlString), !urlString.isEmpty else {
            failed = true
            return
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        if let token, !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            if let uiImage = UIImage(data: data) {
                await MainActor.run { self.image = uiImage }
            } else {
                await MainActor.run { self.failed = true }
            }
        } catch {
            await MainActor.run { self.failed = true }
        }
    }
}
