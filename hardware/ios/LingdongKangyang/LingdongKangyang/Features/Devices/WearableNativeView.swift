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
    /// 2026-12-13（REC-018）：设备密码校验失败时，邀请用户输入绑定密码。
    @State private var showBindingPassword = false
    @State private var bindingPwdInput = ""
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
        // 2026-12-13（REC-018）：设备已有自定义密码时，邀请用户输入绑定密码
        .alert("输入设备绑定密码", isPresented: $showBindingPassword) {
            TextField("4 位数字密码", text: $bindingPwdInput)
                .keyboardType(.numberPad)
            Button("取消", role: .cancel) { bindingPwdInput = "" }
            Button("确定") {
                Task { await submitBindingPassword() }
            }
        } message: {
            Text("这台设备已有密码，请输入当初设置的 4 位数字密码。若忘记了，可在设备菜单里恢复出厂后再连接（密码会变回 0000）。")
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
            // 2026-12-13（REC-018，用户指定流程）：连接后必须先用**当前密码**校验。
            // 是 0000 → 直接通过，随后引导设置新密码；
            // 不是 0000 → 邀请用户输入绑定密码（旧实现完全没校验，密码不对时读数静默失败）。
            let savedPwd = DevicePasswordStore.shared.password(for: device.id)
            // 2026-12-13（REC-029）：没有密码能力的型号（K6/YC）不做密码校验，
            // 否则会被误判成"密码错误"而永远连不上。
            var pwdOk = true
            if DeviceIdentity.shared.requiresPassword(mac: device.id)
                || DeviceIdentity.shared.platform(mac: device.id).isEmpty {
                pwdOk = await service.verifyPassword(savedPwd)
            }
            if !pwdOk {
                connected = nil
                try? await service.disconnect()
                passwordMac = device.id
                bindingPwdInput = ""
                showBindingPassword = true
                status = "设备密码不正确，请输入绑定密码后重试"
                return
            }
            connected = device
            WearableAutoSync.shared.noteConnected(device)
            // 2026-12-13（REC-029）：按 MAC 记录真实平台身份，避免多厂商互相覆盖。
            DeviceIdentity.shared.save(mac: device.id,
                                       platform: identityPlatform(for: device),
                                       profileId: device.profileId,
                                       name: device.name)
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

    /// 提交用户输入的绑定密码（2026-12-13，REC-018）。
    ///
    /// <p>校验通过则保存到本地并重新连接设备；失败提示用户重试。
    /// 成功连接后若该设备仍未设置自定义密码，会自动引导去设置新密码。</p>
    @MainActor
    private func submitBindingPassword() async {
        let typed = bindingPwdInput.trimmingCharacters(in: .whitespaces)
        guard typed.count == 4, typed.allSatisfy({ $0.isNumber }) else {
            errorText = "请输入 4 位数字密码"
            return
        }
        let mac = passwordMac
        let ok = await service.verifyPassword(typed)
        guard ok else {
            errorText = "密码不正确，请重新输入"
            showBindingPassword = true
            return
        }
        DevicePasswordStore.shared.save(typed, for: mac)
        bindingPwdInput = ""
        // 密码正确：用新密码重新发起连接（会走完整的引导流程）
        if let device = devices.first(where: { $0.id == mac }) {
            await connect(device)
        } else {
            status = "密码已保存，请重新点连接"
        }
    }


    /// 推断设备的平台标识（REC-029）。
    private func identityPlatform(for device: WearableDevice) -> String {
        let lower = device.name.lowercased()
        if device.profileId.hasPrefix("cool") || lower.contains("k6") || lower.contains("qw") {
            return "coolwear"
        }
        if device.profileId.hasPrefix("yucheng") || lower.contains("yc") {
            return "yucheng"
        }
        return "veepoo"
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
