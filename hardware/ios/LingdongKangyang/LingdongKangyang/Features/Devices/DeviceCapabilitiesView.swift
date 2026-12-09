import SwiftUI

/// 设备能力 / 更多查看：对照 Android `DeviceCapabilitiesActivity`。
/// SDK 能力位只有在真实连接设备后才可读取；未连接时展示产品能力矩阵与接入通道，不伪造“支持/不支持”。
struct DeviceCapabilitiesView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var devices: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?

    private let channels: [(String, String, String)] = [
        ("IZ18 智能戒指", "Veepoo / HBandSDK", "心率 · 血氧 · 血压 · HRV · 压力 · MET · 睡眠 · ECG"),
        ("C16 智能手环", "Veepoo / HBandSDK", "心率 · 血氧 · 睡眠 · 步数/卡路里/距离"),
        ("CoolWear K6", "Coolwear BlueSDK", "iOS 已内置 SDK，扫描/连接读取待接入"),
        ("玉成 YC 系列", "Veepoo 兼容通道", "密码 0000 连接，读步数与睡眠")
    ]

    private let iz18: [(String, Bool, String)] = [
        ("心率", true, "光电估算"),
        ("血氧", true, "光电估算"),
        ("血压", true, "周期估算，静息可点测"),
        ("HRV", true, "趋势参考"),
        ("压力", true, "0–100"),
        ("MET", true, "活动强度"),
        ("睡眠", true, "夜间 + 午睡"),
        ("步数 / 卡路里 / 距离", true, "当日累计"),
        ("ECG", true, "SDK 原生测量"),
        ("体温", false, "该固件 UNSUPPORT，不调用")
    ]

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "CAPABILITIES", title: "设备能力 / 更多查看",
                               subtitle: "当前账号下的可穿戴设备、接入通道与产品能力矩阵。")
                    currentDeviceCard
                    sdkCard
                    channelsCard
                    iz18Card
                    Text("能力位以设备固件实际返回为准；固件声明不支持的项目不会调用，也不会显示“可测量”。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle("设备能力")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var currentDeviceCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "当前连接设备")
                if loading && devices.isEmpty { LoadingBar() }
                if let errorText { Text(errorText).font(.system(size: 12)).foregroundStyle(Tokens.hermes) }
                if devices.isEmpty && !loading {
                    Text("账号下还没有已绑定设备。到「设备与数据同步」绑定后，这里会显示设备名称与型号。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(Array(devices.enumerated()), id: \.offset) { _, device in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(device.str("display_name") ?? "可穿戴设备")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Tokens.ink)
                        Text([device.str("profile_id"), device.str("external_id"), device.str("status")]
                            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    private var sdkCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                SectionTitle(title: "已连接设备的 SDK 能力位")
                Text("未连接设备，能力位暂不可读取。连接后在「玉成戒指」页会显示设备实际支持的功能；不支持的项目不会出现在首页与测量页。")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var channelsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "支持的产品与接入通道")
                ForEach(Array(channels.enumerated()), id: \.offset) { _, channel in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(channel.0)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Tokens.ink)
                            Spacer()
                            Text(channel.1)
                                .font(.system(size: 10))
                                .foregroundStyle(Tokens.purpleDeep)
                        }
                        Text(channel.2)
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 3)
                }
            }
        }
    }

    private var iz18Card: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "IZ18 规格功能矩阵（产品参数表）")
                ForEach(Array(iz18.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .top) {
                        Text(item.0)
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.ink)
                            .frame(width: 130, alignment: .leading)
                        Text(item.1 ? "支持" : "不支持")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(item.1 ? Tokens.green : Tokens.sub)
                            .frame(width: 48, alignment: .leading)
                        Text(item.2)
                            .font(.system(size: 10))
                            .foregroundStyle(Tokens.sub)
                        Spacer()
                    }
                }
            }
        }
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/devices?status=active",
                token: session.token,
                language: session.language))
            devices = (data["items"] as? [[String: Any]]) ?? []
            errorText = nil
        } catch {
            errorText = "设备读取失败：\(error.localizedDescription)"
        }
    }
}
