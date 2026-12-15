import SwiftUI

struct WomenHealthView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var items: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?
    // 2026-12-15：设备生理期读取（对齐 Android WomenHealthActivity）
    @StateObject private var deviceModel = WomenDeviceModel()
    @State private var hub = WearableHub()

    /// 设备生理期读取卡（对齐 Android `WomenHealthActivity` 的卡片）。
    private var womenDeviceCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "生理期 / 排卵期")
                Text(WomenDeviceModel.Copy.disclaimer)
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)

                if !deviceModel.statusText.isEmpty {
                    Text(deviceModel.statusText)
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let info = deviceModel.info {
                    VStack(alignment: .leading, spacing: 4) {
                        detailLine(WomenDeviceModel.Copy.stateLabel, info.stateLabel)
                        detailLine(WomenDeviceModel.Copy.cycleLabel, "\(info.menstrualDays) 天")
                        detailLine(WomenDeviceModel.Copy.intervalLabel, "\(info.menstrualCircle) 天")
                        if !info.lastMenstrualDate.isEmpty {
                            detailLine(WomenDeviceModel.Copy.lastLabel, info.lastMenstrualDate)
                        }
                    }
                }

                Button {
                    Task { await deviceModel.read(hub) }
                } label: {
                    Text(deviceModel.reading
                         ? WomenDeviceModel.Copy.readingButton
                         : (deviceModel.info == nil
                            ? WomenDeviceModel.Copy.readButton
                            : WomenDeviceModel.Copy.rereadButton))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(hub.isConnected ? Tokens.purple : Tokens.muted)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(deviceModel.reading || !hub.isConnected)
            }
        }
        .onAppear {
            deviceModel.loadStatus(connected: hub.isConnected, supported: true)
        }
    }

    /// 一行「标签：值」。
    private func detailLine(_ label: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(Tokens.sub)
            Text(value)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Tokens.ink)
        }
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    PageHeader(eyebrow: "CYCLE CARE", title: "女性健康",
                               subtitle: "按年龄段给出筛查与自我监测建议；具体检查项目与频率以妇科医生意见为准。")
                    womenDeviceCard
                    if loading && items.isEmpty {
                        LoadingBar()
                    } else if items.isEmpty {
                        HeroCard { EmptyState(icon: "heart.text.square", title: "暂无推荐项目", message: "完善出生日期后可按年龄生成建议。") }
                    } else {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            HeroCard {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(item.str("title") ?? item.str("name") ?? "筛查建议")
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(Tokens.ink)
                                    if let detail = item.str("description") ?? item.str("detail"), !detail.isEmpty {
                                        Text(detail)
                                            .font(.system(size: 13))
                                            .foregroundStyle(Tokens.sub)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    if let due = item.str("due") ?? item.str("frequency"), !due.isEmpty {
                                        Chip(text: due, tint: Tokens.purple)
                                    }
                                }
                            }
                        }
                    }
                    if let errorText { Banner(text: errorText) }
                    Text("以上为一般性筛查科普，不构成诊断或个体化医疗建议。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle("女性健康")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId else { return }
        loading = true
        defer { loading = false }
        do {
            let dossier = try await session.api.dossier(memberId: memberId)
            let member = dossier.obj("member")
            let age = member.integer("age") ?? dossier.integer("age") ?? 45
            let payload = try await APIClient.payload(
                "/api/v1/clinical/preventive/recommendations?age=\(age)&sex=female",
                token: session.token,
                language: session.language
            )
            let dict = APIClient.dict(payload)
            items = dict.listOfDicts("recommendations")
            if items.isEmpty { items = dict.listOfDicts("items") }
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}

struct ECGView: View {
    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HeroCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("心电（ECG）测量")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(Tokens.ink)
                        Text("ECG 需要穿戴设备的电极与蓝牙通道：iOS 端蓝牙 SDK 尚未接入，因此当前不能测量。")
                            .font(.system(size: 14))
                            .foregroundStyle(Tokens.hermes)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                HeroCard {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionTitle(title: "接入后会提供")
                        bullet("单导联 30 秒测量与波形显示")
                        bullet("心率 / HRV（RMSSD、SDNN）结果")
                        bullet("历史记录与导出为 PDF")
                        bullet("异常提示：仅建议就医，不做诊断")
                    }
                }
                Spacer()
            }
            .padding(16)
        }
        .navigationTitle("心电测量")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle().fill(Tokens.purple).frame(width: 6, height: 6).padding(.top, 6)
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - 设备生理期数据（逐字对齐 Android `WomenHealthActivity`）

/// 设备读取区的状态与文案。
@MainActor
final class WomenDeviceModel: ObservableObject {
    @Published var reading = false
    @Published var statusText = ""
    @Published var info: DeviceFemaleInfo?

    /// 与 Android 完全一致的文案。
    enum Copy {
        static let disclaimer =
            "数据来自设备厂商 SDK 的生理期设置，仅作记录与提醒参考；不能替代医学判断。"
        static let connected = "设备已连接，点击下方读取。"
        static let notConnected = "设备未连接，请先在智能穿戴设备页连接设备。"
        static let unsupported =
            "该设备能力不支持生理期功能（SDK 未上报支持位）。"
        static let readButton = "读取生理期数据"
        static let reading = "正在向设备读取生理期数据…"
        static let noData =
            "设备未返回生理期数据（可能该设备不支持此功能）。"
        static let emptyData = "设备返回空数据。"
        static let sdkNotReady = "设备未连接或 SDK 未初始化，无法读取。"
        static let success = "读取成功"
        static let opFailed = "操作失败："

        static let stateLabel = "生理期状态："
        static let cycleLabel = "经期长度："
        static let intervalLabel = "周期间隔："
        static let lastLabel = "上次经期："
        static let babyGenderLabel = "宝宝性别："
        static let babyBirthLabel = "宝宝生日："
        static let confinementLabel = "坐月子日期："
    }

    func loadStatus(connected: Bool, supported: Bool) {
        if !connected {
            statusText = Copy.notConnected
        } else if !supported {
            statusText = Copy.unsupported
        } else {
            statusText = Copy.connected
        }
    }

    func read(_ hub: WearableHub) async {
        reading = true
        statusText = Copy.reading
        let result = await hub.readDeviceFemale()
        reading = false
        switch result {
        case .success(let v):
            info = v
            statusText = Copy.success
        case .notConnected:
            statusText = Copy.sdkNotReady
        case .sdkUnavailable:
            statusText = Copy.sdkNotReady
        case .unsupported:
            statusText = Copy.noData
        case .empty:
            statusText = Copy.emptyData
        case .failed(let msg):
            statusText = Copy.opFailed + msg
        }
    }
}

// 2026-12-15（第 75 轮）：补齐 Android `WomenHealthActivity` 剩余的 5 条文案。
extension WomenDeviceModel.Copy {
    /// eyebrow（Android 用同样的英文）
    static let eyebrow = "CYCLE CARE"
    /// 操作状态前缀
    static let opStatusPrefix = "操作状态："
    /// 读取失败前缀
    static let readFailedPrefix = "读取失败："
    /// 读取中（按钮态）
    static let readingButton = "正在读取…"
    /// 读取后的按钮文字
    static let rereadButton = "重新读取"
}
