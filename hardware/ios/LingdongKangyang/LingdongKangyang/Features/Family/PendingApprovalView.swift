import SwiftUI

/// 等待家庭审核：对照 Android `PendingApprovalActivity`（GET /api/v1/invites/my-requests）。
struct PendingApprovalView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var requests: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PageHeader(eyebrow: "APPROVAL", title: "等待家庭审核",
                               subtitle: "家庭创建者通过后即可进入首页；也可以稍后重新打开 App 查看。")
                    if loading && requests.isEmpty { HeroCard { LoadingBar() } }
                    // 2026-12-15（第 136 轮）：Android 该页有「申请家庭」入口
                    NavigationLink { JoinFamilyView() } label: {
                        Text("申请家庭")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Tokens.purpleDeep)
                    }
                                        if let errorText { Banner(text: errorText) }
                    if requests.isEmpty && !loading {
                        HeroCard {
                            EmptyState(icon: "hourglass", title: "暂无待审核申请",
                                       message: "如果你刚提交加入申请，稍等家庭创建者处理。")
                        }
                    }
                    ForEach(Array(requests.enumerated()), id: \.offset) { _, item in
                        requestCard(item)
                    }
                    Button {
                        Task { await load() }
                    } label: {
                        Text(loading ? "刷新审核状态" : "重新检查")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 46)
                            .background(Tokens.purple)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(loading)
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .refreshable { await load() }
        }
        .navigationTitle("等待家庭审核")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func requestCard(_ item: [String: Any]) -> some View {
        let status = (item.str("status") ?? "").lowercased()
        let label: String
        let tone: Color
        switch status {
        case "approved", "accepted": label = "已通过"; tone = Tokens.green
        case "rejected", "denied", "declined": label = "未通过"; tone = Tokens.hermes
        default: label = "等待审核"; tone = Tokens.purple
        }
        return HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(item.str("family_name") ?? item.str("family") ?? "家庭")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Tokens.ink)
                    Spacer()
                    Chip(text: label, tint: tone)
                }
                if let creator = item.str("creator_name"), !creator.isEmpty {
                    Text("创建者：\(creator)")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                }
                if let at = item.str("created_at"), !at.isEmpty {
                    Text(String(at.prefix(16)).replacingOccurrences(of: "T", with: " "))
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
                if status == "approved" || status == "accepted" {
                    Text("审核通过后会自动进入首页；也可稍后重新打开 App 查看。")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.green)
                }
            }
        }
    }

    /// 2026-12-15（第 140 轮）：按审核结果处理拦截标记。
    ///
    /// - 通过 / 未通过：清除 `familyApprovalPending`，RootView 自动切回首页
    ///   （对齐 Android「审核通过后会自动进入首页」与我方「未通过可退出登录」）
    /// - 等待中：保持拦截
    private func applyApprovalState() {
        guard session.familyApprovalPending else { return }
        for item in requests {
            let st = (item.str("status") ?? "").lowercased()
            if ["approved", "accepted"].contains(st) {
                session.setFamilyApprovalPending(false)
                return
            }
            if ["rejected", "denied", "declined"].contains(st) {
                // 未通过：解除拦截，让用户能回到首页/退出登录；
                // 页面本身仍展示「未通过」状态与说明。
                session.setFamilyApprovalPending(false)
                return
            }
        }
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let data = APIClient.dict(try await APIClient.payload(
                "/api/v1/invites/my-requests",
                token: session.token,
                language: session.language
            ))
            requests = (data["items"] as? [[String: Any]]) ?? (data["requests"] as? [[String: Any]]) ?? []
            errorText = nil
            applyApprovalState()
        } catch {
            errorText = "状态查询失败：\(error.localizedDescription)"
        }
    }
}
