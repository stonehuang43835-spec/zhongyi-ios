import SwiftUI
import PhotosUI
import UIKit

/// 今日首检（iOS）：拍照/选图 → 提交 → 摘要与历史。
/// 注意：Windows 无 Xcode，本页为静态实现，需 macOS/CI 编译与真机验证。
struct FirstCheckView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var faceItem: PhotosPickerItem?
    @State private var tongueItem: PhotosPickerItem?
    @State private var faceImage: UIImage?
    @State private var tongueImage: UIImage?
    @State private var summary = ""
    @State private var history: [[String: Any]] = []
    @State private var busy = false
    @State private var toast: String?

    private var api: CareAPI { CareAPI(token: session.token ?? "", language: session.language) }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("DAILY FIRST CHECK").font(.system(size: 11, weight: .bold))
                            .tracking(1.2).foregroundStyle(Tokens.purple)
                        Text(L10n.t("firstcheck.title", session.language)).font(.system(size: 26, weight: .bold)).foregroundStyle(Tokens.ink)
                        Text(L10n.t("firstcheck.subtitle", session.language))
                            .font(.system(size: 13)).foregroundStyle(Tokens.sub)
                    }

                    // 2026-12-15：补 Android `FirstCheckActivity` 的引导说明
                    // （Android 用 TTS 播报同一句，iOS 用文字说明）。
                    Text("准备好了就点「开始首检」。小安会先帮您拍正面照，再拍舌照，每张中间都会倒计时。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)

                    card {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                PhotosPicker(selection: $faceItem, matching: .images) {
                                    Text(faceImage == nil ? L10n.t("firstcheck.take.face", session.language) : L10n.t("firstcheck.take.face", session.language))
                                        .font(.system(size: 12))
                                }
                                .buttonStyle(.bordered)
                                PhotosPicker(selection: $tongueItem, matching: .images) {
                                    Text(tongueImage == nil ? L10n.t("firstcheck.take.tongue", session.language) : L10n.t("firstcheck.take.tongue", session.language))
                                        .font(.system(size: 12))
                                }
                                .buttonStyle(.bordered)
                            }
                            HStack(spacing: 8) {
                                if let faceImage {
                                    Image(uiImage: faceImage).resizable().scaledToFill()
                                        .frame(width: 88, height: 88).clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                                if let tongueImage {
                                    Image(uiImage: tongueImage).resizable().scaledToFill()
                                        .frame(width: 88, height: 88).clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                            }
                            Button(busy ? L10n.t("firstcheck.analyzing", session.language) : L10n.t("firstcheck.submit", session.language)) { Task { await submit() } }
                                .buttonStyle(.borderedProminent)
                                .tint(Tokens.purple)
                                .font(.system(size: 12))
                                .disabled(busy || faceImage == nil || tongueImage == nil)

                            // 2026-12-15：补 Android 的后台分析提示与缺图提示
                            if busy {
                                Text("首检正在后台分析，可以离开此页面，回来即可查看结果。")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.purpleDeep)
                                    .fixedSize(horizontal: false, vertical: true)
                            } else if faceImage == nil || tongueImage == nil {
                                Text("请先拍好正面照和舌照，两张都齐才能提交分析。")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    if !summary.isEmpty {
                        card {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(L10n.t("firstcheck.result", session.language)).font(.system(size: 15, weight: .semibold))
                                Text(summary).font(.system(size: 12))
                            }
                        }
                    }

                    card {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L10n.t("firstcheck.history", session.language)).font(.system(size: 15, weight: .semibold))
                            if history.isEmpty {
                                Text(L10n.t("firstcheck.none", session.language)).font(.system(size: 12)).foregroundStyle(Tokens.sub)
                            } else {
                                ForEach(Array(history.prefix(7).enumerated()), id: \.offset) { pair in
                                    let item = pair.element
                                    Text("\(item["check_date"] as? String ?? "") · \((item["summary"] as? String ?? "").split(separator: "\n").first.map(String.init) ?? "")")
                                        .font(.system(size: 11)).foregroundStyle(Tokens.sub)
                                }
                            }
                        }
                    }

                    if let toast { Banner(text: toast) }
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle(L10n.t("firstcheck.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadHistory()
        }
        .onChange(of: faceItem) { item in
            Task { await loadImage(item, tongue: false) }
        }
        .onChange(of: tongueItem) { item in
            Task { await loadImage(item, tongue: true) }
        }
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Tokens.card)
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func loadImage(_ item: PhotosPickerItem?, tongue: Bool) async {
        guard let item else { return }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else {
            toast = "读取照片失败"
            return
        }
        let resized = resize(image, maxSize: 1024)
        if tongue {
            tongueImage = resized
        } else {
            faceImage = resized
        }
    }

    private func resize(_ image: UIImage, maxSize: CGFloat) -> UIImage {
        let larger = max(image.size.width, image.size.height)
        guard larger > maxSize else { return image }
        let scale = maxSize / larger
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        return UIGraphicsImageRenderer(size: size).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    private func submit() async {
        guard let faceImage, let tongueImage,
              let faceData = faceImage.jpegData(compressionQuality: 0.85),
              let tongueData = tongueImage.jpegData(compressionQuality: 0.85) else {
            toast = "请先选择正面照和舌照"
            return
        }
        busy = true
        defer { busy = false }
        do {
            let data = try await api.firstCheck(
                faceBase64: faceData.base64EncodedString(),
                tongueBase64: tongueData.base64EncodedString())
            summary = data["summary"] as? String ?? ""
            toast = "首检完成"
            await loadHistory()
        } catch {
            toast = "分析失败：\(error.localizedDescription)"
        }
    }

    private func loadHistory() async {
        do {
            history = try await api.firstCheckHistory()
        } catch {
            history = []
        }
    }
}
