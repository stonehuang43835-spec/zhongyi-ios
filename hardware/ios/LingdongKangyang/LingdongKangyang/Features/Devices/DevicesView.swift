import SwiftUI

struct DevicesView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var devices: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var message: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("设备与数据")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(Tokens.ink)
                            Text("穿戴设备的绑定、同步与能力矩阵与安卓/鸿蒙同一份服务端数据；iOS 端蓝牙连接需厂商 iOS SDK，尚未接入。")
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.sub)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if loading && devices.isEmpty {
                        LoadingBar()
                    } else if devices.isEmpty {
                        HeroCard { EmptyState(icon: "externaldrive", title: "还没有绑定设备", message: "在安卓/鸿蒙端绑定后，这里会同步显示。") }
                    } else {
                        ForEach(Array(devices.enumerated()), id: \.offset) { _, device in
                            deviceCard(device)
                        }
                    }
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle("设备与数据")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func deviceCard(_ device: [String: Any]) -> some View {
        let name = device.str("display_name") ?? device.str("name") ?? "穿戴设备"
        let profile = device.str("profile_id") ?? device.str("model") ?? ""
        let status = device.str("status") ?? ""
        let mac = device.str("external_id") ?? device.str("mac") ?? ""
        let deviceId = device.str("id") ?? ""
        return HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    IconCircle(systemName: "applewatch", tint: Tokens.purple)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Tokens.ink)
                        Text([profile, maskMAC(mac)].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.system(size: 12))
                            .foregroundStyle(Tokens.sub)
                    }
                    Spacer()
                    if !status.isEmpty {
                        Chip(text: status == "active" ? "已绑定" : status, tint: status == "active" ? Tokens.green : Tokens.sub)
                    }
                }
                if !deviceId.isEmpty {
                    GhostButton(title: "从服务端同步一次", icon: "arrow.triangle.2.circlepath") {
                        Task { await sync(deviceId) }
                    }
                }
            }
        }
    }

    private func maskMAC(_ mac: String) -> String {
        guard mac.count >= 8 else { return mac }
        let suffix = String(mac.suffix(5))
        return "MAC ••••:\(suffix)"
    }

    @MainActor
    private func sync(_ deviceId: String) async {
        guard let token = session.token else { return }
        do {
            _ = try await APIClient.payload(
                "/api/v1/devices/\(deviceId)/sync",
                method: "POST",
                body: [:],
                token: token,
                language: session.language
            )
            message = "已请求同步"
            await load()
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func load() async {
        guard let memberId = session.memberId, !memberId.isEmpty else { return }
        loading = true
        defer { loading = false }
        do {
            devices = try await session.api.devices(memberId: memberId)
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
