import SwiftUI

/// 智能穿戴设备（iOS）——逐元素对齐 Android `YuchengRingActivity`（2946 行）。
///
/// 布局按 iOS 平台惯例（ScrollView + HeroCard + 系统导航栏），
/// **功能与内容 100% 对齐**：六大区块、状态机、解绑两段式、实测血压/体温、
/// 能力位显隐、MAC 规范化、扫描命名补漏、置顶规则、电量五态。
///
/// ⚠️ 环境说明：Windows 无 Xcode，本文件为**静态实现**，编译/真机验证须由 CI（macos-latest）完成。
struct WearableNativeView: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var model = WearablePageModel()

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    statusCard          // 区块 2：连接状态卡
                    connectCard         // 区块 3：连接操作卡
                    healthCard          // 区块 4：健康数据卡
                    savedDevicesSection // 区块 5：我的设备
                    nearbySection       // 区块 6：附近设备
                    k6FallbackCard
                    if let error = model.errorText {
                        Banner(text: error, tone: Tokens.hermes)
                    }
                    Text(L10n.t("wearable.footer", session.language))
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Tokens.padding)
                .padding(.bottom, 28)
            }
            .refreshable { await model.load(session: session) }
        }
        .navigationTitle(model.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load(session: session) }
        // 首次绑定后强制设置设备新密码（出厂 0000 是公开值）
        .sheet(isPresented: $model.showPasswordSetup,
               onDismiss: { model.passwordSetupDismissed() }) {
            NavigationStack {
                DevicePwdSetupView(mac: model.passwordMac,
                                   deviceId: model.connectedDeviceId,
                                   deviceName: model.passwordDeviceName,
                                   force: true)
            }
        }
        .alert(L10n.t("wearable.pwd.title", session.language),
               isPresented: $model.showBindingPassword) {
            TextField(L10n.t("wearable.pwd.placeholder", session.language),
                      text: $model.bindingPwdInput)
                .keyboardType(.numberPad)
            Button(L10n.t("common.cancel", session.language), role: .cancel) {
                model.bindingPwdInput = ""
                model.cancelBindingPassword(language: session.language)
            }
            Button(L10n.t("common.confirm", session.language)) {
                Task { await model.submitBindingPassword(session: session) }
            }
        } message: {
            Text(L10n.t("wearable.pwd.message", session.language))
        }
        // 实测结果（血压分级 / 体温分级分析）
        .alert(model.measureTitle, isPresented: $model.showMeasureResult) {
            Button(L10n.t("common.confirm", session.language), role: .cancel) {}
        } message: {
            Text(model.measureAnalysis)
        }
        // 解绑两段式确认（对齐 Android confirmUnbindRing / confirmClearDeviceData）
        .confirmationDialog(L10n.t("wearable.unbind.title", session.language),
                            isPresented: $model.showUnbindDialog,
                            titleVisibility: .visible) {
            Button(L10n.t("wearable.unbind.only", session.language)) {
                Task { await model.unbindOnly(session: session) }
            }
            Button(L10n.t("wearable.unbind.clear", session.language), role: .destructive) {
                model.showClearConfirm = true
            }
            Button(L10n.t("common.cancel", session.language), role: .cancel) {}
        } message: {
            Text(L10n.t("wearable.unbind.message", session.language))
        }
        .alert(L10n.t("wearable.clear.title", session.language),
               isPresented: $model.showClearConfirm) {
            Button(L10n.t("common.cancel", session.language), role: .cancel) {}
            Button(L10n.t("wearable.clear.confirm", session.language), role: .destructive) {
                Task { await model.unbindAndClear(session: session) }
            }
        } message: {
            Text(L10n.t("wearable.clear.message", session.language))
        }
        // 设备冲突（已绑定其他设备）
        .alert(L10n.t("wearable.conflict.title", session.language),
               isPresented: $model.showConflictDialog) {
            Button(L10n.t("common.cancel", session.language), role: .cancel) {}
            Button(L10n.t("wearable.conflict.unbindOld", session.language), role: .destructive) {
                Task { await model.unbindOldDevice(session: session) }
            }
        } message: {
            Text(model.conflictMessage)
        }
    }

    // MARK: - 区块 1：顶部

    private var header: some View {
        PageHeader(
            eyebrow: L10n.t("wearable.eyebrow", session.language),
            title: model.title,
            subtitle: L10n.t("wearable.subtitle", session.language))
    }

    // MARK: - 区块 2：连接状态卡

    private var statusCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    IconCircle(systemName: "applewatch",
                               tint: model.isConnected ? Tokens.green : Tokens.sub)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(model.connectedName.isEmpty
                             ? L10n.t("wearable.notConnected", session.language)
                             : model.connectedName)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(model.measuring ? Tokens.hermes : Tokens.ink)
                        if let profile = model.connectedProfileLabel {
                            Text(profile)
                                .font(.system(size: 10))
                                .foregroundStyle(Tokens.purple)
                        }
                    }
                    Spacer()
                }
                // 状态文案（测量中为爱马仕橙）
                Text(model.status)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(model.measuring ? Tokens.hermes : Tokens.ink)
                    .fixedSize(horizontal: false, vertical: true)
                // 真实设备进度条（对齐 Android measureBar，0–100）
                if model.showProgress {
                    ProgressView(value: Double(model.progressPercent), total: 100)
                        .tint(Tokens.hermes)
                        .padding(.top, 2)
                }
                // 提示（对齐 Android statusHint）
                Text(model.statusHint)
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - 区块 3：连接操作卡

    private var connectCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                Text(model.title == L10n.t("wearable.title", session.language)
                     ? L10n.t("wearable.connectDevice", session.language)
                     : L10n.t("wearable.connectTarget", session.language) + model.title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                Text(L10n.t("wearable.connectDesc", session.language))
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)

                PrimaryButton(title: model.scanning
                              ? L10n.t("wearable.scanning", session.language)
                              : L10n.t("wearable.scan", session.language),
                              enabled: !model.scanning) {
                    Task { await model.startScan(session: session) }
                }

                Divider().overlay(Tokens.border)

                Text(L10n.t("wearable.manual", session.language))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                InputField(placeholder: L10n.t("wearable.macHint", session.language),
                           text: $model.macInput)
                GhostButton(title: L10n.t("wearable.connectByMac", session.language),
                            icon: "link") {
                    Task { await model.connectByMac(session: session) }
                }

                Divider().overlay(Tokens.border)

                GhostButton(title: L10n.t("wearable.disconnect", session.language),
                            icon: "bolt.slash") {
                    Task { await model.disconnect() }
                }
                GhostButton(title: L10n.t("wearable.unbind", session.language),
                            icon: "xmark.circle") {
                    model.requestUnbind(session: session)
                }
            }
        }
    }

    // MARK: - 区块 4：健康数据卡

    private var healthCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                Text(L10n.t("wearable.healthData", session.language))
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                // 能力位驱动的描述（对齐 Android 动态拼接）
                Text(model.capabilityDescription(language: session.language))
                    .font(.system(size: 12))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)

                Text(model.syncStatusText(language: session.language))
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)

                PrimaryButton(title: model.reading
                              ? L10n.t("wearable.reading", session.language)
                              : L10n.t("wearable.readNow", session.language),
                              enabled: !model.reading) {
                    Task { await model.readAndSync(session: session) }
                }

                // 主动实测：能力位不支持则不显示（对齐 Android caps 驱动）
                if model.supportsBloodPressure || model.supportsTemperature {
                    HStack(spacing: 8) {
                        if model.supportsBloodPressure {
                            GhostButton(title: L10n.t("wearable.measureBp", session.language),
                                        icon: "heart.text.square") {
                                Task { await model.measureBp(session: session) }
                            }
                        }
                        if model.supportsTemperature {
                            GhostButton(title: L10n.t("wearable.measureTemp", session.language),
                                        icon: "thermometer") {
                                Task { await model.measureTemperature(session: session) }
                            }
                        }
                    }
                }

                NavigationLink { DeviceCapabilitiesView() } label: {
                    GhostButtonLabel(title: L10n.t("wearable.capabilities", session.language),
                                     icon: "slider.horizontal.3")
                }
                .buttonStyle(.plain)

                HStack(spacing: 8) {
                    if model.supportsWomenHealth {
                        NavigationLink { WomenHealthView() } label: {
                            GhostButtonLabel(title: L10n.t("wearable.women", session.language),
                                             icon: "calendar")
                        }
                        .buttonStyle(.plain)
                    }
                    // ECG 入口只看能力位，不看 native 是否加载（P0：硬件能力禁止屏蔽）
                    if model.supportsEcg {
                        NavigationLink { EcgMeasureView() } label: {
                            GhostButtonLabel(title: L10n.t("wearable.ecg", session.language),
                                             icon: "waveform.path.ecg")
                        }
                        .buttonStyle(.plain)
                    }
                }

                // 本次读取快照
                if let snapshot = model.snapshot {
                    Divider().overlay(Tokens.border)
                    Text(L10n.t("wearable.thisRead", session.language))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()),
                                        GridItem(.flexible())], spacing: 10) {
                        metricCell(L10n.t("wearable.metric.battery", session.language),
                                   snapshot.battery.map { "\($0)%" } ?? "--")
                        metricCell(L10n.t("wearable.metric.steps", session.language),
                                   snapshot.steps.map(String.init) ?? "--")
                        metricCell(L10n.t("wearable.metric.hr", session.language),
                                   snapshot.heartRate.map { "\($0) bpm" } ?? "--")
                        metricCell(L10n.t("wearable.metric.bp", session.language),
                                   snapshot.bloodPressure ?? "--")
                        metricCell(L10n.t("wearable.metric.spo2", session.language),
                                   snapshot.spo2.map { "\($0)%" } ?? "--")
                        metricCell(L10n.t("wearable.metric.sleep", session.language),
                                   snapshot.sleepHours.map { String(format: "%.1f h", $0) } ?? "--")
                        metricCell(L10n.t("wearable.metric.hrv", session.language),
                                   snapshot.hrv.map { String(format: "%.0f ms", $0) } ?? "--")
                        metricCell(L10n.t("wearable.metric.stress", session.language),
                                   snapshot.stress.map { "\($0)" } ?? "--")
                        metricCell(L10n.t("wearable.metric.temp", session.language),
                                   snapshot.temperature.map { String(format: "%.1f ℃", $0) } ?? "--")
                    }
                }
            }
        }
    }

    private func metricCell(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11)).foregroundStyle(Tokens.sub)
            Text(value).font(.system(size: 16, weight: .semibold)).foregroundStyle(Tokens.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 区块 5：我的设备

    @ViewBuilder
    private var savedDevicesSection: some View {
        if !model.savedDevices.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                SectionTitle(title: L10n.t("wearable.myDevices", session.language))
                ForEach(model.savedDevices) { device in
                    SavedDeviceCard(device: device,
                                    isActive: device.mac.caseInsensitiveCompare(
                                        model.activeMac) == .orderedSame,
                                    unbindTitle: L10n.t("device.unbind", session.language),
                                    onUnbind: {
                                        Task { await model.unbindSavedDevice(device, session: session) }
                                    })
                        .onTapGesture {
                            Task { await model.switchTo(device: device, session: session) }
                        }
                }
            }
        }
    }

    // MARK: - 区块 6：附近设备

    private var nearbySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(title: L10n.t("wearable.nearby", session.language))
            Text(L10n.t("wearable.nearbyHint", session.language))
                .font(.system(size: 12))
                .foregroundStyle(Tokens.sub)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(model.devices) { device in
                DiscoveredDeviceCard(device: device) {
                    Task { await model.connect(device: device, session: session) }
                }
            }
            if model.scanning && model.devices.isEmpty {
                LoadingBar()
            }
        }
    }

    private var k6FallbackCard: some View {
        HeroCard {
            HStack(spacing: 10) {
                IconCircle(systemName: "applewatch", tint: Tokens.purple)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("wearable.k6.title", session.language))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                    Text(L10n.t("wearable.k6.subtitle", session.language))
                        .font(.system(size: 9))
                        .foregroundStyle(Tokens.sub)
                }
                Spacer()
                Text(L10n.t("wearable.k6.scan", session.language))
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Tokens.purpleDeep)
            }
        }
        .onTapGesture {
            Task { await model.startScan(session: session) }
        }
    }
}

// MARK: - 子组件

/// 已保存设备卡（对齐 Android `renderSavedDevices` 的行）。
private struct SavedDeviceCard: View {
    let device: DeviceIdentity.SavedDevice
    let isActive: Bool
    let unbindTitle: String
    let onUnbind: () -> Void

    var body: some View {
        HeroCard {
            HStack(spacing: 10) {
                IconCircle(systemName: "applewatch", tint: Tokens.purple)
                VStack(alignment: .leading, spacing: 2) {
                    Text(device.name)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                    Text("\(device.profileLabel) · \(isActive ? "当前设备" : "已绑定") · \(device.mac)")
                        .font(.system(size: 9))
                        .foregroundStyle(isActive ? Tokens.purpleDeep : Tokens.sub)
                }
                Spacer()
                Button(action: onUnbind) {
                    Text(unbindTitle)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
                Text(isActive ? "当前" : "切换")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Tokens.purpleDeep)
            }
        }
    }
}

/// 扫描到的设备卡（对齐 Android `addDevice`：名称 + MAC·RSSI + 「连接」）。
private struct DiscoveredDeviceCard: View {
    let device: WearableDiscovered
    let onConnect: () -> Void
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        HeroCard {
            HStack(spacing: 10) {
                IconCircle(systemName: "dot.radiowaves.left.and.right", tint: Tokens.purple)
                VStack(alignment: .leading, spacing: 3) {
                    Text(device.name)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Tokens.ink)
                    Text("\(device.mac) · \(device.rssi) dBm")
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.sub)
                }
                Spacer()
                Button {
                    onConnect()
                } label: {
                    Text(L10n.t("wearable.action.connect", session.language))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Tokens.purpleDeep)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Tokens.lavender)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// GhostButton 的纯标签形态（用于嵌进 NavigationLink）。
private struct GhostButtonLabel: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 14))
            Text(title).font(.system(size: 12, weight: .medium))
        }
        .foregroundStyle(Tokens.purpleDeep)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 42)
        .background(Tokens.lavender)
        .clipShape(Capsule())
    }
}

/// 扫描到的一台设备（对齐 Android `ScanDeviceBean` 的展示字段）。
struct WearableDiscovered: Identifiable, Hashable {
    let mac: String
    let name: String
    let rssi: Int
    var id: String { mac }
}
