import SwiftUI

/// 实时位置：对照 Android `LiveLocationActivity`（/locations/family/members + live-request）。
struct LiveLocationView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var members: [[String: Any]] = []
    @State private var loading = false
    @State private var requesting: String?
    @State private var message: String?
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "LIVE LOCATION", title: "家人位置",
                               subtitle: "查看家人最近一次位置；也可以发起一次实时位置请求。")
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                    if loading && members.isEmpty { HeroCard { LoadingBar() } }
                    ForEach(Array(members.enumerated()), id: \.offset) { _, member in
                        memberCard(member)
                    }
                    if !loading && members.isEmpty {
                        HeroCard {
                            EmptyState(icon: "location.slash", title: "还没有家人位置",
                                       message: "家人开启定位并同步后，这里会显示最近位置。")
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle("家人位置")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func memberCard(_ member: [String: Any]) -> some View {
        let name = member.str("name") ?? "家人"
        let memberId = member.str("member_id") ?? member.str("id") ?? ""
        let last = APIClient.dict(member["last"])
        let address = last.str("address") ?? member.str("address") ?? "暂无位置"
        let recorded = last.str("recorded_at") ?? ""
        return HeroCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    IconCircle(systemName: "location.fill", tint: Tokens.purple)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name).font(.system(size: 14, weight: .semibold)).foregroundStyle(Tokens.ink)
                        Text(address).font(.system(size: 12)).foregroundStyle(Tokens.sub)
                            .fixedSize(horizontal: false, vertical: true)
                        if !recorded.isEmpty {
                            Text(String(recorded.prefix(16)).replacingOccurrences(of: "T", with: " "))
                                .font(.system(size: 10)).foregroundStyle(Tokens.muted)
                        }
                    }
                    Spacer()
                }
                if !memberId.isEmpty {
                    GhostButton(title: requesting == memberId ? "请求中…" : "请求当前位置", icon: "location.circle") {
                        Task { await request(memberId) }
                    }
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
                "/api/v1/locations/family/members",
                token: session.token, language: session.language))
            members = (data["items"] as? [[String: Any]]) ?? []
            errorText = nil
        } catch {
            errorText = "家人位置读取失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func request(_ memberId: String) async {
        requesting = memberId
        defer { requesting = nil }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/locations/members/\(memberId)/live-request", method: "POST",
                body: ["member_id": memberId],
                token: session.token, language: session.language))
            let requestId = data.str("request_id") ?? ""
            if requestId.isEmpty {
                message = "已发送位置请求"
                return
            }
            message = "已发送位置请求，等家人手机上报…"
            errorText = nil
            for _ in 0..<20 {
                try await Task.sleep(nanoseconds: 3_000_000_000)
                let result = APIClient.dict(try await APIClient.payload(
                    "/api/v1/locations/members/\(memberId)/live-request/\(requestId)",
                    token: session.token, language: session.language))
                let record = APIClient.dict(result["record"])
                if !record.isEmpty {
                    let address = record.str("address") ?? ""
                    let accuracy = record.num("accuracy_m") ?? 0
                    message = address.isEmpty ? "位置已上报"
                        : "\(address)\(accuracy > 0 ? "（手机精度约 \(Int(accuracy)) 米）" : "")"
                    return
                }
            }
            message = "没有等到位置上报，可能老人手机没网或没开定位；可以稍后再试。"
        } catch {
            errorText = "请求失败：\(error.localizedDescription)"
        }
    }
}
