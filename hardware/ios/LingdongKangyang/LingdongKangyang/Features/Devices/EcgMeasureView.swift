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
                    if let hr = model?.hearts.last as? NSNumber { heartRate = hr.intValue }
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
    }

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
