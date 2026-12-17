import SwiftUI

/// 设备能力 / 更多查看：对照 Android `DeviceCapabilitiesActivity`。
/// SDK 能力位只有在真实连接设备后才可读取；未连接时展示产品能力矩阵与接入通道，不伪造“支持/不支持”。
struct DeviceCapabilitiesView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var devices: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?

    private let sdkChannels: [(String, String)] = [
        ("Veepoo / HBand SDK", "已接入扫描 / 连接 / 读取；具体指标以当前设备实际能力位为准"),
        ("CoolWear BlueSDK", "已接入扫描 / 连接 / 读取；具体指标以当前设备实际能力位为准"),
        ("Yucheng SDK", "已接入扫描 / 连接 / 读取；具体指标以当前设备实际能力位为准"),
        ("Ute (RK) SDK", "已接入扫描 / 连接 / 读取；具体指标以当前设备实际能力位为准"),
        ("Starmax / Runmefit GATT", "已接入系统 GATT 扫描 / 连接；具体指标以当前设备实际能力位为准")
    ]

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "CAPABILITIES", title: "设备能力 / 更多查看",
                               subtitle: "当前账号下的智能穿戴设备与接入通道；具体指标以当前绑定设备的实际能力为准。")
                    currentDeviceCard
                    sdkCard
                    channelsCard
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
                Text("未连接设备，能力位暂不可读取。连接后在「智能穿戴设备」页会显示设备实际支持的功能；不支持的项目不会出现在首页与测量页。")
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var channelsCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: "支持的 SDK 接入通道")
                Text("仅列出已接入的 SDK；具体设备型号和可用指标以当前账号实际绑定的设备为准。")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(Array(sdkChannels.enumerated()), id: \.offset) { _, channel in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(channel.0)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Tokens.ink)
                        Text(channel.1)
                            .font(.system(size: 10))
                            .foregroundStyle(Tokens.purpleDeep)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 3)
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
