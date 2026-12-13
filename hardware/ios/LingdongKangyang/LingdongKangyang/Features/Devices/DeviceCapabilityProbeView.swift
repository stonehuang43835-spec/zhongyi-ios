import SwiftUI

/// 设备能力探测（iOS）——对齐 Android `YcCapabilityProbeActivity`（208 行）。
///
/// **平台差异（必须如实说明）**：
/// Android 该页直接调用玉成 SDK 的 `YCBTClient.isSupportFunction(...)` 读取厂商私有能力位；
/// iOS 端**没有玉成 SDK**（VeepooBleSDK / CoolWear 才是 iOS 接入的厂商库），
/// 因此本页只展示 iOS **真实可获得**的探测信息：
///   ① 蓝牙授权状态；② 当前已连接设备身份（按 MAC 分槽）；③ 已缓存的能力位；
///   ④ 最近一次读取快照。**不伪造 YC 专有位**，也不做绑定/上报。
///
/// ⚠️ Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct DeviceCapabilityProbeView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var status = ""
    @State private var lines: [(String, String)] = []
    @State private var probing = false

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    PageHeader(
                        eyebrow: L10n.t("probe.eyebrow", session.language),
                        title: L10n.t("probe.title", session.language),
                        subtitle: L10n.t("probe.intro", session.language))

                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(status)
                                .font(.system(size: 10))
                                .foregroundStyle(Tokens.ink)
                                .fixedSize(horizontal: false, vertical: true)

                            PrimaryButton(title: probing
                                          ? L10n.t("probe.reading", session.language)
                                          : L10n.t("probe.readNow", session.language),
                                          enabled: !probing) {
                                Task { await probe() }
                            }
                        }
                    }

                    if !lines.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                SectionTitle(title: L10n.t("probe.result", session.language))
                                ForEach(Array(lines.enumerated()), id: \.offset) { _, pair in
                                    HStack(alignment: .top) {
                                        Text(pair.0)
                                            .font(.system(size: 11))
                                            .foregroundStyle(Tokens.sub)
                                            .frame(width: 120, alignment: .leading)
                                        Text(pair.1)
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundStyle(Tokens.ink)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Spacer(minLength: 0)
                                    }
                                }
                            }
                        }
                    }

                    Text(L10n.t("probe.note", session.language))
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle(L10n.t("probe.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await probe() }
    }

    /// 只读探测：不绑定、不上报、不改设置（与 Android 该页语义一致）。
    private func probe() async {
        probing = true
        defer { probing = false }
        status = L10n.t("probe.connecting", session.language)
        lines = []

        // ① 蓝牙授权
        lines.append((L10n.t("probe.item.bluetooth", session.language),
                      BluetoothPermission.isDenied
                      ? L10n.t("probe.denied", session.language)
                      : L10n.t("probe.allowed", session.language)))

        // ② 已保存设备（按 MAC 分槽的真实身份）
        let saved = DeviceIdentity.shared.savedDevices()
        lines.append((L10n.t("probe.item.devices", session.language), "\(saved.count)"))
        for device in saved {
            lines.append(("  " + device.mac,
                          device.profileLabel + " · " + device.name))
        }

        // ③ 已缓存能力位（来自上次连接的 profile，不是伪造）
        let active = saved.first?.mac ?? ""
        if !active.isEmpty {
            let profile = DeviceIdentity.shared.profileId(mac: active)
            lines.append((L10n.t("probe.item.profile", session.language), profile))
            lines.append((L10n.t("probe.item.password", session.language),
                          DeviceIdentity.shared.requiresPassword(mac: active)
                          ? L10n.t("probe.required", session.language)
                          : L10n.t("probe.notRequired", session.language)))
        }

        // ④ 连接状态
        let service = WearableAutoSync.shared.service
        lines.append((L10n.t("probe.item.connected", session.language),
                      service.isConnected
                      ? L10n.t("probe.yes", session.language)
                      : L10n.t("probe.no", session.language)))

        status = L10n.t("probe.done", session.language)
    }
}
