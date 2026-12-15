import AVFoundation
import CoreLocation
import SwiftUI

/// 隐私与授权：对照 Android `PrivacyActivity`（166 行）。
///
/// <p>**2026-12-15 新增**：iOS 此前**没有权限管理页** ——
/// 只有一个「隐私与数据」页（导出/删除数据），
/// 用户无法查看或撤回「定位采集」「语音与健康咨询」的授权状态。
/// Android 有完整的状态可见 + 一键撤回/恢复。</p>
///
/// <p>接口与 Android 完全一致：<br>
/// `GET  /api/v1/privacy/status`<br>
/// `POST /api/v1/privacy/withdraw` / `POST /api/v1/privacy/grant`，body `{member_id, kind}`</p>
struct PrivacyConsentView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var page: [String: Any] = [:]
    @State private var loading = false
    @State private var busy = false
    @State private var statusText = ""
    @State private var errorText: String?
    @State private var toast: String?

    /// 系统权限状态（iOS 侧真实值；Android 用系统设置跳转，iOS 只能读取 + 引导）
    @State private var micGranted = false
    @State private var locationGranted = false

    private let locator = CLLocationManager()

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(
                        eyebrow: L10n.t("consent.eyebrow", session.language),
                        title: L10n.t("consent.title", session.language),
                        subtitle: L10n.t("consent.intro", session.language))

                    if let toast { Banner(text: toast, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }

                    if loading && page.isEmpty {
                        HeroCard { LoadingBar() }
                    } else {
                        statusCard
                        consentCard
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle(L10n.t("consent.title", session.language))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            refreshSystemPermissions()
            await load()
        }
    }

    // MARK: 系统权限状态

    private var statusCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(title: L10n.t("consent.systemTitle", session.language))

                // 麦克风：iOS 只能读取 + 跳系统设置
                permRow(
                    title: L10n.t("consent.mic", session.language),
                    granted: micGranted)

                Divider().padding(.vertical, 2)

                // 定位：与后端 location 授权一起展示
                permRow(
                    title: L10n.t("consent.location", session.language),
                    granted: locationGranted)

                Text(statusText)
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.muted)
                    .fixedSize(horizontal: false, vertical: true)

                GhostButton(title: L10n.t("consent.openSettings", session.language),
                            icon: "gearshape") {
                    openSystemSettings()
                }

                Text(L10n.t("consent.micHint", session.language))
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func permRow(title: String, granted: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: granted ? "checkmark.circle.fill" : "xmark.circle")
                .font(.system(size: 14))
                .foregroundStyle(granted ? Tokens.green : Tokens.muted)
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Tokens.ink)
            Spacer()
            Text(granted ? L10n.t("consent.on", session.language)
                         : L10n.t("consent.off", session.language))
                .font(.system(size: 11))
                .foregroundStyle(granted ? Tokens.green : Tokens.sub)
        }
    }

    // MARK: 后端授权（可撤回）

    private var consentCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: L10n.t("consent.backendTitle", session.language))

                // 外出定位
                let locEnabled = page.obj("location").flag("enabled")
                consentRow(
                    title: L10n.t("consent.locationCollect", session.language),
                    subtitle: locEnabled
                        ? L10n.t("consent.locationOn", session.language)
                        : L10n.t("consent.locationOff", session.language),
                    action: locEnabled
                        ? L10n.t("consent.withdrawLocation", session.language)
                        : L10n.t("consent.grantLocation", session.language)
                ) {
                    await act(mode: locEnabled ? "withdraw" : "grant", kind: "location")
                }

                Divider().padding(.vertical, 2)

                // 语音与健康咨询
                let healthDict = page.obj("health_consultation")
                let healthEnabled = healthDict["enabled"] == nil || healthDict.flag("enabled")
                consentRow(
                    title: L10n.t("consent.health", session.language),
                    subtitle: healthEnabled
                        ? L10n.t("consent.healthOn", session.language)
                        : L10n.t("consent.healthOff", session.language),
                    action: healthEnabled
                        ? L10n.t("consent.withdrawHealth", session.language)
                        : L10n.t("consent.grantHealth", session.language)
                ) {
                    await act(mode: healthEnabled ? "withdraw" : "grant",
                              kind: "health_consultation")
                }
            }
        }
    }

    private func consentRow(title: String, subtitle: String, action: String,
                            run: @escaping () async -> Void) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Tokens.ink)
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button {
                Task { await run() }
            } label: {
                Text(answerLabel(action))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Tokens.purpleDeep)
                    .padding(.horizontal, 10)
                    .frame(minHeight: 30)
                    .background(Tokens.lavender)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(busy)
        }
        .padding(.vertical, 2)
    }

    /// 按钮文案已在调用处给出完整 key 的译文，这里直接原样返回。
    private func answerLabel(_ s: String) -> String { s }

    // MARK: 行为

    private func refreshSystemPermissions() {
        // 麦克风：iOS 只能读 AVAudioSession 的授权状态
        if #available(iOS 17.0, *) {
            micGranted = AVAudioApplication.shared.recordPermission == .granted
        } else {
            micGranted = AVAudioSession.sharedInstance().recordPermission == .granted
        }
        let st = locator.authorizationStatus
        locationGranted = (st == .authorizedWhenInUse || st == .authorizedAlways)
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/privacy/status",
                token: session.token, language: session.language))
            page = data
            let loc = data.obj("location").flag("enabled")
            statusText = L10n.t("consent.locationCollect", session.language) + "："
                + (loc ? L10n.t("consent.on", session.language)
                       : L10n.t("consent.off", session.language))
            errorText = nil
        } catch {
            statusText = L10n.t("consent.loadFailed", session.language)
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func act(mode: String, kind: String) async {
        busy = true
        defer { busy = false }
        var body: [String: Any] = [:]
        if let mid = session.memberId, !mid.isEmpty { body["member_id"] = mid }
        body["kind"] = kind
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/privacy/\(mode)", method: "POST", body: body,
                token: session.token, language: session.language))
            toast = mode == "withdraw"
                ? L10n.t("consent.withdrawn", session.language)
                : L10n.t("consent.granted", session.language)
            if !data.isEmpty {
                page = data
            } else {
                await load()
            }
            errorText = nil
        } catch {
            errorText = (mode == "withdraw"
                ? L10n.t("consent.withdrawFailed", session.language)
                : L10n.t("consent.grantFailed", session.language))
                + " " + error.localizedDescription
        }
    }
}
