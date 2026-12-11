import SwiftUI

/// iOS 原生穿戴页：对齐 Android「我的 → 智能穿戴设备」的扫描/连接/断开/读取。
/// 注意：当前 Windows 环境无 Xcode，本文件按现有 `WearableService` 协议编写，未编译验证。
@MainActor
struct WearableNativeView: View {
    @State private var service: WearableService = WearableAutoSync.shared.service
    @State private var devices: [WearableDevice] = []
    @State private var connected: WearableDevice?
    @State private var status = "扫描以连接附近设备"
    @State private var snapshot: WearableSnapshot?
    @State private var busy = false
    // 2026-12-11 P0: force device password setup after first binding
    @State private var showPasswordSetup = false
    @State private var passwordMac = ""
    @State private var passwordDeviceName = ""
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                statusCard
                scanCard
                if !devices.isEmpty {
                    devicesCard
                }
                if let snapshot {
                    snapshotCard(snapshot)
                }
                if let errorText {
                    Banner(text: errorText)
                }
                Text("Veepoo：校时后读电量/步数/睡眠/心率/血压/血氧/HRV/压力/体温；CoolWear K6：读电量/计步/心率/血氧/血压。读到的指标直接同步到健康档案。")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .padding(.bottom, 24)
        }
        .background(Tokens.background.ignoresSafeArea())
        .navigationTitle("智能穿戴设备")
        .navigationBarTitleDisplayMode(.inline)
        // 2026-12-11 P0: 首次绑定后强制设置设备新密码（出厂 0000 是公开值）
        .sheet(isPresented: $showPasswordSetup) {
            NavigationStack {
                DevicePwdSetupView(mac: passwordMac,
                                   deviceId: connected?.id ?? "",
                                   deviceName: passwordDeviceName,
                                   force: true)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("SMART WEARABLE")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Tokens.purple)
            Text("智能穿戴设备")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tokens.ink)
            Text("同时支持 Veepoo 系列（IZ18/C16 等）与 CoolWear K6 手环：扫描 / 连接 / 读取并同步到健康档案。")
                .font(.system(size: 13))
                .foregroundStyle(Tokens.sub)
        }
    }

    private var statusCard: some View {
        HeroCard {
            HStack(spacing: 10) {
                IconCircle(systemName: "applewatch", tint: connected == nil ? Tokens.sub : Tokens.green)
                VStack(alignment: .leading, spacing: 3) {
                    Text(connected?.name ?? "未连接设备")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Text(status)
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                Spacer()
                if let connected {
                    Text(connected.profileId)
                        .font(.system(size: 10))
                        .foregroundStyle(Tokens.purple)
                }
            }
        }
    }

    private var scanCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "附近设备")
                HStack(spacing: 10) {
                    Button {
                        Task { await scan() }
                    } label: {
                        Text(busy ? "扫描中…" : "扫描穿戴设备")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Tokens.purple)
                            .clipShape(Capsule())
                    }
                    .disabled(busy)
                    .buttonStyle(.plain)

                    if connected != nil {
                        Button {
                            Task { await disconnect() }
                        } label: {
                            Text("断开")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Tokens.hermes)
                                .frame(width: 84, height: 44)
                                .background(Tokens.hermes.opacity(0.12))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                if connected != nil {
                    Button {
                        Task { await readAndSync() }
                    } label: {
                        Text(busy ? "读取中…" : "读取并同步到健康档案")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Tokens.purpleDeep)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Tokens.lavender)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(busy)
                }
                if busy {
                    LoadingBar()
                }
            }
        }
    }

    private var devicesCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "扫描结果")
                ForEach(devices) { device in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(device.name)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Tokens.ink)
                            Text("\(device.profileId) · \(device.id)")
                                .font(.system(size: 10))
                                .foregroundStyle(Tokens.sub)
                        }
                        Spacer()
                        Button("连接") {
                            Task { await connect(device) }
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Tokens.purpleSoft)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func snapshotCard(_ value: WearableSnapshot) -> some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: "本次读取")
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    metric("电量", value.battery.map { "\($0)%" } ?? "--")
                    metric("步数", value.steps.map(String.init) ?? "--")
                    metric("心率", value.heartRate.map { "\($0) bpm" } ?? "--")
                    metric("血压", value.bloodPressure ?? "--")
                    metric("血氧", value.spo2.map { "\($0)%" } ?? "--")
                    metric("睡眠", value.sleepHours.map { String(format: "%.1f h", $0) } ?? "--")
                    metric("HRV", value.hrv.map { String(format: "%.0f ms", $0) } ?? "--")
                    metric("压力", value.stress.map { "\($0)" } ?? "--")
                    metric("体温", value.temperature.map { String(format: "%.1f ℃", $0) } ?? "--")
                }
                if let last = WearableSyncService.shared.lastSyncAt {
                    Text("最近同步：\(last.formatted(date: .omitted, time: .shortened))")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
            }
        }
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11)).foregroundStyle(Tokens.sub)
            Text(value).font(.system(size: 16, weight: .semibold)).foregroundStyle(Tokens.ink)
        }
    }

    @MainActor
    private func scan() async {
        busy = true
        errorText = nil
        defer { busy = false }
        do {
            devices = try await service.scan()
            status = devices.isEmpty ? "未发现设备" : "发现 \(devices.count) 台设备"
        } catch {
            errorText = error.localizedDescription
            status = "扫描失败"
        }
    }

    @MainActor
    private func connect(_ device: WearableDevice) async {
        busy = true
        errorText = nil
        defer { busy = false }
        do {
            try await service.connect(device)
            connected = device
            WearableAutoSync.shared.noteConnected(device)
            status = "已连接 \(device.name)"
            // 2026-12-11 P0: first binding must set a 4-digit password,
            // otherwise factory 0000 lets any App connect this device.
            if !DevicePasswordStore.shared.isConfigured(for: device.id) {
                passwordDeviceName = device.name
                passwordMac = device.id
                showPasswordSetup = true
            }
            snapshot = try? await service.readSnapshot()
            if let snapshot {
                let count = (try? await WearableSyncService.shared.upload(snapshot: snapshot, device: device)) ?? 0
                status = count > 0 ? "已连接并同步 \(count) 项到健康档案" : "已连接，未读到可同步数据"
            }
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func readAndSync() async {
        guard let device = connected else { return }
        busy = true
        errorText = nil
        defer { busy = false }
        do {
            let snapshot = try await service.readSnapshot()
            self.snapshot = snapshot
            let count = try await WearableSyncService.shared.upload(snapshot: snapshot, device: device)
            status = count > 0 ? "已同步 \(count) 项到健康档案" : "未读到可同步数据"
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func disconnect() async {
        await service.disconnect()
        WearableAutoSync.shared.noteDisconnected()
        connected = nil
        snapshot = nil
        status = "已断开"
    }
}
