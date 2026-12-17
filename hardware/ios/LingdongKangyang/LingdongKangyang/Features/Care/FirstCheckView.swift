import SwiftUI
import PhotosUI
import UIKit

/// 面检和舌检（iOS）：拍照/选图 → 提交 → 摘要与历史。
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
                        Text(FirstCheckCopy.eyebrow).font(.system(size: 11, weight: .bold))
                            .tracking(1.2).foregroundStyle(Tokens.purple)
                        Text(L10n.t("firstcheck.title", session.language)).font(.system(size: 26, weight: .bold)).foregroundStyle(Tokens.ink)
                        Text(L10n.t("firstcheck.subtitle", session.language))
                            .font(.system(size: 13)).foregroundStyle(Tokens.sub)
                    }

                    // 2026-12-15：补 Android `FirstCheckActivity` 的引导说明
                    // （Android 用 TTS 播报同一句，iOS 用文字说明）。
                    Text("准备好了就点「开始面检和舌检」。小安会先帮您拍正面照，再拍舌照，每张中间都会倒计时。")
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
                                Text(FirstCheckCopy.analysisStartedAlt)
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
                                    // 2026-12-15（第 114 轮）：对齐 Android 的 images.face / images.tongue
                                    historyPhotos(item)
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
            toast = FirstCheckCopy.photoLoadFailed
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
            toast = "请先拍好正面照和舌照，两张都齐才能提交分析。"
            return
        }
        busy = true
        defer { busy = false }
        do {
            let data = try await api.firstCheck(
                faceBase64: faceData.base64EncodedString(),
                tongueBase64: tongueData.base64EncodedString())
            summary = data["summary"] as? String ?? ""
            toast = FirstCheckCopy.analysisDone
            await loadHistory()
        } catch {
            toast = FirstCheckCopy.analyzeFailedPrefix + error.localizedDescription
        }
    }

    /// 历史条目的正面照 / 舌照（对齐 Android `images` 字段）。
    @ViewBuilder
    private func historyPhotos(_ item: [String: Any]) -> some View {
        let images = item["images"] as? [String: Any] ?? [:]
        let face = images.str("face") ?? ""
        let tongue = images.str("tongue") ?? ""
        if face.isEmpty && tongue.isEmpty {
            Text(FirstCheckCopy.recordNoPhoto)
                .font(.system(size: 10))
                .foregroundStyle(Tokens.muted)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            HStack(spacing: 8) {
                if !face.isEmpty {
                    VStack(spacing: 2) {
                        AuthedImage(urlString: face, token: session.token)
                            .frame(width: 64, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Text("正面照").font(.system(size: 9)).foregroundStyle(Tokens.sub)
                    }
                }
                if !tongue.isEmpty {
                    VStack(spacing: 2) {
                        AuthedImage(urlString: tongue, token: session.token)
                            .frame(width: 64, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Text("舌照").font(.system(size: 9)).foregroundStyle(Tokens.sub)
                    }
                }
                Spacer(minLength: 0)
            }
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

// MARK: - 面检和舌检文案（逐字对齐 Android `FirstCheckActivity`）

enum FirstCheckCopy {
    static let eyebrow = "DAILY FIRST CHECK"
    static let retake = "重拍"
    static let nextStep = "下一步"
    static let restart = "重新开始"
    static let backToday = "回到今日"
    static let back = "返回"

    // 相机/权限
    static let noCameraPermission = "没有相机权限，无法做面检和舌检。请到系统设置里允许相机。"
    static let cameraOpenFailed = "相机打开失败，请检查相机权限或关闭其它占用相机的应用。"
    static let cameraPreparing = "正在准备相机，请稍等…"
    static let cameraReady = "相机已就绪，正在准备…"
    static let cameraNotReady = "相机未就绪，请点“重新开始”。"

    // 拍摄引导
    static let faceGuide = "请站好，正对镜头，保持不动。五秒后拍照。"
    static let faceTaken = "正面照已拍好。请看一下是否正位；确认点“下一步”，不满意点“重拍”。"
    static let tongueTaken = "舌照已拍好。请确认；点“提交”开始分析，不满意点“重拍”。"
    static let tongueTakenAlt = "舌照已拍好。请点提交开始分析，或者点重拍。"

    // 上传/分析
    static let uploading = "正在上传照片"
    static let analyzingWithArchive = "正在结合健康档案"
    static let analysisStarted = "面检和舌检分析已开始。您可以离开这个页面，回来就能看到结果。"
    static let analysisStartedAlt = "面检和舌检分析已开始，可以离开此页面，回来即可查看结果。"
    static let analysisDone = "分析完成 100%"
    static let bgStartFailed = "后台分析启动失败，请重试"

    // 失败提示
    static let captureFailed = "拍照失败："
    static let captureFailedRetry = "拍照失败，请点“重新开始”再试一次。"
    static let photoSaveFailed = "照片保存失败，请重新拍照"
    static let photoNotSaved = "本次面检和舌检照片未能保存，可点“重新开始”再试一次。"
    static let noResult = "面检和舌检没有返回结果，请稍后再试。"
    static let analyzeFailed = "面检和舌检分析失败，请稍后重试"
    static let analyzeFailedPrefix = "面检和舌检分析失败："

    // 历史/结果
    static let noConclusion = "（无结论）"
    static let recordNoPhoto = "这条记录没有保存照片（旧记录或照片已清理）。"
    static let photoLoadFailed = "照片加载失败或已被清理，可重拍一次保留新照片。"
}
