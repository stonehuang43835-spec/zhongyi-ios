import SwiftUI

/// 提醒设置（2026-12-15 用户要求：覆盖全程序所有提醒，14 类）。
///
/// 与 Android `ReminderSettingsActivity` / Harmony `reminderSettings` / 后端
/// `/api/v1/morning-reminder/settings` 完全同口径：
/// 每项一个开关 + 语音/文字二选一，安全类（家庭健康预警、健康异常）恒开不可关。
///
/// ⚠️ 环境说明：Windows 无 Xcode，本文件仅为**静态实现**，
/// 编译与真机验证须由 CI（macos-latest）完成。
struct ReminderSettingsView: View {
    @EnvironmentObject private var session: SessionStore
    @StateObject private var model = ReminderSettingsModel()

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(
                        eyebrow: L10n.t("reminder.eyebrow", session.language),
                        title: L10n.t("reminder.title", session.language),
                        subtitle: L10n.t("reminder.intro", session.language))

                    if model.memberId.isEmpty {
                        EmptyState(
                            icon: "person.crop.circle.badge.exclamationmark",
                            title: L10n.t("reminder.noMember", session.language))
                    } else {
                        ForEach(model.groups, id: \.key) { group in
                            groupCard(group)
                        }
                        saveButton
                    }

                    if let toast = model.toast {
                        Banner(text: toast, tone: model.toastIsError ? Tokens.hermes : Tokens.green)
                    }
                }
                .padding(Tokens.padding)
                .padding(.bottom, 28)
            }
        }
        .navigationTitle(L10n.t("reminder.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load(session: session) }
    }

    // MARK: - 分组卡

    private func groupCard(_ group: ReminderGroupModel) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: group.label)
            ForEach(group.items) { item in
                itemRow(item)
                if item.key != group.items.last?.key {
                    Divider()
                }
            }
        }
        .padding(14)
        .background(Tokens.card)
        .cornerRadius(Tokens.radiusCard)
    }

    // MARK: - 单项

    private func itemRow(_ item: ReminderItemModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: Binding(
                get: { item.safety ? true : model.isEnabled(item.key) },
                set: { model.setEnabled(item.key, $0) }
            )) {
                Text(item.label)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Tokens.ink)
            }
            .disabled(item.safety)

            if item.safety {
                Text(L10n.t("reminder.safetyNote", session.language))
                    .font(.system(size: 11))
                    .foregroundColor(Tokens.muted)
            } else if item.notWired {
                Text(L10n.t("reminder.notWiredNote", session.language))
                    .font(.system(size: 11))
                    .foregroundColor(Tokens.muted)
            }

            HStack(spacing: 8) {
                channelButton(item, "voice")
                channelButton(item, "text")
            }
        }
        .padding(.vertical, 4)
    }

    private func channelButton(_ item: ReminderItemModel, _ channel: String) -> some View {
        let selected = model.channel(item.key) == channel
        let title = channel == "voice"
            ? L10n.t("reminder.channelVoice", session.language)
            : L10n.t("reminder.channelText", session.language)
        return Button(title) {
            model.setChannel(item.key, channel)
        }
        .font(.system(size: 13, weight: .medium))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(selected ? Tokens.purple : Tokens.background)
        .foregroundColor(selected ? .white : Tokens.purpleDeep)
        .cornerRadius(Tokens.radiusInput)
        .buttonStyle(.plain)
    }

    private var saveButton: some View {
        Button {
            Task { await model.save(session: session) }
        } label: {
            HStack {
                if model.saving { ProgressView().tint(.white) }
                Text(model.saving
                     ? L10n.t("reminder.saving", session.language)
                     : L10n.t("reminder.save", session.language))
                    .font(.system(size: 16, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Tokens.purple)
            .foregroundColor(.white)
            .cornerRadius(Tokens.radiusCard)
        }
        .buttonStyle(.plain)
        .disabled(model.saving)
    }
}

// MARK: - 数据模型

struct ReminderItemModel: Identifiable {
    let key: String
    let label: String
    let safety: Bool
    let notWired: Bool
    var id: String { key }
}

struct ReminderGroupModel: Identifiable {
    let key: String
    let label: String
    let items: [ReminderItemModel]
    var id: String { key }
}

@MainActor
final class ReminderSettingsModel: ObservableObject {
    @Published var groups: [ReminderGroupModel] = []
    @Published var toast: String?
    @Published var toastIsError = false
    @Published var saving = false

    var memberId: String = ""

    private var enabled: [String: Bool] = [:]
    private var channels: [String: String] = [:]

    /// 14 类提醒的键与中文兜底名（真实名称优先用后端 supported_items）
    private static let itemOrder: [(String, String)] = [
        ("morning_greeting", "晨间问候"), ("first_check", "今日面检和舌检提醒"),
        ("breakfast_advice", "早餐建议"), ("exercise_advice", "运动建议"),
        ("health_anomaly", "健康异常提醒"), ("follow_up", "复查提醒"),
        ("medication", "服药提醒"), ("sedentary", "久坐提醒"),
        ("family_alert", "家庭健康预警"), ("family_join", "家人加入通知"),
        ("wearable_alert", "穿戴设备提醒"), ("device_pwd", "设备密码提醒"),
        ("custom", "自定义提醒"), ("membership", "会员与额度提醒"),
    ]

    /// 分组：与后端 ITEM_GROUPS / Android GROUPS 对齐
    private static let groupDef: [(String, String, [String])] = [
        ("morning", "晨间提醒",
         ["morning_greeting", "first_check", "breakfast_advice", "exercise_advice"]),
        ("health", "健康与用药",
         ["health_anomaly", "follow_up", "medication", "sedentary"]),
        ("family", "家人与设备",
         ["family_alert", "family_join", "wearable_alert", "device_pwd"]),
        ("other", "其他", ["custom", "membership"]),
    ]

    private static let safetyKeys: Set<String> = ["family_alert", "health_anomaly"]
    private static let notWiredKeys: Set<String> = ["membership"]

    func isEnabled(_ key: String) -> Bool { enabled[key] ?? true }
    func channel(_ key: String) -> String { channels[key] ?? "voice" }

    func setEnabled(_ key: String, _ value: Bool) {
        if Self.safetyKeys.contains(key) { return }
        enabled[key] = value
        objectWillChange.send()
    }

    func setChannel(_ key: String, _ value: String) {
        channels[key] = (value == "text") ? "text" : "voice"
        objectWillChange.send()
    }

    /// 把统一提醒设置里的 sedentary 开关/通道镜像到本地 AppStorage（后台设置页也读这些键）。
    /// 服务端是唯一事实来源；这样“提醒设置=文字”后，本地久坐语音播报也同步关闭。
    private func mirrorSedentaryLocal() {
        let on = enabled["sedentary"] ?? true
        let voice = (channels["sedentary"] ?? "voice") != "text"
        UserDefaults.standard.set(on, forKey: "sedentary_reminder_enabled")
        UserDefaults.standard.set(on, forKey: "monitor.sedentary")
        UserDefaults.standard.set(voice, forKey: "sedentary_voice_enabled")
        UserDefaults.standard.set(voice, forKey: "monitor.sedentary_voice")
    }

    func load(session: SessionStore) async {
        memberId = session.memberId ?? ""
        guard !memberId.isEmpty else { return }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/morning-reminder/settings?member_id=\(memberId)",
                token: session.token, language: session.language)
            guard let dict = payload as? [String: Any] else { return }
            let labels = (dict["supported_items"] as? [String: String]) ?? [:]
            let settings = dict["settings"] as? [String: Any] ?? [:]
            let items = settings["enabled_items"] as? [String: Bool] ?? [:]
            let chans = settings["channels"] as? [String: String] ?? [:]
            for (key, _) in Self.itemOrder {
                enabled[key] = Self.safetyKeys.contains(key) ? true : (items[key] ?? true)
                channels[key] = (chans[key] == "text") ? "text" : "voice"
            }
            var built: [ReminderGroupModel] = []
            for (gkey, glabel, keys) in Self.groupDef {
                var list: [ReminderItemModel] = []
                for key in keys {
                    let fallback = Self.itemOrder.first { $0.0 == key }?.1 ?? key
                    list.append(ReminderItemModel(
                        key: key,
                        label: labels[key] ?? fallback,
                        safety: Self.safetyKeys.contains(key),
                        notWired: Self.notWiredKeys.contains(key)))
                }
                built.append(ReminderGroupModel(key: gkey, label: glabel, items: list))
            }
            groups = built
            mirrorSedentaryLocal()
        } catch {
            toast = APIClient.clean("\(error)")
            toastIsError = true
        }
    }

    func save(session: SessionStore) async {
        if saving { return }
        saving = true
        defer { saving = false }
        var enabledObj: [String: Bool] = [:]
        var channelObj: [String: String] = [:]
        for (key, _) in Self.itemOrder {
            enabledObj[key] = Self.safetyKeys.contains(key) ? true : isEnabled(key)
            channelObj[key] = channel(key)
        }
        let body: [String: Any] = [
            "member_id": memberId,
            "enabled_items": enabledObj,
            "channels": channelObj,
        ]
        do {
            _ = try await APIClient.payload(
                "/api/v1/morning-reminder/settings", method: "PUT", body: body,
                token: session.token, language: session.language)
            toast = L10n.t("reminder.saved", session.language)
            toastIsError = false
            mirrorSedentaryLocal()
        } catch {
            toast = APIClient.clean("\(error)")
            toastIsError = true
        }
    }
}
