import SwiftUI
import MapKit

/// 亲属端「当前位置查询」：对照 Android `LiveLocationActivity`（431 行）。
///
/// <p>流程（与 Android 一致）：
/// 列出家庭里开启外出定位的成员 → 点「实时查询」→ 请求老人手机立刻上报一次位置
/// → 轮询拿结果 → 显示精确位置并支持一键导航。</p>
///
/// <p>2026-12-15 补齐：Android 有、iOS 原缺的部分 ——
/// 最后已知位置回退（`loadLastKnown`）、一键导航（`navigate`）、
/// 四种状态提示（未共享/无记录/请求过期/对方未响应）。</p>
struct LiveLocationView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var members: [[String: Any]] = []
    @State private var loading = false
    @State private var requesting: String?
    @State private var message: String?
    @State private var errorText: String?
    /// 每个成员的「最后已知位置」（Android `lastKnown`）
    @State private var lastKnown: [String: [String: Any]] = [:]

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "LIVE LOCATION", title: "当前位置查询",
                               subtitle: "平时每 10–20 分钟定位一次；有急事点「实时查询」，"
                                   + "老人手机会立即上报一次精确位置，可直接导航过去。")
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                    if loading && members.isEmpty {
                        HeroCard {
                            HStack(spacing: 8) {
                                ProgressView()
                                Text(LiveCopy.readingMember)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.sub)
                            }
                        }
                    }
                    ForEach(Array(members.enumerated()), id: \.offset) { _, member in
                        memberCard(member)
                    }
                    if !loading && members.isEmpty {
                        HeroCard {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("家庭里还没有开启外出定位的成员。")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Tokens.ink)
                                Text("请让对方先打开 App 并在「外出定位」里开启共享。")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    if !members.isEmpty {
                        Text("共 \(members.count) 位家庭成员")
                            .font(.system(size: 10))
                            .foregroundStyle(Tokens.muted)
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle("当前位置查询")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func memberCard(_ member: [String: Any]) -> some View {
        let name = member.str("name") ?? "家人"
        let memberId = member.str("member_id") ?? member.str("id") ?? ""
        let isSelf = member.flag("is_self")
            || (memberId == (session.memberId ?? "") && memberId != "")
        let shared = member.flag("sharing") || member.flag("location_enabled")
        // 优先用轮询拿到的最后已知位置，其次用列表里的
        let known = lastKnown[memberId] ?? APIClient.dict(member["last"])
        let address = known.str("address") ?? member.str("address") ?? ""
        let lat = known.num("lat") ?? known.num("latitude")
        let lng = known.num("lng") ?? known.num("longitude")
        let recorded = known.str("recorded_at") ?? ""

        return HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    IconCircle(systemName: "location.fill", tint: Tokens.purple)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text(name)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Tokens.ink)
                            if isSelf {
                                Text("（本人）")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.muted)
                            }
                        }
                        // 四种状态：未共享 / 无记录 / 有位置
                        if !shared {
                            Text("未共享位置 · 让对方在「外出定位」里开启")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.hermes)
                                .fixedSize(horizontal: false, vertical: true)
                        } else if address.isEmpty && lat == nil {
                            Text("还没有定位记录")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub)
                        } else {
                            if !address.isEmpty {
                                Text(address)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.sub)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            if !recorded.isEmpty {
                                Text(String(recorded.prefix(16)).replacingOccurrences(of: "T", with: " "))
                                    .font(.system(size: 10))
                                    .foregroundStyle(Tokens.muted)
                            }
                        }
                    }
                    Spacer()
                }

                HStack(spacing: 8) {
                    if !memberId.isEmpty && shared {
                        PrimaryButton(title: requesting == memberId ? "查询中…" : "实时查询",
                                      enabled: requesting != memberId) {
                            Task { await requestLive(memberId, name: name) }
                        }
                    }
                    // 一键导航（Android `navigate`）：有坐标才显示
                    if let la = lat, let ln = lng {
                        Button {
                            openMaps(lat: la, lng: ln, name: name)
                        } label: {
                            Text(LiveCopy.navigateHere)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Tokens.purpleDeep)
                                .frame(maxWidth: .infinity)
                                .frame(height: 42)
                                .background(Tokens.lavender)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    /// 一键导航（对齐 Android `navigate`：交给系统地图）。
    private func openMaps(lat: Double, lng: Double, name: String) {
        let q = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let urlStr = "http://maps.apple.com/?ll=\(lat),\(lng)&q=\(q)"
        if let url = URL(string: urlStr) {
            UIApplication.shared.open(url)
        }
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/locations/family/members",
                token: session.token, language: session.language))
            members = (data["items"] as? [[String: Any]]) ?? data.listOfDicts("members")
            errorText = nil
            // 并发拉每个成员的最后已知位置（Android `loadLastKnown`）
            for m in members {
                let mid = m.str("member_id") ?? m.str("id") ?? ""
                guard !mid.isEmpty else { continue }
                await loadLastKnown(mid)
            }
        } catch {
            errorText = LiveCopy.memberLoadFailed + error.localizedDescription
        }
    }

    /// 最后一次已知位置（对齐 Android `loadLastKnown`）。
    @MainActor
    private func loadLastKnown(_ memberId: String) async {
        do {
            let data = APIClient.dict(try await APIClient.payload(
                // 2026-12-15（第 166 轮）：后端没有 /last-known；
                // 对齐 Android `loadLastKnown`（LiveLocationActivity:250）用 records?limit=1。
                "/api/v1/locations/members/\(memberId)/records?hours=168&limit=1",
                token: session.token, language: session.language))
            // records 接口返回 { items: [ {...} ] }；取最新一条
            // （Android 同样取 items 的第一条）。兼容旧的 location 字段。
            let items = data.listOfDicts("items")
            if let first = items.first {
                lastKnown[memberId] = first
            } else {
                let point = APIClient.dict(data["location"])
                lastKnown[memberId] = point.isEmpty ? data : point
            }
        } catch {
            // 最后位置读取失败不阻塞整页（Android 也是仅提示）
            lastKnown[memberId] = [:]
        }
    }

    /// 发起实时查询并轮询（对齐 Android `requestLive` + `poll`）。
    @MainActor
    private func requestLive(_ memberId: String, name: String) async {
        requesting = memberId
        defer { requesting = nil }
        do {
            let created = APIClient.dict(try await APIClient.payload(
                "/api/v1/locations/members/\(memberId)/live-request",
                method: "POST",
                body: ["member_id": memberId],
                token: session.token, language: session.language))
            let requestId = created.str("request_id") ?? created.str("id") ?? ""
            guard !requestId.isEmpty else {
                message = "请求没有发出去，请稍后再试。"
                return
            }
            message = LiveCopy.requestSent + name + LiveCopy.requestSentSuffix

            // 轮询：Android `poll` 最多 20 次 × 3 秒
            for _ in 0..<20 {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                let st = APIClient.dict(try await APIClient.payload(
                    "/api/v1/locations/members/\(memberId)/live-request/\(requestId)",
                    token: session.token, language: session.language))
                let status = (st.str("status") ?? "").lowercased()
                if status == "completed" || status == "success" {
                    let point = APIClient.dict(st["location"])
                    if !point.isEmpty {
                        lastKnown[memberId] = point
                        message = LiveCopy.positionReceived + name + LiveCopy.positionReceivedSuffix
                    }
                    return
                }
                if status == "expired" || status == "timeout" {
                    // 对齐 Android：请求过期 → 回退到最后已知位置
                    message = "请求已过期，改为显示最后一次已知位置。"
                    await loadLastKnown(memberId)
                    return
                }
            }
            // 20 次仍未拿到（Android 的「没等到」分支）
            message = "对方手机暂未响应（可能后台被系统冻结）。下面显示最后一次已知位置。"
            await loadLastKnown(memberId)
        } catch {
            errorText = LiveCopy.queryFailed + error.localizedDescription
        }
    }
}

// MARK: - 位置查询文案（逐字对齐 Android `LiveLocationActivity`）

enum LiveCopy {
    static let lastKnownTitle = "最后已知位置"
    static let lastKnownPrefix = "最后已知："
    static let navigateHere = "导航到这个位置"
    static let noMapApp = "没有可用的地图应用"
    static let readLastFailed = "读取最后位置失败："
    static let noRecentLocation = "最近 7 天没有任何位置记录，"
    static let accuracyPrefix = "· 精度约"
    static let distanceFromHomePrefix = "· 距家约"
    static let minutesAgo = "分钟前"
    static let hoursAgo = "小时前"
    static let readingMember = "正在读取家庭成员…"
    static let memberLoadFailed = "成员读取失败："
    static let queryFailed = "实时查询失败："
    static let requestSent = "已请求 "
    static let requestSentSuffix = " 上报位置，最多等 10 分钟…"
    static let positionReceived = "已拿到 "
    static let positionReceivedSuffix = " 的实时位置"
}
