import SwiftUI

struct FamilyView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var family: [String: Any] = [:]
    @State private var members: [[String: Any]] = []
    @State private var pending: [[String: Any]] = []
    @State private var inviteCode = ""
    @State private var loading = false
    @State private var working = false
    @State private var errorText: String?
    @State private var message: String?

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    familyCard
                    inviteCard
                    membersCard
                    pendingCard
                    GhostButton(title: "刷新档案", icon: "arrow.clockwise") {
                        Task { await load() }
                    }
                    if let message { Banner(text: message, tone: Tokens.green) }
                    if let errorText { Banner(text: errorText) }
                }
                .padding(16)
            }
            .refreshable { await load() }
        }
        .navigationTitle("健康档案")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("FAMILY RECORDS")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Tokens.purple)
            Text("健康档案")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Tokens.ink)
            Text("家庭、成员与体检文件都集中在这里。")
                .font(.system(size: 13))
                .foregroundStyle(Tokens.sub)
        }
    }

    private var familyCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 6) {
                Text(family.str("name") ?? "我的家庭")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Tokens.ink)
                Text("家庭成员共用一份档案体系；邀请与审批与安卓/鸿蒙同源。")
                    .font(.system(size: 13))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                if loading && family.isEmpty { LoadingBar() }
                NavigationLink { JoinFamilyView() } label: {
                    Text("有邀请码？加入家庭")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Tokens.purple)
                }
            }
        }
    }

    private var inviteCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: L10n.t("family.invite", session.language))
                if inviteCode.isEmpty {
                    GhostButton(title: working ? "生成中…" : "生成邀请码", icon: "qrcode") {
                        Task { await createInvite() }
                    }
                } else {
                    HStack {
                        Text(inviteCode)
                            .font(.system(size: 22, weight: .bold, design: .monospaced))
                            .foregroundStyle(Tokens.purple)
                        Spacer()
                        Button {
                            UIPasteboard.general.string = inviteCode
                            message = "已复制邀请码"
                        } label: {
                            Label("复制", systemImage: "doc.on.doc")
                                .font(.system(size: 13))
                        }
                    }
                    Text("邀请码 30 天有效，最多 20 次使用。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                }
            }
        }
    }

    private var membersCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionTitle(title: L10n.t("family.members", session.language))
                    Spacer()
                    Text("成员 \(members.count) / 20")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                }
                if members.isEmpty {
                    Text(loading ? "加载中…" : "暂无成员")
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(members.enumerated()), id: \.offset) { _, member in
                        HStack(spacing: 10) {
                            Text(String((member.str("name") ?? "家").prefix(1)))
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Tokens.purple)
                                .frame(width: 36, height: 36)
                                .background(Tokens.purpleSoft.opacity(0.6))
                                .clipShape(Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(member.str("name") ?? "家庭成员")
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(Tokens.ink)
                                    if member.flag("is_creator") {
                                        Text("默认")
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Tokens.purple)
                                            .clipShape(Capsule())
                                    }
                                }
                                Text(memberDetail(member))
                                    .font(.system(size: 12))
                                    .foregroundStyle(Tokens.sub)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11))
                                .foregroundStyle(Tokens.sub.opacity(0.6))
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
        }
    }

    private func memberDetail(_ member: [String: Any]) -> String {
        let relation = member.str("relation") ?? member.str("role_label") ?? "家庭成员"
        if let age = member.integer("age") {
            return "\(relation) · \(age) 岁"
        }
        if let gender = member.str("gender") {
            return "\(relation) · \(gender)"
        }
        return relation
    }

    private var pendingCard: some View {
        HeroCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(title: L10n.t("family.pending", session.language))
                if pending.isEmpty {
                    Text("暂无待审批申请")
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(pending.enumerated()), id: \.offset) { _, request in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(request.str("name") ?? request.str("applicant_name") ?? "申请人")
                                    .font(.system(size: 15))
                                    .foregroundStyle(Tokens.ink)
                                Text(request.str("created_at")?.prefix(10).description ?? "")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Tokens.sub)
                            }
                            Spacer()
                            Button("通过") { Task { await review(request, approve: true) } }
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(Tokens.purple)
                                .clipShape(Capsule())
                            Button("拒绝") { Task { await review(request, approve: false) } }
                                .font(.system(size: 13))
                                .foregroundStyle(Tokens.hermes)
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
        }
    }

    @MainActor
    private func createInvite() async {
        working = true
        defer { working = false }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/invites",
                method: "POST",
                body: ["role": "user", "max_uses": 20, "expires_days": 30],
                token: session.token,
                language: session.language
            )
            let data = APIClient.dict(payload)
            inviteCode = data.str("code") ?? data.str("invite_code") ?? ""
            if inviteCode.isEmpty { errorText = "服务未返回邀请码" }
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func review(_ request: [String: Any], approve: Bool) async {
        guard let id = request.str("id") else { return }
        do {
            _ = try await APIClient.payload(
                "/api/v1/invites/requests/\(id)/review",
                method: "POST",
                body: ["approve": approve, "note": approve ? "iOS 通过" : "iOS 拒绝"],
                token: session.token,
                language: session.language
            )
            message = approve ? "已通过" : "已拒绝"
            await load()
        } catch {
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func load() async {
        loading = true
        defer { loading = false }
        do {
            var familyId = session.familyId ?? ""
            if familyId.isEmpty {
                let families = APIClient.array(try await APIClient.payload(
                    "/api/v1/records/families", token: session.token, language: session.language))
                if let first = families.first as? [String: Any] {
                    familyId = first.str("id") ?? ""
                    session.familyId = familyId
                }
            }
            if !familyId.isEmpty {
                let detail = APIClient.dict(try await APIClient.payload(
                    "/api/v1/records/families/\(familyId)", token: session.token, language: session.language))
                family = detail
                members = detail.listOfDicts("members")
                if members.isEmpty { members = detail.listOfDicts("items") }
            }
            let requests = APIClient.dict(try await APIClient.payload(
                "/api/v1/invites/requests", token: session.token, language: session.language))
            pending = requests.listOfDicts("items")
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
