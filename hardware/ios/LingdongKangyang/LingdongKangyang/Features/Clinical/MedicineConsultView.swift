import SwiftUI
import PhotosUI
import UIKit

/// 用药咨询：对照 Android `MedicineConsultActivity`（POST /api/v1/voice/medicine）。
///
/// 2026-12-15（第 92 轮）：原实现只有纯文本咨询。
/// Android 支持「拍照 / 从相册选择」药盒或说明书，并把图片以
/// `image_base64` 提交，后端结合档案给出用途、注意事项与需问医生的问题。
/// 本轮补齐该能力与全部文案。
struct MedicineConsultView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var question = ""
    @State private var answer = ""
    @State private var statusText = ""
    @State private var loading = false
    @State private var errorText: String?

    // 图片（对齐 Android 的 imageBytes）
    @State private var pickerItem: PhotosPickerItem?
    @State private var imageData: Data?
    @State private var showCamera = false

    private var busyLabel: String { "正在识别药盒/说明书并核对档案…" }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(
                        eyebrow: "MEDICINE", title: "用药咨询",
                        subtitle: "拍下药盒正面、说明书剂量页，或直接输入药名和您的问题。")

                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("拍下药盒正面、说明书剂量页，或直接输入药名和您的问题。"
                                 + "我会结合您的档案和近期数据，说明常见用途、注意事项"
                                 + "和需要问医生/药师的问题；这是康养建议，不是处方。")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    // 图片区
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionTitle(title: "药盒 / 说明书")
                            HStack(spacing: 8) {
                                Button {
                                    showCamera = true
                                } label: {
                                    Text("拍照")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 38)
                                        .background(Tokens.purple)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)

                                PhotosPicker(selection: $pickerItem,
                                             matching: .images,
                                             photoLibrary: .shared()) {
                                    Text("从相册选择")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(Tokens.purpleDeep)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 38)
                                        .background(Tokens.lavender)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }

                            if imageData != nil {
                                Text("已选择图片，可补充问题后提交。")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.green)
                            }
                        }
                    }

                    // 问题
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionTitle(title: "想问的问题")
                            TextField("例如：这个药有什么用处？适合我现在的情况吗？"
                                      + "能和正在吃的药一起吃吗？",
                                      text: $question, axis: .vertical)
                                .textFieldStyle(.plain)
                                .font(.system(size: 13))
                                .padding(9)
                                .background(Tokens.lavender)
                                .clipShape(RoundedRectangle(cornerRadius: 10))

                            Button {
                                Task { await submit() }
                            } label: {
                                Text(loading ? busyLabel
                                             : "查看用药建议（非处方）")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 42)
                                    .background(Tokens.purple)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(loading)
                        }
                    }

                    if !statusText.isEmpty {
                        Text(statusText)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Tokens.purpleDeep)
                    }

                    if !answer.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                SectionTitle(title: "康养建议（非处方）")
                                Text(answer)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    if let errorText {
                        Banner(text: errorText)
                    }

                    Text("急症、严重过敏、黑便呕血、意识改变请立即就医或拨打120；"
                         + "用药调整以医生/药师意见为准。")
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
            }
        }
        .navigationTitle("用药咨询")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Text("返回")
                    .font(.system(size: 14))
                    .foregroundStyle(Tokens.purpleDeep)
                    .accessibilityLabel("返回")
            }
        }
        .sheet(isPresented: $showCamera) {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                CameraPicker { img in
                    imageData = img.jpegData(compressionQuality: 0.85)
                }
            } else {
                VStack(spacing: 10) {
                    Text("无法打开相机：当前设备不支持或在模拟器上运行。")
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.ink)
                        .multilineTextAlignment(.center)
                    Text("请改用「从相册选择」。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(24)
            }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                do {
                    guard let data = try await item.loadTransferable(type: Data.self) else {
                        errorText = "读取图片失败，请重新选择"
                        return
                    }
                    imageData = data
                } catch {
                    errorText = "读取图片失败：" + error.localizedDescription
                }
            }
        }
    }

    /// 提交（对齐 Android `submit()`）。
    private func submit() async {
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty || imageData != nil else {
            errorText = "请拍照/选图，或输入药名和问题"
            return
        }
        loading = true
        errorText = nil
        answer = ""
        statusText = busyLabel
        defer { loading = false }

        var body: [String: Any] = [
            "question": q.isEmpty ? "这个药适合我吗？" : q,
        ]
        if let mid = session.memberId, !mid.isEmpty {
            body["member_id"] = mid
        }
        if let data = imageData {
            body["image_base64"] = data.base64EncodedString()
        }

        do {
            let raw = try await APIClient.payload(
                "/api/v1/voice/medicine", method: "POST", body: body,
                token: session.token, language: session.language)
            let data = APIClient.dict(raw)
            let reply = data.str("reply") ?? ""
            statusText = "康养建议（非处方）"
            answer = reply.isEmpty ? "暂时没有生成建议，请稍后再试。" : reply
        } catch {
            statusText = ""
            errorText = "提交失败：" + error.localizedDescription
        }
    }
}
