import SwiftUI
import UIKit

struct FamilyView: View {
    @EnvironmentObject private var session: SessionStore

    @State private var family: [String: Any] = [:]
    @State private var members: [[String: Any]] = []
    @State private var pending: [[String: Any]] = []
    @State private var inviteCode = ""
    @State private var inviteShareURL = ""
    @State private var inviteQrImage: UIImage?
    @State private var loading = false
    @State private var working = false
    @State private var errorText: String?
    @State private var message: String?
    /// 2026-12-15（第 111 轮）：家庭名额（Android 从 seat_limit / remaining_slots 读，
    /// iOS 原来把 20 硬编码在文案里）。
    @State private var seatLimit = 20
    @State private var remainingSlots = 20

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
                    GhostButton(title: working ? "生成中…"
                              : (remainingSlots <= 0 ? "名额已满" : "生成邀请码"),
                              icon: "qrcode") {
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
                    // 二维码：扫码后按对方系统自动拿 APK / HAP
                    if let qr = inviteQrImage {
                        HStack {
                            Spacer()
                            Image(uiImage: qr)
                                .resizable()
                                .interpolation(.none)
                                .frame(width: 160, height: 160)
                            Spacer()
                        }
                        Text("扫码后自动匹配手机系统下载对应版本")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                    }
                    if !inviteShareURL.isEmpty {
                        Text(inviteShareURL)
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                            .lineLimit(2)
                    }
                    HStack(spacing: 10) {
                        Button {
                            UIPasteboard.general.string = inviteShareText
                            message = "已复制邀请内容，可粘贴到微信"
                        } label: {
                            Label("复制邀请", systemImage: "doc.on.doc")
                                .font(.system(size: 13))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Tokens.purpleSoft.opacity(0.5))
                                .foregroundStyle(Tokens.purple)
                                .clipShape(Capsule())
                        }
                        ShareLink(item: inviteShareText) {
                            Text("分享邀请")
                                .font(.system(size: 13, weight: .medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Tokens.purple)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                    }
                    Text("邀请码 30 天有效，最多 \(seatLimit) 次使用。")
                        .font(.system(size: 11))
                        .foregroundStyle(Tokens.sub)
                    // 2026-12-15（第 111 轮）：剩余名额（对齐 Android「剩余名额」）
                    HStack(spacing: 6) {
                        Text("剩余名额")
                            .font(.system(size: 11))
                            .foregroundStyle(Tokens.sub)
                        Text("\(remainingSlots)")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(remainingSlots > 0 ? Tokens.purple : Tokens.hermes)
                        if remainingSlots <= 0 {
                            Text("名额已满")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Tokens.hermes)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Tokens.hermes.opacity(0.12))
                                .clipShape(Capsule())
                        }
                    }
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
                    Text("成员 \(members.count) / \(seatLimit)")
                        .font(.system(size: 12))
                        .foregroundStyle(Tokens.sub)
                }
                if members.isEmpty {
                    Text(loading ? "正在读取申请…" : "暂无成员")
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
                // 2026-12-15（第 121 轮）：对齐 Android FamilyJoinRequestsActivity
                Text("FAMILY APPROVAL")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(Tokens.purple)
                SectionTitle(title: L10n.t("family.pending", session.language))
                Text("家庭创建者审核通过后，申请人才能加入家庭并查看家庭档案。通过/拒绝结果会通知申请人。")
                    .font(.system(size: 11))
                    .foregroundStyle(Tokens.sub)
                    .fixedSize(horizontal: false, vertical: true)
                if pending.isEmpty {
                    Text("暂无待审核的加入申请。")
                        .font(.system(size: 13))
                        .foregroundStyle(Tokens.sub)
                } else {
                    ForEach(Array(pending.enumerated()), id: \.offset) { _, request in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(request.str("name") ?? request.str("applicant_name") ?? "申请人")
                                    .font(.system(size: 15))
                                    .foregroundStyle(Tokens.ink)
                                if let at = request.str("created_at"), !at.isEmpty {
                                    Text("申请时间：" + String(at.prefix(16)))
                                        .font(.system(size: 11))
                                        .foregroundStyle(Tokens.sub)
                                }
                            }
                            Spacer()
                            Button("同意加入") { Task { await review(request, approve: true) } }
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
        // 后端对 invite_type=family 强制要求 family_id，缺了会 400。
        var familyId = session.familyId ?? ""
        if familyId.isEmpty {
            if let families = try? await APIClient.payload(
                "/api/v1/records/families", token: session.token, language: session.language),
               let first = APIClient.array(families).first as? [String: Any] {
                familyId = first.str("id") ?? ""
                session.familyId = familyId
            }
        }
        if familyId.isEmpty {
            errorText = "请先创建或加入家庭，再生成邀请码"
            return
        }
        do {
            let payload = try await APIClient.payload(
                "/api/v1/invites",
                method: "POST",
                body: [
                    "invite_type": "family",
                    "family_id": familyId,
                    "role": "user",
                    "max_uses": 20,
                    "expires_days": 30,
                ],
                token: session.token,
                language: session.language
            )
            let data = APIClient.dict(payload)
            inviteCode = data.str("code") ?? data.str("invite_code") ?? ""
            if inviteCode.isEmpty {
                errorText = "服务未返回邀请码"
                return
            }
            // 统一用 join.html 落地页：对方扫码后按系统自动给 APK 或 HAP。
            let base = APIClient.baseURL.absoluteString
                .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            inviteShareURL = "\(base)/downloads/join.html?code=\(inviteCode)"
            await loadInviteQr()
        } catch {
            errorText = error.localizedDescription
        }
    }

    /// 二维码走服务端 /api/v1/invites/{code}/qr.png（公开免登录），iOS 端无需引入二维码库。
    @MainActor
    private func loadInviteQr() async {
        guard !inviteCode.isEmpty,
              let url = URL(string: "\(APIClient.baseURL.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")))/api/v1/invites/\(inviteCode)/qr.png")
        else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            inviteQrImage = UIImage(data: data)
        } catch {
            inviteQrImage = nil
        }
    }

    private var inviteShareText: String {
        "邀请你加入灵动康养云家庭，邀请码：\(inviteCode)\n"
            + "打开链接会自动匹配你手机该装的版本（鸿蒙 5.0 及以上装鸿蒙版，鸿蒙 4.x 和安卓装安卓版）：\n"
            + "\(inviteShareURL)\n\n"
            + "【重要】在微信里点开会拦下载，请点右上角「···」→「在浏览器打开」再下载。"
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
            // 对齐 Android：seat_limit / remaining_slots（缺省 20）
            seatLimit = detail.integer("seat_limit") ?? 20
            remainingSlots = detail.integer("remaining_slots")
                ?? max(0, seatLimit - members.count)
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
