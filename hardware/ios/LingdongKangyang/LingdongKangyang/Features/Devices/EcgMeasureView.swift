import SwiftUI

#if canImport(VeepooBleSDK) && !targetEnvironment(simulator)
import VeepooBleSDK

/// 单导联 ECG 单次测量：对齐 Android `EcgMeasureActivity`。
/// 结果仅作参考，不构成诊断；设备未连接时明确提示。
struct EcgMeasureView: View {
    @State private var stateText = "准备测量"
    /// 2026-12-15（第 96 轮）：同步到健康档案（对齐 Android syncButton）
    @State private var syncing = false
    @State private var syncMessage: String?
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
    /// 2026-12-15：SDK 返回的诊断字段（QRS/PWV/ST/四项风险/诊断码）。
    /// 由 `finish()` 从 `VPECGTestResultReportModle` 填充。
    @State private var sdkDiagnosis: [String: Any] = [:]


    /// 心率行的文本（2026-12-15 第 137 轮：拆出独立函数，
    /// 原来三层插值 + 嵌套 map 的单行表达式让类型检查器超时）。
    private func heartRateLine(_ hr: Int) -> String {
        var parts: [String] = ["心率 \(hr) bpm"]
        if let h = hrv { parts.append("HRV \(h) ms") }
        if let q = qt { parts.append("QT \(q) ms") }
        return parts.joined(separator: " · ")
    }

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
                                Text(heartRateLine(heartRate))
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

                // 2026-12-15（第 96 轮）：同步到健康档案（对齐 Android syncButton）
                if finished {
                    GhostButton(title: syncing ? EcgCopy.syncingLabel : EcgCopy.syncToArchive,
                                icon: "arrow.up.doc") {
                        Task { await syncToArchive() }
                    }
                    // 2026-12-15（第 138 轮）：.disabled 原先悬空在 `if finished` 之外，
                    // 报 "instance member 'disabled' cannot be used on type 'View'"。
                    // 移回它原本所属的按钮后面。
                    .disabled(!connected)
                    if let syncMessage {
                        Text(syncMessage)
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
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
                    // 2026-12-15：设备诊断输出（对齐 Android EcgMeasureActivity 的 sb 拼接）
                    if finished {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 8) {
                                SectionTitle(title: "设备诊断（非诊断结论）")
                                Text(diagnosisReport.summaryText)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Tokens.ink)

                                if let codes = diagnosisReport.codeText {
                                    Text("设备诊断码：" + codes)
                                        .font(.system(size: 12))
                                        .foregroundStyle(Tokens.ink)
                                    Text("（仅供医生参考，不代表诊断结论）")
                                        .font(.system(size: 10))
                                        .foregroundStyle(Tokens.muted)
                                } else {
                                    Text("设备未提供分类诊断（单导联结果仅作趋势参考）")
                                        .font(.system(size: 11))
                                        .foregroundStyle(Tokens.sub)
                                        .fixedSize(horizontal: false, vertical: true)
                                }

                                if let iv = diagnosisReport.intervalText {
                                    Text(iv)
                                        .font(.system(size: 11))
                                        .foregroundStyle(Tokens.sub)
                                }
                                if let risk = diagnosisReport.riskText {
                                    Text(risk)
                                        .font(.system(size: 11))
                                        .foregroundStyle(Tokens.hermes)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                if let analysis = diagnosisReport.heartRateAnalysis {
                                    Text("—— 分析 ——")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(Tokens.purpleDeep)
                                    Text("· " + analysis)
                                        .font(.system(size: 11))
                                        .foregroundStyle(Tokens.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                // 2026-12-15：HRV 三段分析（对齐 Android）
                                if let hrvLine = diagnosisReport.hrvAnalysis {
                                    Text("· " + hrvLine)
                                        .font(.system(size: 11))
                                        .foregroundStyle(Tokens.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Text(EcgCopy.reportFooter)
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.muted)
                                    .fixedSize(horizontal: false, vertical: true)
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
                                    Text(EcgCopy.noResult)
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

    /// 从当前测量状态组装诊断报告。
    ///
    /// <p>2026-12-15：已真正接入 SDK —— `finish()` 从
    /// `VPECGTestResutHandle.resultReport(with:)` 取 QRS/PWV/ST/四项风险，
    /// 从 `result(with:)` 取分类诊断码。缺失项仍按 Android 同口径隐藏。</p>
    private var diagnosisReport: EcgDiagnosisReport {
        var dict = sdkDiagnosis
        if let hr = heartRate { dict["hr"] = hr }
        if let h = hrv { dict["hrv"] = h }
        if let q = qt { dict["qt"] = q }
        return EcgDiagnosisReport(dict: dict)
    }

    /// 提交本地 ECG 分析结果给 AI 解读（对齐 Android `POST /api/v1/device-interpret`）。
    ///
    /// Android 的 payload 字段：kind / hr / hrv / qt / qrs / pwv / st / codes /
    /// local_analysis / measured_at / lang。返回 `interpretation` 与 `fallback`。

    @MainActor
    private func requestAiInterpretation() async {
        aiLoading = true
        defer { aiLoading = false }

        // 2026-12-15（第 108 轮）：Android 还发 metric_name（"静息节律记录"），
        // 后端用它归档指标名；iOS 原来缺这一项。
        var payload: [String: Any] = ["kind": "ecg",
                                      "metric_name": EcgCopy.restRhythmRecord]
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


    @MainActor
    /// 把本次 ECG 的心率/HRV 同步到当前成员健康档案（对齐 Android `uploadEcgToArchive`）。
    ///
    /// 复用 `WearableSyncService.shared.upload`（与 Android `RingSyncManager` 同一条上报链路）。
    private func syncToArchive() async {
        guard let hr = heartRate else {
            syncMessage = EcgCopy.nothingToSync
            return
        }
        guard let device = WearableAutoSync.shared.lastDevice else {
            syncMessage = "同步失败：未找到已连接设备"
            return
        }
        syncing = true
        syncMessage = nil
        defer { syncing = false }

        let now = Date()
        var metrics: [WearableMetric] = [
            WearableMetric(type: "heart_rate", value: Double(hr),
                           valueText: nil, unit: "bpm", startAt: now)
        ]
        if let h = hrv {
            metrics.append(WearableMetric(type: "hrv", value: Double(h),
                                          valueText: nil, unit: "ms", startAt: now))
        }
        let snapshot = WearableSnapshot(
            battery: nil, steps: nil, heartRate: hr, bloodPressure: nil, spo2: nil,
            sleepHours: nil, hrv: hrv.map(Double.init), stress: nil, temperature: nil,
            activeEnergy: nil, distance: nil, metrics: metrics, measuredAt: now)

        do {
            _ = try await WearableSyncService.shared.upload(snapshot: snapshot, device: device)
            syncMessage = EcgCopy.syncedOk
        } catch {
            syncMessage = EcgCopy.syncFailedPrefix + error.localizedDescription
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
                    // 逐字对齐 Android：「未检测到有效佩戴/接触：请戴好智能穿戴设备，
                    // 并用另一只手指轻触智能穿戴设备外侧形成单导联回路。」
                    stateText = "未检测到有效佩戴/接触：请戴好智能穿戴设备，"
                        + "并用另一只手指轻触智能穿戴设备外侧形成单导联回路。"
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
            // 2026-12-15（CI 修复）：SDK 的 `aveHeart/aveHrv/aveQT` 是
            // `NSString *` 且**没有 nullability 标注**，Swift 导入为
            // 隐式解包可选 `String!`。CI 报
            // `initializer for conditional binding must have Optional type,
            //  not 'VPECGTestResultReportModle'`（第 334 行）——
            // 说明在某些上下文里它被当成非可选。
            // 改为先转成 Any 再走 `APIClient.int`，不依赖可选性。
            if let hr = APIClient.int(model.aveHeart as Any) { heartRate = hr }
            if let value = APIClient.int(model.aveHrv as Any) { hrv = value }
            if let value = APIClient.int(model.aveQT as Any) { qt = value }
            // 2026-12-15：真正接入 SDK 诊断 —— Android 的 `VPDiagnosis` 在 iOS 侧
            // 对应 `VPECGTestResutHandle.resultReportWithModel:`（Swift 导入为
            // `resultReport(with:)`），返回 `VPECGTestResultReportModle`，
            // 含疾病/心肌炎/冠心病/动脉硬化四项风险与 QRS/PWV/ST 等间期。
            //
            // 注意：SDK 里 `resultWithModel:` / `resultWithPTTResultData:` /
            // `resultWithPTTModel:` 三者都导入为 `result(with:)`，靠参数类型重载区分。
            // 这里**显式标注参数类型**，避免重载解析歧义。
            let ecgModel: VPECGTestDataModel = model
            // 2026-12-15（CI 修复）：`resultReportWithModel:` 的头文件声明是
            // `+ (VPECGTestResultReportModle *)resultReportWithModel:`，
            // **没有 nullability 标注** → Swift 导入为**非可选**返回类型，
            // 不能用 `if let`。CI 报：
            //   `initializer for conditional binding must have Optional type,
            //    not 'VPECGTestResultReportModle'`
            // 改为直接赋值。
            let report = VPECGTestResutHandle.resultReport(with: ecgModel)
            var dict = sdkDiagnosis
            dict["qrs"] = Int(report.qrsTime ?? "") ?? 0
            dict["pwv"] = Int(report.pwvMeanVal ?? "") ?? 0
            // ST 是「乘 100 取整」的整数，还原成 mv
            if let stInt = Int(report.stMeanAmp ?? "") {
                dict["st"] = Double(stInt) / 100.0
            }
            dict["disease_risk"] = Int(report.diseaseRisk ?? "") ?? 0
            dict["myocarditis_risk"] = Int(report.myocarditisRisk ?? "") ?? 0
            dict["chd_risk"] = Int(report.chdRisk ?? "") ?? 0
            dict["angiosclerotic_risk"] = Int(report.angiosclerosisRisk ?? "") ?? 0
            sdkDiagnosis = dict
            // 分类诊断（32 种疾病风险等级）：resultWithModel: 返回逐个结果对象
            let results: [VPECGTestResultModle] =
                (VPECGTestResutHandle.result(with: ecgModel) as? [VPECGTestResultModle]) ?? []
            let codes = results.compactMap { $0.diseaseState != 0 ? Int($0.diseaseState) : nil }
            if !codes.isEmpty {
                var dict = sdkDiagnosis
                dict["codes"] = codes
                sdkDiagnosis = dict
            }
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

// MARK: - 设备诊断报告（对齐 Android EcgMeasureActivity 的 sb 拼接逻辑）

/// 单次 ECG 的完整设备诊断输出。
///
/// <p>**安全边界（与 Android 逐字一致）**：
/// 诊断码标注「仅供医生参考，不代表诊断结论」；
/// 无码时明确写「设备未提供分类诊断（单导联结果仅作趋势参考）」。</p>
struct EcgDiagnosisReport {
    var heartRate: Int
    var hrv: Int
    var respiratory: Int
    var qt: Int
    var qrs: Int
    var pwv: Int
    var st: Double
    /// 设备诊断码（`getDiagnosis8()`，0 表示无）
    var codes: [Int]
    /// 设备风险指数（0 表示未提供）
    var diseaseRisk: Int
    var myocarditisRisk: Int
    var chdRisk: Int
    var angioscleroticRisk: Int

    init(dict: [String: Any]) {
        heartRate = dict.integer("hr") ?? 0
        hrv = dict.integer("hrv") ?? 0
        respiratory = dict.integer("resp") ?? dict.integer("respiratory") ?? 0
        qt = dict.integer("qt") ?? 0
        qrs = dict.integer("qrs") ?? 0
        pwv = dict.integer("pwv") ?? 0
        st = dict.num("st") ?? 0
        codes = (dict["codes"] as? [Any] ?? []).compactMap {
            if let n = APIClient.int($0), n != 0 { return n }
            return nil
        }
        diseaseRisk = dict.integer("disease_risk") ?? 0
        myocarditisRisk = dict.integer("myocarditis_risk") ?? 0
        chdRisk = dict.integer("chd_risk") ?? 0
        angioscleroticRisk = dict.integer("angiosclerotic_risk") ?? 0
    }

    /// 诊断码文本（无码时返回 nil）。
    var codeText: String? {
        codes.isEmpty ? nil : codes.map(String.init).joined(separator: "、")
    }

    /// QT/QRS/PWV/ST 四联（任一有值才显示）。
    var intervalText: String? {
        var parts: [String] = []
        if qt > 0 { parts.append("QT \(qt) ms") }
        if qrs > 0 { parts.append("QRS \(qrs) ms") }
        if pwv > 0 { parts.append("PWV \(pwv)") }
        if st != 0 { parts.append("ST \(String(format: "%.2f", st))") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// 风险指数（全部为 0 时返回 nil）。
    var riskText: String? {
        if diseaseRisk <= 0 && myocarditisRisk <= 0
            && chdRisk <= 0 && angioscleroticRisk <= 0 {
            return nil
        }
        return "设备风险指数：疾病 \(diseaseRisk)"
            + " · 心肌炎 \(myocarditisRisk)"
            + " · 冠心病 \(chdRisk)"
            + " · 动脉硬化 \(angioscleroticRisk)"
    }

    /// 心率分析（Android 三段）。
    var heartRateAnalysis: String? {
        guard heartRate > 0 else { return nil }
        if heartRate < 60 {
            return "心率 \(heartRate) bpm：偏慢，若伴头晕/乏力建议复测并咨询医生。"
        }
        if heartRate > 100 {
            return "心率 \(heartRate) bpm：偏快，静息下持续偏快建议复测并评估。"
        }
        return "心率 \(heartRate) bpm：在成人静息常见范围（60–100 bpm）。"
    }

    /// HRV 三段分析（对齐 Android 的 HRV 解读）。
    var hrvAnalysis: String? {
        guard hrv > 0 else { return nil }
        if hrv < 20 {
            return "\(hrv) ms：偏低，常见于压力大、疲劳或睡眠不足，可结合近况观察。"
        }
        if hrv > 60 {
            return "\(hrv) ms：偏高，建议结合运动与休息状态复测。"
        }
        return "\(hrv) ms：中等水平，建议继续看个人趋势。"
    }

    /// 顶部三行摘要（心率/HRV/呼吸）。
    var summaryText: String {
        let hr = heartRate > 0 ? "\(heartRate) bpm" : "-- bpm"
        let h = hrv > 0 ? "\(hrv) ms" : "-- ms"
        let r = respiratory > 0 ? "\(respiratory) 次/分" : "--"
        return "心率 \(hr) · HRV \(h) · 呼吸 \(r)"
    }
}

// MARK: - ECG 文案（逐字对齐 Android `EcgMeasureActivity`）

enum EcgCopy {
    static let waitingDevice = "等待设备数据…"
    static let deviceIdle = "设备空闲"
    static let measureTimeout = "测量超时，请重试"
    static let wearCheckFailed = "佩戴检测未通过"
    static let startFailed = "ECG 启动失败："
    static let reconnectFailed = "重连失败："
    static let backToDeviceHint = "），请回设备页重连。"
    static let needMeasureFirst = "请先完成一次测量"
    static let noResult = "暂无测量结果"
    static let rhythmNormal = "节律未见明显异常"
    static let restRhythmRecord = "静息节律记录"
    static let autoDetecting = "自动检测中"
    static let collecting = "采集完成，正在解析心电结果…"
    static let collectingNoAi = "采集完成，AI 解析未返回结果"
    static let collectingYcEmpty = "采集完成，但 YC AI 未返回可解析结果"
    static let samplingRatePrefix = "采样中… 采样率 "
    static let collectDonePrefix = "采集完成（"
    static let aiInterpretingPrefix = "AI 正在解读…"
    static let interpretationDone = "解读完成 · 以上内容仅供参考，不构成诊断"
    static let reportFooter = "灵动康养云 · 健康参考，不构成医疗建议"
    static let nativeLibMissing =
        "该设备 ECG 需要厂商原生库（libnative-lib.so），当前 SDK 包未包含，暂不可用"
    static let syncToArchive = "同步到健康档案"
    static let syncingLabel = "正在同步…"
    static let syncedOk = "ECG 数据已同步到健康档案"
    static let syncFailedPrefix = "同步失败："
    static let nothingToSync = "暂无可同步的数据"
}
