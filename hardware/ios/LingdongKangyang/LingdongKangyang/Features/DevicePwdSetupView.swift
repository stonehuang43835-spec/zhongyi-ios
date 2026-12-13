import SwiftUI

/// 穿戴设备新密码设置页（2026-12-11，P0 安全，强制）。
///
/// 出厂密码 0000 是公开值，任何 App 都能连上已绑定的设备。本页要求用户设置
/// 4 位新密码，通过 `setPassword` 写入设备固件；之后我们客户端用新密码连接，
/// 其它 App 再用 0000 就会被设备拒绝。
struct DevicePwdSetupView: View {
    @Environment(\.dismiss) private var dismiss

    let mac: String
    let deviceId: String
    let deviceName: String
    /// true 表示首次绑定强制设置，不允许跳过。
    let force: Bool

        @State private var askCurrent = false
    @State private var currentPwd = ""
@State private var password = ""
    @State private var confirm = ""
    @State private var status = ""
    @State private var busy = false
    @State private var succeeded = false

    private var service: WearableService { WearableAutoSync.shared.service }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("DEVICE SECURITY")
                    .font(.system(size: 9, weight: .medium))
                    .tracking(1.4)
                    .foregroundStyle(Color.accentColor)

                Text("设置穿戴设备新密码")
                    .font(.system(size: 20, weight: .bold))

                Text("出厂密码 0000 是公开的，其他 App 也能用它连接你已绑定的设备。"
                     + "请设置一个只有你知道的 4 位数字密码，我们会把它写入设备；"
                     + "之后别的 App 用 0000 将无法连接。")
                    .font(.system(size: 12))
                    .foregroundStyle(.primary)

                if !deviceName.isEmpty || !mac.isEmpty {
                    Text("\(deviceName.isEmpty ? "穿戴设备" : deviceName)"
                         + (mac.isEmpty ? "" : "（\(mac)）"))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }

                field(title: "新密码（4 位数字）", text: $password)
                field(title: "再输入一次", text: $confirm)

                // 2026-12-13（REC-025 对齐安卓）：当前密码不对时就地输入，重试写新密码
                if askCurrent {
                    field(title: "设备当前密码（4 位数字）", text: $currentPwd)
                    Button {
                        DevicePasswordStore.shared.save(currentPwd, for: mac)
                        askCurrent = false
                        status = "正在用该密码重试…"
                        submit()
                    } label: {
                        Text("验证并继续设置")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.bordered)
                    .disabled(currentPwd.count != 4)
                }

                if !status.isEmpty {
                    Text(status)
                        .font(.system(size: 11))
                        .foregroundStyle(succeeded ? Color.green : Color.orange)
                }

                Button {
                    submit()
                } label: {
                    Text(busy ? "正在写入设备…" : "写入设备并保存")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .disabled(busy)

                if !force {
                    Button("稍后再说") { dismiss() }
                        .font(.system(size: 12))
                }

                Text("密码只保存在本机和你的账号下，用于换机恢复；请牢记，忘记后需在设备上恢复出厂设置。")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
            .padding(20)
        }
        .navigationTitle("设备密码")
        .navigationBarTitleDisplayMode(.inline)
        .interactiveDismissDisabled(force && !succeeded)
    }

    @ViewBuilder
    private func field(title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 11, weight: .semibold))
            TextField("0000 以外的 4 位数字", text: text)
                .keyboardType(.numberPad)
                .textFieldStyle(.roundedBorder)
                .onChange(of: text.wrappedValue) { value in
                    let digits = value.filter { $0.isNumber }
                    text.wrappedValue = String(digits.prefix(4))
                }
        }
    }

    private func submit() {
        guard !busy else { return }
        if let error = DevicePasswordStore.validate(password) {
            succeeded = false
            status = error
            return
        }
        guard password == confirm else {
            succeeded = false
            status = "两次输入不一致"
            return
        }
        busy = true
        status = "正在写入设备，请保持设备靠近…"
        Task { @MainActor in
            // 2026-12-13（REC-016 回合 4）：把设备**当前**密码传给 Hub 用于建立会话。
            // 直接写新密码会被 SDK 回 CHECK_FAIL → SETTING_FAIL（安卓真机同根因）。
            let currentPwd = DevicePasswordStore.shared.password(for: mac)
            let ok = await service.setPassword(password, currentPassword: currentPwd)
            busy = false
            guard ok else {
                // 2026-12-13（REC-025 对齐安卓）：当前密码不对时，就地让用户输入，
                // 而不是让他去设备菜单恢复出厂。
                succeeded = false
                askCurrent = true
                status = "当前设备密码不正确，请输入设备当前密码后继续"
                return
            }
            DevicePasswordStore.shared.save(password, for: mac)
            succeeded = true
            status = "已设置并写入设备，其他 App 用 0000 将无法连接"
            if !deviceId.isEmpty {
                await saveToBackend()
            }
            try? await Task.sleep(nanoseconds: 900_000_000)
            dismiss()
        }
    }

    /// 同步到后端，供重装/换机恢复（失败不回滚：设备已写入成功）。
    private func saveToBackend() async {
        guard let token = SessionStore.shared.token, !token.isEmpty else { return }
        _ = try? await APIClient.payload(
            "/api/v1/devices/\(deviceId)/password",
            method: "PUT",
            body: ["password": password],
            token: token,
            language: SessionStore.shared.language)
    }
}
