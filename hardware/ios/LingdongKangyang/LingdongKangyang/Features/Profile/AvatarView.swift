import PhotosUI
import SwiftUI
import UIKit

/// 对照 Android `AvatarActivity`：拍照/相册选择 → 旋转 → 居中方形裁剪 → 上传。
struct AvatarView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var uploading = false
    @State private var errorText: String?
    @State private var message: String?
    @State private var original: UIImage?
    @State private var rotation: Int = 0

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    previewCard
                    actionCard
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                    Text("头像会同步到家庭共享视图；仅本人可更换。上传前会自动做居中方形裁剪。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("头像")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: pickerItem) { item in
            guard let item else { return }
            Task { await loadPickedImage(item) }
        }
        .sheet(isPresented: $showCamera) {
            CameraPicker { image in
                original = image
                rotation = 0
                message = "已拍照，可旋转后上传"
            }
            .ignoresSafeArea()
        }
    }

    private var previewCard: some View {
        HeroCard {
            VStack(spacing: 12) {
                Group {
                    if let displayImage {
                        Image(uiImage: displayImage)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Image(systemName: "person.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(Tokens.purple)
                    }
                }
                .frame(width: 120, height: 120)
                .background(Tokens.purpleSoft.opacity(0.4))
                .clipShape(Circle())
                Text(displayImage == nil ? "还没有上传头像" : "预览（\(rotation)°）")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var actionCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "更换头像")
                HStack(spacing: 10) {
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        pickLabel("选择照片")
                    }
                    .buttonStyle(.plain)
                    Button {
                        showCamera = true
                    } label: {
                        pickLabel("拍照")
                    }
                    .buttonStyle(.plain)
                    Button {
                        rotation = (rotation + 90) % 360
                    } label: {
                        pickLabel("旋转 90°")
                    }
                    .buttonStyle(.plain)
                }
                .disabled(uploading)
                GhostButton(title: uploading ? "上传中…" : "保存为头像", icon: "square.and.arrow.up") {
                    Task { await upload() }
                }
            }
        }
    }

    private func pickLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Tokens.purple)
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(Tokens.purpleSoft.opacity(0.45))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// 旋转后的居中方形裁剪结果（上传与预览共用）。
    private var displayImage: UIImage? {
        guard let original else { return nil }
        return squareCropped(rotated(original, degrees: rotation))
    }

    private func rotated(_ image: UIImage, degrees: Int) -> UIImage {
        guard degrees % 360 != 0 else { return image }
        let radians = CGFloat(degrees) * .pi / 180
        let width = image.size.width
        let height = image.size.height
        let newSize = CGSize(width: abs(width * cos(radians)) + abs(height * sin(radians)),
                             height: abs(height * cos(radians)) + abs(width * sin(radians)))
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            let context = UIGraphicsGetCurrentContext()
            context?.translateBy(x: newSize.width / 2, y: newSize.height / 2)
            context?.rotate(by: radians)
            image.draw(in: CGRect(x: -width / 2, y: -height / 2, width: width, height: height))
        }
    }

    private func squareCropped(_ image: UIImage) -> UIImage {
        let side = min(image.size.width, image.size.height)
        let origin = CGPoint(x: (image.size.width - side) / 2, y: (image.size.height - side) / 2)
        guard let cg = image.cgImage?.cropping(to: CGRect(origin: origin, size: CGSize(width: side, height: side))) else {
            return image
        }
        let cropped = UIImage(cgImage: cg, scale: image.scale, orientation: image.imageOrientation)
        return resized(cropped, maxSide: 512)
    }

    private func resized(_ image: UIImage, maxSide: CGFloat) -> UIImage {
        let side = max(image.size.width, image.size.height)
        guard side > maxSide else { return image }
        let ratio = maxSide / side
        let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    }

    @MainActor
    private func loadPickedImage(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                errorText = "读取图片失败"
                return
            }
            original = image
            rotation = 0
            message = "已选择照片，可旋转后上传"
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func upload() async {
        guard let token = session.token, let memberId = session.memberId, !memberId.isEmpty else {
            errorText = "登录状态失效"
            return
        }
        guard let image = displayImage, let data = image.jpegData(compressionQuality: 0.9) else {
            errorText = "请先选择照片或拍照"
            return
        }
        uploading = true
        defer { uploading = false }
        do {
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

/// 相机拍照包装（模拟器无相机时按钮点击会走不可用分支）。
struct CameraPicker: UIViewControllerRepresentable {
    var onPicked: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onPicked: onPicked, dismiss: { dismiss() })
    }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onPicked: (UIImage) -> Void
        let dismiss: () -> Void

        init(onPicked: @escaping (UIImage) -> Void, dismiss: @escaping () -> Void) {
            self.onPicked = onPicked
            self.dismiss = dismiss
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { onPicked(image) }
            dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            dismiss()
        }
    }
}
