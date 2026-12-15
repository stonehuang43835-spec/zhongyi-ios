import SwiftUI

#if canImport(VeepooBleSDK)
import VeepooBleSDK

/// 单导联 ECG 单次测量：对齐 Android `EcgMeasureActivity`。
/// 结果仅作参考，不构成诊断；设备未连接时明确提示。
struct EcgMeasureView: View {
    @State private var stateText = "准备测量"
    @State private var progress: Double = 0
    @State private var heartRate: Int?
    @State private var hrv: Int?
    @State private var qt: Int?
    @State private var measuring = false
    @State private var finished = false
    @State private var errorText: String?
    /// 采集到的波形采样（对齐 Android `EcgMeasureActivity` 的波形绘制 + 导出 PNG 分享）。
    /// 2026-12-15：Android 会把波形渲染成 bitmap、写成 PNG 再走系统分享；
    /// 此前 iOS 只有数值（心率/HRV/QT），既没有波形也没有分享，属功能缺口。
    @State private var samples: [CGFloat] = []
    /// 渲染好的分享图（在 `finish()` 时生成一次，避免 body 每次重渲染都重新渲染图片）。
    @State private var reportImage: UIImage?
    // 2026-12-15：补 AI 解读 —— 对齐 Android `EcgMeasureActivity` 的
    // `POST /api/v1/device-interpret`（提交本地分析结果，取 `interpretation`）。
    // iOS 原来**完全没有**这个能力，只有本地数值。
    @State private var aiInterpretation = ""
    @State private var aiLoading = false
    @State private var aiIsFallback = false

    private var connected: Bool {
        WearableAutoSync.shared.service.isConnected
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "ECG SINGLE LEAD", title: "测一次心电图",
                               subtitle: "单导联 ECG 需要形成回路：先把戒指戴在一只手指上，再用另一只手的食指指腹轻触设备电极。")
                    HeroCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(connected ? stateText : "设备未连接，请先到「智能穿戴设备」连接")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Tokens.ink)
                            if measuring || progress > 0 {
                                ProgressView(value: progress)
                                    .tint(Tokens.purple)
                                Text("进度 \(Int(progress * 100))%")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                            }
                            if let heartRate {
                                Text("心率 \(heartRate) bpm" + (hrv.map { " · HRV \($0) ms" } ?? "") + (qt.map { " · QT \($0) ms" } ?? ""))
                                    .font(.system(size: 13))
                                    .foregroundStyle(Tokens.purpleDeep)
                            }
                            if let errorText { Banner(text: errorText) }
                            Button {
                                measuring ? stop() : start()
                            } label: {
                                Text(measuring ? "停止测量" : (finished ? "重新测量" : "开始测量"))
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 46)
                                    .background(connected ? Tokens.purple : Tokens.muted)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(!connected)
                            // 2026-12-15：对齐 Android「分享心电图报告」。
                            // Android 把波形画成 bitmap → 写 PNG → ACTION_SEND 系统分享；
                            // iOS 对应 ImageRenderer 渲染 SwiftUI 波形 → ShareLink。
                            if finished, let report = reportImage {
                                ShareLink(
                                    item: Image(uiImage: report),
                                    preview: SharePreview("单导联心电图报告",
                                                           image: Image(uiImage: report))
                                ) {
                                    Label("分享心电图报告", systemImage: "square.and.arrow.up")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(Tokens.purpleDeep)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 46)
                                        .background(Tokens.lavender)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    // 2026-12-15：AI 深度解读（对齐 Android `device-interpret`）
                    if finished {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                SectionTitle(title: "AI 深度解读（非诊断）")
                                if aiLoading {
                                    LoadingBar()
                                } else if aiInterpretation.isEmpty {
                                    Text("当前没有可用于解读的心电结果")
                                        .font(.system(size: 12))
                                        .foregroundStyle(Tokens.sub)
                                } else {
                                    Text((aiIsFallback ? "（本地参考）" : "") + aiInterpretation)
                                        .font(.system(size: 12))
                                        .foregroundStyle(Tokens.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Button {
                                    Task { await requestAiInterpretation() }
                                } label: {
                                    Text(aiLoading ? "生成中…"
                                                   : (aiInterpretation.isEmpty
                                                      ? "生成 AI 解读" : "重新生成 AI 解读"))
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(Tokens.purpleDeep)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 40)
                                        .background(Tokens.lavender)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                .disabled(aiLoading)
                                Text("AI 解读基于设备本地分析结果生成，仅供参考，不构成诊断。")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    // 波形卡（对齐 Android 的 ECG 波形绘制）
                    if !samples.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                SectionTitle(title: "波形")
                                EcgWaveform(samples: samples)
                                    .frame(height: 120)
                                Text("单导联参考波形，不能替代医院十二导联心电图。")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.muted)
                            }
                        }
                    }
                    HeroCard {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionTitle(title: "测量须知")
                            Text("· 手部保持稳定，不要说话或移动；\n· 测量约 30–60 秒，导联脱落会提示；\n· ECG 为单导联参考，不能替代医院十二导联心电图；\n· 如有胸闷、胸痛、心悸等不适，请立即就医。")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
        }
        .navigationTitle("测一次心电图")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { if measuring { stop() } }
    }

    /// 提交本地 ECG 分析结果给 AI 解读（对齐 Android `POST /api/v1/device-interpret`）。
    ///
    /// Android 的 payload 字段：kind / hr / hrv / qt / qrs / pwv / st / codes /
    /// local_analysis / measured_at / lang。返回 `interpretation` 与 `fallback`。
    @MainActor
    private func requestAiInterpretation() async {
        aiLoading = true
        defer { aiLoading = false }

        var payload: [String: Any] = ["kind": "ecg"]
        if let hr = heartRate { payload["hr"] = hr }
        if let hrv = hrv { payload["hrv"] = hrv }
        if let qt = qt { payload["qt"] = qt }
        // 本地分析文本（Android 把本地结论一起提交，供 AI 参考）
        var localLines: [String] = []
        if let hr = heartRate { localLines.append("心率 \(hr) bpm") }
        if let hrv = hrv { localLines.append("HRV \(hrv) ms") }
        if let qt = qt { localLines.append("QT \(qt) ms") }
        if !localLines.isEmpty { payload["local_analysis"] = localLines.joined(separator: "；") }
        payload["lang"] = SessionStore.shared.language

        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/device-interpret",
                method: "POST", body: payload,
                token: SessionStore.shared.token,
                language: SessionStore.shared.language))
            let text = data.str("interpretation") ?? ""
            aiIsFallback = data.flag("fallback")
            aiInterpretation = text.isEmpty
                ? "AI 解读暂不可用，请以上方本地分析为参考。"
                : text
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func start() {
        guard connected,
              let peripheral = VPPeripheralBaseManage.shareVPPeripheralManager() as? VPPeripheralBaseManage else {
            errorText = "设备未连接"
            return
        }
        measuring = true
        finished = false
        progress = 0
        heartRate = nil
        hrv = nil
        qt = nil
        samples = []
        errorText = nil
        stateText = "采集中…"
        peripheral.veepooSDKTestECGStart(true) { state, value, model in
            DispatchQueue.main.async {
                progress = min(max(Double(value) / 100.0, 0), 1)
                switch state.rawValue {
                case 0:
                    stateText = "开始采集…"
                case 1:
                    stateText = "采集中，保持手指接触"
                    // 采样：Android 用 origin 波形，iOS 先取 SDK 回传的实时心率序列近似。
                    // 只做一次类型转换，避免重复 `as?` 造成类型推断负担。
                    if let last = model?.hearts.last as? NSNumber {
                        heartRate = last.intValue
                        appendSample(CGFloat(truncating: last))
                    }
                case 2:
                    stateText = "导联脱落，请重新贴合电极"
                case 3:
                    stateText = "设备忙，请稍后再试"
                    measuring = false
                case 4, 6:
                    finish(model)
                case 5:
                    stateText = "测量失败，请重试"
                    measuring = false
                case 7:
                    stateText = "设备不支持 ECG"
                    measuring = false
                default:
                    break
                }
            }
        }
    }

    private func finish(_ model: VPECGTestDataModel?) {
        measuring = false
        finished = true
        progress = 1
        stateText = "测量完成"
        if let model {
            if let hr = Int(model.aveHeart) { heartRate = hr }
            if let value = Int(model.aveHrv) { hrv = value }
            if let value = Int(model.aveQT) { qt = value }
        }
        // 测量完成后渲染一次分享图（对齐 Android 导出 PNG 报告的时机）
        if !samples.isEmpty {
            reportImage = ecgReportImage()
        }
    }

    /// 追加一个采样点（上限 600，够画一屏波形）。
    private func appendSample(_ v: CGFloat) {
        samples.append(v)
        if samples.count > 600 { samples.removeFirst(samples.count - 600) }
    }

    /// 把波形 + 数值渲染成可分享的图片（对齐 Android 导出 PNG 报告）。
    @MainActor
    private func ecgReportImage() -> UIImage? {
        let card = VStack(alignment: .leading, spacing: 10) {
            Text("单导联心电图报告")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Tokens.ink)
            EcgWaveform(samples: samples)
                .frame(height: 140)
            Text(metricLine)
                .font(.system(size: 12))
                .foregroundStyle(Tokens.purpleDeep)
            Text("测量时间 " + Self.stamp.string(from: Date()))
                .font(.system(size: 10))
                .foregroundStyle(Tokens.muted)
            Text("本报告为可穿戴设备单导联参考，不能替代医院十二导联心电图；"
                 + "如有胸闷、胸痛、心悸等不适，请立即就医。")
                .font(.system(size: 9))
                .foregroundStyle(Tokens.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(width: 420)
        .background(Tokens.card)

        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        return renderer.uiImage
    }

    private var metricLine: String {
        var parts: [String] = []
        if let heartRate { parts.append("心率 \(heartRate) bpm") }
        if let hrv { parts.append("HRV \(hrv) ms") }
        if let qt { parts.append("QT \(qt) ms") }
        return parts.isEmpty ? "无有效数值" : parts.joined(separator: " · ")
    }

    private static let stamp: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    private func stop() {
        measuring = false
        (VPPeripheralBaseManage.shareVPPeripheralManager() as? VPPeripheralBaseManage)?.veepooSDKTestECGStart(false) { _, _, _ in }
        stateText = "已停止"
    }
}
#else
struct EcgMeasureView: View {
    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            EmptyState(icon: "waveform.path.ecg", title: "当前构建不支持 ECG",
                       message: "需要 Veepoo SDK 真机框架。")
        }
        .navigationTitle("测一次心电图")
    }
}
#endif

/// 单导联 ECG 波形绘制（对齐 Android `EcgMeasureActivity` 的波形画布）。
///
/// <p>用 `Canvas` 直接描线，不依赖第三方图表库 ——
/// 波形是密集折线，用 Path 比逐点 View 高效得多。</p>
struct EcgWaveform: View {
    let samples: [CGFloat]

    var body: some View {
        Canvas { context, size in
            guard samples.count > 1 else { return }
            let lo = samples.min() ?? 0
            let hi = samples.max() ?? 1
            let span = max(hi - lo, 1)
            let stepX = size.width / CGFloat(samples.count - 1)

            var path = Path()
            for (i, v) in samples.enumerated() {
                let x = CGFloat(i) * stepX
                // 归一化并留 8% 上下边距
                let norm = (v - lo) / span
                let y = size.height * (0.92 - norm * 0.84)
                if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            context.stroke(path, with: .color(Tokens.purple), lineWidth: 1.6)

            // 基线参考
            var base = Path()
            base.move(to: CGPoint(x: 0, y: size.height * 0.92))
            base.addLine(to: CGPoint(x: size.width, y: size.height * 0.92))
            context.stroke(base, with: .color(Tokens.border), lineWidth: 1)
        }
        .background(Tokens.tileFill)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
